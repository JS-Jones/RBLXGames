#!/usr/bin/env python3
"""Create a game's Robux game passes and developer products through Open Cloud, then write their ids into the game's
Config (any `Key = { id = N` entry, e.g. Config.Robux.passes / products for Kit.Server.Robux). Idempotent: anything
that already exists BY NAME is reused, not created. Generalised from game 002's tools/create_products.py (Kit v2).

Usage (from the repo root):
    python3 scripts/create_products.py games/NNN-slug --dry-run     # no network: prints the plan and the Config edit
    python3 scripts/create_products.py games/NNN-slug [--universe ID]
    python3 scripts/create_products.py games/NNN-slug --check            # read-only: is the API key allowed?
Run --check in Phase 0 / Phase 3: in game 002 a missing scope blocked shipping for a day. If it fails, ask the owner to
add the game-passes and developer-products read + write scopes to the key early (or to create the products by hand).

The spec is games/NNN-slug/store/products.json:
    { "config": "src/shared/Config.luau",          (optional; this is the default)
      "passes":   [ { "key": "DoubleCoins", "name": "x2 Coins", "desc": "...", "robux": 199, "icon": "pass_x2.png" } ],
      "products": [ { "key": "CoinPouch", "name": "Coin Pouch", "desc": "...", "robux": 25, "icon": "dp_pouch.png" } ] }
Icons are PNGs in games/NNN-slug/store/products/ (512x512, our own art). Names <= 50 chars, prices >= 1.
The universe defaults to the game's slot in slots.json. The API key (proxy-injected) needs the game-passes and
developer-products read + write scopes. Run it ONCE per game in Phase 7 (or when a product is added), then publish.
Never create products for a game that isn't ours, and never price a pass below 25 R$ without the owner's say-so.
"""

import json
import re
import sys
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from roblox_api import load_slots, request  # noqa: E402

GAME = Path(".")
CONFIG = Path(".")
ICONS = Path(".")
PASSES: list = []
PRODUCTS: list = []


KINDS = {
    "pass": {
        "base": "/game-passes/v1/universes/{u}/game-passes",
        "list": "/game-passes/v1/universes/{u}/game-passes/creator",
        "items": ("gamePasses", "data"),
        "id": ("gamePassId", "id"),
    },
    "product": {
        "base": "/developer-products/v2/universes/{u}/developer-products",
        "list": "/developer-products/v2/universes/{u}/developer-products/creator",
        "items": ("developerProducts", "data"),
        "id": ("productId", "id"),
    },
}


def pick(d: dict, keys: tuple) -> object:
    for k in keys:
        if k in d:
            return d[k]
    return None


def existing(kind: str, universe: int) -> dict[str, int]:
    spec = KINDS[kind]
    out: dict[str, int] = {}
    token = ""
    for _ in range(50):
        url = spec["list"].format(u=universe) + "?pageSize=100" + (f"&pageToken={token}" if token else "")
        st, text = request("GET", url)
        if st != 200:
            sys.exit(f"List {kind}s failed: HTTP {st} {text[:400]}")
        data = json.loads(text or "{}")
        for item in pick(data, spec["items"]) or []:
            name, ident = item.get("name"), pick(item, spec["id"])
            if name and ident:
                out[name] = int(ident)
        token = data.get("nextPageToken") or ""
        if not token:
            break
    return out


