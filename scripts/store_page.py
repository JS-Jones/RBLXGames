#!/usr/bin/env python3
"""Make a game's Roblox store page complete: name, description, icon, thumbnails, and Public visibility.

Usage:
    python3 scripts/store_page.py <game> [--slot N] [--keep-private] [--dry-run]

Reads <game>/game.json (name, description, optional serverSize) and <game>/store/ (icon.png, thumb_*.png from store_art.py).
- Uploads the images as group-owned Image assets (cached in store/assets.json, so unchanged files aren't re-uploaded)
- Sets the place's display name, description, icon and detail-page thumbnails
- Sets the experience's name and description, and makes it PUBLIC (unless --keep-private)
Every step is reported; failures don't stop the other steps. Exit code 1 if anything failed.
publish.py runs this automatically after a Published upload.
"""

import hashlib
import json
import sys
import time
import uuid

from roblox_api import find_slot, game_dir, load_slots, request, request_json


def upload_image(path, name, group):
    meta = {"assetType": "Image", "displayName": name[:50], "description": "Store art by RBLXGames studio.",
            "creationContext": {"creator": {"groupId": group}}}
    b = uuid.uuid4().hex
    body = b"".join([
        f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n"
        f"{json.dumps(meta)}\r\n".encode(),
        f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{path.name}\"\r\n"
        f"Content-Type: image/png\r\n\r\n".encode(),
        path.read_bytes(), f"\r\n--{b}--\r\n".encode(),
    ])
    st, text = request("POST", "/assets/v1/assets", body, f"multipart/form-data; boundary={b}")
    if st != 200:
        return None, f"HTTP {st} {text[:300]}"
    return wait_op(json.loads(text))


def wait_op(op):
    path = op.get("path") or f"operations/{op.get('operationId')}"
    for _ in range(40):
        if op.get("done"):
            break
        time.sleep(3)
        st, polled = request_json("GET", f"/assets/v1/{path}")
        if st == 200 and isinstance(polled, dict):
            op = polled
    if not op.get("done"):
        return None, "operation still running"
    if op.get("error"):
        return None, json.dumps(op.get("metadata") or op["error"])[:400]
    return (op.get("response") or {}).get("assetId", "ok"), None


def patch_place_asset(place, meta, mask):
    b = uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n"
            f"{json.dumps(dict(meta, assetId=str(place)))}\r\n--{b}--\r\n").encode()
    st, text = request("PATCH", f"/assets/v1/assets/{place}?updateMask={mask}", body, f"multipart/form-data; boundary={b}")
    if st != 200:
        return False, f"HTTP {st} {text[:300]}"
    _, err = wait_op(json.loads(text))
    return err is None, err


def main() -> int:
    argv = sys.argv[1:]
    slot_index = None
    if "--slot" in argv:
        i = argv.index("--slot")
        slot_index = int(argv[i + 1])
        del argv[i:i + 2]
    keep_private = "--keep-private" in argv
    dry = "--dry-run" in argv
    argv = [a for a in argv if not a.startswith("--")]
    if len(argv) != 1:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    _, slot = find_slot(gdir.name, slot_index)
    if slot is None:
        print("No slot for this game.")
        return 1
    universe, place = slot["universeId"], slot["placeId"]
    group = str(load_slots().get("groupId"))
    meta = json.loads((gdir / "game.json").read_text())
    name, desc = meta["name"][:50], meta.get("description", "")[:1000]
    store = gdir / "store"
    images = [store / "icon.png"] + sorted(store.glob("thumb_*.png")) if store.is_dir() else []
    images = [p for p in images if p.is_file()]
    print(f"Store page for {name}: universe {universe}, place {place}, {len(images)} image(s)"
          f"{', keep private' if keep_private else ', make PUBLIC'}")
    if dry:
        return 0
    failures = []

    def step(label, ok, err=None):
        print(f"  {'OK  ' if ok else 'FAIL'} {label}" + ("" if ok else f": {err}"))
        if not ok:
            failures.append(label)

    st, r = request_json("PATCH", f"/cloud/v2/universes/{universe}/places/{place}?updateMask=displayName,description",
                         {"displayName": name, "description": desc})
    step("place name + description", st == 200, f"HTTP {st} {str(r)[:200]}")

    if meta.get("serverSize"):  # e.g. 1 for single-player games (game 005); read back, never trust the PATCH
        want = int(meta["serverSize"])
        request_json("PATCH", f"/cloud/v2/universes/{universe}/places/{place}?updateMask=serverSize", {"serverSize": want})
        st, r = request_json("GET", f"/cloud/v2/universes/{universe}/places/{place}")
        got = r.get("serverSize") if isinstance(r, dict) else None
        step(f"server size {want}", st == 200 and got == want, f"HTTP {st}, read back {got}")

    cache_file = store / "assets.json"
    cache = json.loads(cache_file.read_text()) if cache_file.is_file() else {}
    ids = {}
    for img in images:
        digest = hashlib.sha1(img.read_bytes()).hexdigest()
        if cache.get(img.name, {}).get("sha1") == digest:
            ids[img.name] = cache[img.name]["assetId"]
            continue
        aid, err = upload_image(img, f"{name} {img.stem}", group)
        step(f"upload {img.name}", aid is not None, err)
        if aid:
            ids[img.name] = aid
            cache[img.name] = {"sha1": digest, "assetId": aid}
    if images:
        cache_file.write_text(json.dumps(cache, indent=2) + "\n")
    if "icon.png" in ids:
        ok, err = patch_place_asset(place, {"icon": f"assets/{ids['icon.png']}"}, "icon")
        step("icon", ok, err)
    thumbs = [n for n in sorted(ids) if n.startswith("thumb_")]
    if thumbs:
        previews = [{"asset": f"assets/{ids[n]}", "altText": f"{name} screenshot {i + 1}"} for i, n in enumerate(thumbs)]
        ok, err = patch_place_asset(place, {"previews": previews}, "previews")
        step(f"{len(thumbs)} thumbnail(s)", ok, err)

    st, r = request_json("PATCH", f"/cloud/v2/universes/{universe}?updateMask=displayName,description",
                         {"displayName": name, "description": desc})
    step("experience name + description", st == 200, f"HTTP {st} {str(r)[:200]}")
    if not keep_private:
        st, r = request_json("PATCH", f"/cloud/v2/universes/{universe}?updateMask=visibility", {"visibility": "PUBLIC"})
        # Roblox can answer 200 yet keep the experience PRIVATE (e.g. the owner hasn't completed the Maturity &
        # Compliance questionnaire in Creator Hub), so check the returned field rather than the status code.
        got = r.get("visibility") if isinstance(r, dict) else None
        # read it back too: only a GET that says PUBLIC counts
        st2, r2 = request_json("GET", f"/cloud/v2/universes/{universe}")
        if st2 == 200 and isinstance(r2, dict):
            got = r2.get("visibility", got)
        step("visibility PUBLIC (read back)", st == 200 and got == "PUBLIC",
             f"HTTP {st}, visibility={got}. If PRIVATE: complete the Maturity & Compliance questionnaire in Creator Hub, then rerun")

    print(f"Store page: https://www.roblox.com/games/{place}")
    if failures:
        print(f"{len(failures)} step(s) failed: {', '.join(failures)}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
