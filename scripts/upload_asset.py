#!/usr/bin/env python3
"""Upload audio, an image or a 3D model to Roblox as an asset owned by the studio's group (Open Cloud Assets API).

Usage:
    python3 scripts/upload_asset.py <file.ogg|.mp3|.png|.jpg> --name "Game - Track" [--description "..."] [--type Audio|Image|Decal]
    python3 scripts/upload_asset.py <file.glb|.gltf|.fbx> --name "003 mesh test"   # assetType Model (one MeshPart per node)
    python3 scripts/upload_asset.py --status <assetId>      # check moderation state

Prints `assetId=N` and the moderation state (Approved / Reviewing / Rejected).
The sound plays in games only once it's Approved; until then it's silent. lib/Sfx handles that.
The API key needs the asset read and write permissions for the group. Monthly audio upload limits apply.
"""

import json
import sys
import time
import uuid
from pathlib import Path

from roblox_api import load_slots, request, request_json

CONTENT_TYPES = {".ogg": "audio/ogg", ".mp3": "audio/mpeg", ".wav": "audio/wav", ".flac": "audio/flac",
                 ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
                 ".glb": "model/gltf-binary", ".gltf": "model/gltf+json", ".fbx": "model/fbx"}


def moderation(asset_id: str) -> str:
    st, info = request_json("GET", f"/assets/v1/assets/{asset_id}?readMask=moderationResult")
    if st == 200 and isinstance(info, dict):
        return (info.get("moderationResult") or {}).get("moderationState", "Unknown")
    return f"unknown (HTTP {st})"


def upload(path: Path, name: str, description: str, asset_type: str | None = None) -> int:
    group = str(load_slots().get("groupId", ""))
    if not group:
        print("slots.json needs a groupId")
        return 1
    ctype = CONTENT_TYPES.get(path.suffix.lower())
    if not ctype:
        print(f"Unsupported file type {path.suffix}")
        return 1
    if asset_type is None:
        asset_type = "Audio" if ctype.startswith("audio") else "Model" if ctype.startswith("model") else "Image"
    meta = {
        "assetType": asset_type,
        "displayName": name[:50],
        "description": description[:1000],
        "creationContext": {"creator": {"groupId": group}},
    }
    boundary = uuid.uuid4().hex
    body = b"".join([
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n"
        f"Content-Type: application/json\r\n\r\n{json.dumps(meta)}\r\n".encode(),
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{path.name}\"\r\n"
        f"Content-Type: {ctype}\r\n\r\n".encode(),
        path.read_bytes(),
        f"\r\n--{boundary}--\r\n".encode(),
    ])
    st, text = request("POST", "/assets/v1/assets", body, f"multipart/form-data; boundary={boundary}")
    if st != 200:
        print(f"Upload failed: HTTP {st} {text[:600]}")
        return 1
    op = json.loads(text)
    op_path = op.get("path") or f"operations/{op.get('operationId')}"
    t0 = time.time()
    for _ in range(100 if asset_type == "Model" else 40):
        if op.get("done"):
            break
        time.sleep(3)
        st, polled = request_json("GET", f"/assets/v1/{op_path}")
        if st == 200 and isinstance(polled, dict):
            op = polled
    if not op.get("done"):
        print(f"Upload still processing; check later. operation={op_path}")
        return 1
    resp = op.get("response") or {}
    asset_id = resp.get("assetId")
    if not asset_id:
        print(f"Upload finished without an asset id: {json.dumps(op)[:600]}")
        return 1
    state = (resp.get("moderationResult") or {}).get("moderationState") or moderation(asset_id)
    print(f"assetId={asset_id}")
    print(f"processing={time.time() - t0:.0f}s")
    print(f"moderation={state}")
    return 0


def main() -> int:
    argv = sys.argv[1:]
    if "--status" in argv:
        aid = argv[argv.index("--status") + 1]
        print(f"assetId={aid}\nmoderation={moderation(aid)}")
        return 0
    opts = {}
    for flag in ("--name", "--description", "--type"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = argv[i + 1]
            del argv[i:i + 2]
    if len(argv) != 1 or "--name" not in opts:
        print(__doc__)
        return 2
    path = Path(argv[0])
    if not path.is_file():
        print(f"No such file: {path}")
        return 1
    return upload(path, opts["--name"], opts.get("--description", "Original content by RBLXGames studio."), opts.get("--type"))


if __name__ == "__main__":
    sys.exit(main())
