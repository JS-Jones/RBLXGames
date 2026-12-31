#!/usr/bin/env python3
"""Set the Robux price of a game's existing game passes / developer products through Open Cloud (owner decisions only).

Usage (from the repo root):
    python3 scripts/set_prices.py --list                       # print every pass / product: id, name, price, for sale
    python3 scripts/set_prices.py pass:ID=PRICE product:ID=PRICE ...   [--universe ID] [--dry-run]
The universe defaults to game 002's slot. Only the price changes (name, description, icon and sale state are kept).
"""
import json
import sys
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from roblox_api import request  # noqa: E402

UNIVERSE = 10782016481
BASE = {
    "pass": "/game-passes/v1/universes/{u}/game-passes",
    "product": "/developer-products/v2/universes/{u}/developer-products",
}
LIST = {k: v + "/creator" for k, v in BASE.items()}


def listing(kind: str, u: int) -> list[dict]:
    out, token = [], ""
    for _ in range(20):
        st, text = request("GET", LIST[kind].format(u=u) + "?pageSize=100" + (f"&pageToken={token}" if token else ""))
        if st != 200:
            sys.exit(f"list {kind}: HTTP {st} {text[:300]}")
        data = json.loads(text or "{}")
        out += data.get("gamePasses") or data.get("developerProducts") or data.get("data") or []
        token = data.get("nextPageToken") or ""
        if not token:
            break
    return out


def price_of(item: dict):
    pi = item.get("priceInformation") or {}
    return pi.get("defaultPriceInRobux", item.get("price"))


def patch(kind: str, u: int, ident: int, price: int) -> None:
    b = uuid.uuid4().hex
    body = f"--{b}\r\nContent-Disposition: form-data; name=\"price\"\r\n\r\n{price}\r\n--{b}--\r\n".encode()
    st, text = request("PATCH", BASE[kind].format(u=u) + f"/{ident}", body, f"multipart/form-data; boundary={b}")
    if st not in (200, 204):
        sys.exit(f"set {kind} {ident} -> {price}: HTTP {st} {text[:300]}")
    print(f"  {kind} {ident}: price set to {price}")


def main(argv: list[str]) -> int:
    u = int(argv[argv.index("--universe") + 1]) if "--universe" in argv else UNIVERSE
    if "--list" in argv:
        for kind in BASE:
            for it in listing(kind, u):
                ident = it.get("gamePassId") or it.get("productId") or it.get("id")
                print(f"{kind:7} {ident:>12} {str(it.get('name')):18} price {price_of(it)} forSale {it.get('isForSale')}")
        return 0
    for arg in argv:
        if ":" in arg and "=" in arg:
            kind, rest = arg.split(":", 1)
            ident, price = rest.split("=", 1)
            if "--dry-run" in argv:
                print(f"  would set {kind} {ident} -> {price}")
            else:
                patch(kind, u, int(ident), int(price))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
