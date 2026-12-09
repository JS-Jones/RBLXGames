"""Shared helpers for talking to Roblox Open Cloud and finding games/slots.

Auth: the network proxy injects the real key into the x-api-key header for apis.roblox.com.
Locally, set ROBLOX_API_KEY.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SLOTS = ROOT / "slots.json"
API = "https://apis.roblox.com"


def request(method: str, url: str, body: bytes | None = None, content_type: str | None = None,
            timeout: int = 120) -> tuple[int, str]:
    if not url.startswith("http"):
        url = API + url
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("x-api-key", os.environ.get("ROBLOX_API_KEY", "proxy-injected"))
    if content_type:
        req.add_header("Content-Type", content_type)
    # Roblox has had multi-minute bursts of HTTP 500s; back off up to about 4 minutes in total.
    delays = [3, 6, 15, 30, 60, 120]
    for attempt in range(len(delays) + 1):
        last = attempt == len(delays)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.status, resp.read().decode("utf-8", "replace")
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf-8", "replace")
            if e.code in (429, 500, 502, 503, 504) and not last:
                print(f"  HTTP {e.code}, retrying in {delays[attempt]} s", file=sys.stderr)
                time.sleep(delays[attempt])
                continue
            return e.code, text
        except urllib.error.URLError as e:
            if not last:
                time.sleep(delays[attempt])
                continue
            return 0, str(e)
    return 0, "unreachable"


def request_json(method: str, url: str, payload=None) -> tuple[int, dict | str]:
    body = json.dumps(payload).encode() if payload is not None else None
    status, text = request(method, url, body, "application/json" if body is not None else None)
    try:
        return status, json.loads(text) if text else {}
    except ValueError:
        return status, text


def game_dir(arg: str) -> Path:
    """Accept '001-slug', 'games/001-slug' or any path to a Rojo project folder."""
    p = Path(arg)
    for cand in (p, ROOT / p, ROOT / "games" / arg):
        if (cand / "default.project.json").is_file():
            return cand.resolve()
    sys.exit(f"Not a game folder (no default.project.json): {arg}")


def load_slots() -> dict:
    return json.loads(SLOTS.read_text())


def save_slots(data: dict) -> None:
    SLOTS.write_text(json.dumps(data, indent=2) + "\n")


def find_slot(game: str, slot_index: int | None = None) -> tuple[dict, dict | None]:
    """Return (slots_data, slot). slot_index (1-based) forces a slot; otherwise the slot already
    assigned to this game, or the first unassigned one."""
    data = load_slots()
    slots = data["slots"]
    if slot_index is not None:
        if not 1 <= slot_index <= len(slots):
            sys.exit(f"--slot must be 1..{len(slots)}")
        return data, slots[slot_index - 1]
    slot = next((s for s in slots if s.get("game") == game), None)
    if slot is None:
        slot = next((s for s in slots if not s.get("game") and s.get("universeId") and s.get("placeId")), None)
    return data, slot


def slot_for_tests(game: str, slot_index: int | None) -> dict:
    _, slot = find_slot(game, slot_index)
    if slot is None:
        sys.exit("No slot for this game. Publish a --saved version first, or pass --slot N.")
    return slot


def run_luau(slot: dict, script: str, version: int | None, timeout_s: int = 300) -> dict:
    """Run a Luau script on a headless Roblox server with the place loaded (Open Cloud Luau Execution).
    Returns {"state", "results", "logs", "error"}."""
    u, p = slot["universeId"], slot["placeId"]
    base = f"/cloud/v2/universes/{u}/places/{p}"
    if version:
        base += f"/versions/{version}"
    status, task = request_json("POST", base + "/luau-execution-session-tasks",
                                {"script": script, "timeout": f"{timeout_s}s"})
    if status != 200 or not isinstance(task, dict):
        return {"state": "SUBMIT_FAILED", "results": [], "logs": [], "error": f"HTTP {status}: {str(task)[:800]}"}
    path = task.get("path", "")
    deadline = time.time() + timeout_s + 120
    while task.get("state") not in ("COMPLETE", "FAILED", "CANCELLED") and time.time() < deadline:
        time.sleep(3)
        status, polled = request_json("GET", f"/cloud/v2/{path}")
        if status == 200 and isinstance(polled, dict):
            task = polled
    logs: list[str] = []
    st, lg = request_json("GET", f"/cloud/v2/{path}/logs")
    if st == 200 and isinstance(lg, dict):
        for page in lg.get("luauExecutionSessionTaskLogs", []):
            logs.extend(page.get("messages", []))
    err = task.get("error")
    return {
        "state": task.get("state", "TIMEOUT"),
        "results": (task.get("output") or {}).get("results", []),
        "logs": logs,
        "error": f"{err.get('code')}: {err.get('message')}" if isinstance(err, dict) else err,
    }
