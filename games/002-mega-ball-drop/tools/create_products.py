#!/usr/bin/env python3
"""Create Mega Ball Drop's 7 game passes and 5 developer products through Open Cloud, then write their ids into
src/shared/Config.luau (Config.Monetization). Idempotent: anything that already exists BY NAME is reused, not created.

Usage (from the repo root):
    python3 games/002-mega-ball-drop/tools/create_products.py --dry-run      # no network, prints the plan + Config edit
    python3 games/002-mega-ball-drop/tools/create_products.py [--universe ID]

The universe defaults to the game's slot in slots.json. Needs an API key with the game-passes and developer-products
read + write scopes (the proxy injects it). Names, descriptions and prices follow GDD §17 / Content.Robux;
icons come from store/products/.
"""

import json
import re
import sys
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parent
ROOT = GAME.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from roblox_api import load_slots, request  # noqa: E402

CONFIG = GAME / "src" / "shared" / "Config.luau"
ICONS = GAME / "store" / "products"

# (Config key, name, description, Robux, icon)
PASSES = [
    ("DoubleTickets", "x2 Tickets", "Every drop pays double, forever: bins, pegs and jackpots.", 399, "pass_x2tickets.png"),
    ("DoubleBalls", "x2 Balls", "Carry twice the balls on every pick-up.", 349, "pass_x2balls.png"),
    ("SpeedCoil", "Speed Coil", "Walk 25% faster. Toggle it on the HUD.", 99, "pass_speedcoil.png"),
    ("JumpCoil", "Jump Coil", "Jump higher, and Super Jump one extra floor.", 99, "pass_jumpcoil.png"),
    ("FlyingCarpet", "Flying Carpet", "Fly to any floor you've unlocked.", 299, "pass_carpet.png"),
    ("Vip", "VIP", "+10% Tickets, a gold VIP tag, the VIP Gold ball and the Gold Dust trail.", 199, "pass_vip.png"),
    ("AllFloors", "All Floors", "Unlock all 10 floors of the tower right away, from Tippy Toes to Star Summit.", 999, "pass_allfloors.png"),
]
PRODUCTS = [
    ("TicketHandful", "Ticket Handful", "A handful of Tickets, sized to your drops.", 19, "dp_handful.png"),
    ("TicketBucket", "Ticket Bucket", "A bucket of Tickets, sized to your drops.", 79, "dp_bucket.png"),
    ("TicketCrate", "Ticket Crate", "A crate of Tickets, sized to your drops.", 249, "dp_crate.png"),
    ("TicketVault", "Ticket Vault", "A whole vault of Tickets, sized to your drops.", 699, "dp_vault.png"),
    ("ServerFever", "Server FEVER", "Start FEVER for everyone in the server: 2x Tickets for 30 seconds.", 49, "dp_serverfever.png"),
    ("StarterBundle", "Starter Bundle", "One-time early-bird pack: a big Tickets boost, 30 minutes of 2x Tickets and the exclusive Sunburst ball skin.", 79, "dp_starterbundle.png"),
]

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
            sys.exit(f"Config.Monetization has no '{key} = {{ id = ...' entry")
    if dry:
        changed = sum(1 for a, b in zip(src.splitlines(), new.splitlines()) if a != b)
        print(f"[dry-run] Config.luau: {changed} line(s) would change")
        return
    CONFIG.write_text(new)
    print(f"Wrote {len(ids)} ids into {CONFIG.relative_to(ROOT)}")


def main(argv: list[str]) -> int:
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