def multipart(fields: dict[str, str], icon: Path) -> tuple[bytes, str]:
    boundary = uuid.uuid4().hex
    parts = []
    for k, v in fields.items():
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode())
    parts.append(
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"imageFile\"; filename=\"{icon.name}\"\r\n"
        f"Content-Type: image/png\r\n\r\n".encode() + icon.read_bytes() + b"\r\n")
    parts.append(f"--{boundary}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def create(kind: str, universe: int, name: str, desc: str, price: int, icon: Path) -> int:
    spec = KINDS[kind]
    body, ctype = multipart({"name": name, "description": desc, "price": str(price), "isForSale": "true"}, icon)
    st, text = request("POST", spec["base"].format(u=universe), body, ctype)
    if st not in (200, 201):
        sys.exit(f"Create {kind} '{name}' failed: HTTP {st} {text[:400]}")
    ident = pick(json.loads(text or "{}"), spec["id"])
    if not ident:
        sys.exit(f"Create {kind} '{name}': no id in {text[:300]}")
    return int(ident)


def write_ids(ids: dict[str, int], dry: bool) -> None:
    src = CONFIG.read_text()
    new = src
    for key, ident in ids.items():
        pat = re.compile(r"(\b" + re.escape(key) + r"\s*=\s*\{\s*id\s*=\s*)\d+")
        new, n = pat.subn(lambda m: m.group(1) + str(ident), new, count=1)
        if n != 1:
            sys.exit(f"{CONFIG.name} has no '{key} = {{ id = ...' entry")
    if dry:
        changed = sum(1 for a, b in zip(src.splitlines(), new.splitlines()) if a != b)
        print(f"[dry-run] Config.luau: {changed} line(s) would change")
        return
    CONFIG.write_text(new)
    print(f"Wrote {len(ids)} ids into {CONFIG.relative_to(ROOT)}")


def load_spec(game: Path) -> None:
    global GAME, CONFIG, ICONS, PASSES, PRODUCTS
    GAME = game.resolve()
    spec_path = GAME / "store" / "products.json"
    if not spec_path.is_file():
        sys.exit(f"Missing {spec_path} (see this script's header)")
    spec = json.loads(spec_path.read_text())
    CONFIG = GAME / spec.get("config", "src/shared/Config.luau")
    ICONS = GAME / "store" / "products"

    def rows(key: str) -> list:
        return [(r["key"], r["name"], r.get("desc", ""), int(r["robux"]), r["icon"]) for r in spec.get(key, [])]

    PASSES, PRODUCTS = rows("passes"), rows("products")


def main(argv: list[str]) -> int:
    pos = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] != "--universe")]
    if not pos:
        print(__doc__)
        return 2
    load_spec(Path(pos[0]))
    dry = "--dry-run" in argv
    universe = None
    if "--universe" in argv:
        universe = int(argv[argv.index("--universe") + 1])
    else:
        for s in load_slots().get("slots", []):
            if s.get("game") == GAME.name:
                universe = int(s["universeId"])
    if not universe:
        print("No universe: pass --universe ID or assign the game a slot")
        return 1
    for _, _, _, _, icon in PASSES + PRODUCTS:
        if not (ICONS / icon).is_file():
            print(f"Missing icon {ICONS / icon}")
            return 1
    for kind, rows in (("pass", PASSES), ("product", PRODUCTS)):
        for key, name, desc, price, _ in rows:
            if len(name) > 50 or len(desc) > 1000 or price < 1:
                print(f"Bad {kind} definition: {key}")
                return 1
    if "--check" in argv:
        for kind in ("pass", "product"):
            st, text = request("GET", KINDS[kind]["list"].format(u=universe) + "?pageSize=1")
            print(f"  {'OK  ' if st == 200 else 'FAIL'} list {kind} items: HTTP {st}" + ("" if st == 200 else f" {text[:200]}"))
            if st != 200:
                return 1
        return 0
    print(f"Universe {universe}: {len(PASSES)} passes, {len(PRODUCTS)} products")
    ids: dict[str, int] = {}
    for kind, rows in (("pass", PASSES), ("product", PRODUCTS)):
        have = {} if dry else existing(kind, universe)
        for key, name, desc, price, icon in rows:
            if name in have:
                ids[key] = have[name]
                print(f"  {kind:7} {name:15} exists  id={have[name]}")
            elif dry:
                ids[key] = 0
                print(f"  {kind:7} {name:15} would create: {price} R$, icon {icon}")
            else:
                ids[key] = create(kind, universe, name, desc, price, ICONS / icon)
                print(f"  {kind:7} {name:15} created id={ids[key]}")
    write_ids(ids, dry)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
