# Mesh pipeline spike (game 003), 2026-12-12

Goal: real high-poly meshes (boss, guns) made in Python, uploaded group-owned, loaded in game. **Result: it works end to end.**

## Commands (run from the repo root)
```
python3 scripts/mesh_test.py /tmp/x/test.glb             # 3 nodes: Glove (vertex colours), Blaster (PNG texture), Base
python3 scripts/mesh_test.py /tmp/x/big.glb --big 30000  # one icosphere node, 81,920 tris (cap probe)
python3 scripts/upload_asset.py /tmp/x/test.glb --name "003 mesh test"   # .glb/.gltf/.fbx -> assetType Model
python3 scripts/upload_asset.py --status <assetId>
python3 scripts/luau_test.py games/003-vacuum-champ --slot 5 scripts/mesh_probe.luau
```
- `scripts/mesh_glb.py`: numpy-only GLB writer (POSITION, NORMAL, COLOR_0, TEXCOORD_0, embedded PNG baseColorTexture),
  one glTF node per named part, plus `icosphere`, `lathe`, `merge` helpers. No trimesh needed (trimesh was only used to validate).
- `scripts/upload_asset.py`: now also takes `.glb` (`model/gltf-binary`), `.gltf`, `.fbx` and defaults those to
  assetType `Model`; polls up to 300 s for models and prints `processing=Ns`. Audio/image behaviour unchanged.

## What happened (real results)
| Asset | Tris | Upload + processing | Moderation |
|---|---|---|---|
| 139455046610966 "003 mesh test" (3 nodes) | 6,128 | 7 s total (op done in 6 s) | Approved at once |
| 120298335440387 "003 mesh test mid" | 20,480 | 6 s | Approved at once |
| 129106835100570 "003 mesh test big" | 81,920 | 10 s | Approved at once |

`InsertService:LoadAsset(id)` on the slot-5 server (place 121635570982727) worked in 0.13-0.47 s and returns:
`Model 'Model' > Model '<displayName>' > Model '<Node>_Node' > MeshPart '<Node>'` (one MeshPart per glTF node).
- **Sizes are 1:1**: glTF units = studs. Glove bbox 2.08 x 2.45 x 2.30, Base 5 x 0.3 x 5, sphere r=2 -> 4x4x4.
- **Positions are kept** (node layout survives, each part at its own place). **Z is flipped**: Blaster authored at
  z=+3 arrived at z=-3 (glTF +Z forward vs Roblox -Z forward). Author models facing +Z in glTF, or negate Z.
- **Texture: kept.** The embedded PNG became its own group-owned Image asset (99015820208994, Approved) and was
  set as `MeshPart.TextureID`. No SurfaceAppearance is created. Each node also became a separate `Mesh` asset.
- MeshParts arrive **unanchored**, Plastic, Color default grey (163,162,165), CollisionFidelity Default,
  RenderFidelity Automatic, DoubleSided false, no welds. Our code must anchor/weld and set fidelity.
- **Vertex colours: NOT verified.** The server can't read mesh data: `AssetService:CreateEditableMeshAsync` failed with
  "EditableMesh is not accessible. Go to the Security Tab in Experience Settings to enable this API.", and
  `/asset-delivery-api/v1/assetId/<mesh>` returns 403 "Scope not authorized" for our key. Headless = no render to look at.
- **Triangle cap: NOT verified.** The 81,920-tri sphere uploaded and loaded as one 4x4x4 MeshPart with no error, so
  Open Cloud does not reject >20k; whether Roblox decimated it is unknown (same EditableMesh blocker).
  Documented Roblox limit is 20,000 tris per mesh: treat 20k per MeshPart as the hard design cap.
- Gun/boss meshes made this way are our own geometry, so they're within the "original assets" rule.

## Limits to design around
- <= 20k tris per MeshPart (stay ~10-15k for safety); split anything bigger into nodes, one MeshPart each.
- Colour via **texture** (proven). Vertex colours are optional/unverified; never rely on them alone.
- Moderation was instant in this test, but a fallback is still required: if LoadAsset fails, show a Part-built stand-in.
- LoadAsset of a group-owned Model works in our group-owned experiences; untested from a user-owned place.
- One upload makes 1 Model + N Mesh + up to N Image assets; re-uploading makes new IDs (store IDs in a shared config).

## Recommended pipeline
1. `games/003-vacuum-champ/meshes/build.py` (art owner) builds each model from mesh_glb helpers (lathe, swept tubes,
   metaballs/marching-cubes for the muscle body) and paints one 512-1024 px PNG atlas per part with PIL
   (skin shading, face mark, chrome bands, dust bin), UVs from the generator.
2. **Boss = one .glb, ~8-10 nodes** so it can be posed/animated in code: `Torso` (cyclone canister + back, ~15k),
   `Head` (~12k), `ArmL/ArmR` upper+fore (~8k each), `GloveL/GloveR` (~5k), `Wand` + `FloorHead` (~6k), `WheelL/WheelR`
   (~3k), `Handle` (~3k). Author each node around its own joint pivot, then in Luau build Motor6Ds between the
   MeshParts (Torso as PrimaryPart) and animate by tweening Motor6D.C0 (bob-and-weave, punch, KO), no AnimationTrack upload needed.
3. **Guns = one .glb per gun**, 3-5 nodes (Body, Barrel, Mag, Glow/Emissive, Grip), 3-8k tris each; the Glow node gets
   Material Neon in code. Load once on the server into ReplicatedStorage, clone into Tools; weld to Handle.
4. Upload with `upload_asset.py`, record IDs in `src/shared/MeshIds.luau`; a server test LoadAssets every ID and checks
   the node names/sizes (as `scripts/mesh_probe.luau` does). Keep a Part-based fallback model for each.
5. Ask the owner once to enable "Allow Mesh / Image APIs" (Security tab) on slot 5 if we want to verify tri counts and
   vertex colours with EditableMesh; not needed for the textured pipeline above.

## PBR maps probe (Route A), 2026-12-12: WORKS
`scripts/mesh_glb.py` now writes `normalTexture` and `metallicRoughnessTexture` (glTF packing: G = roughness,
B = metalness; factors 1.0 when a map is present), optional explicit normals (`nrm`) and `TANGENT` (`tan`).
| Asset | GLB content | What LoadAsset on slot 5 returned |
|---|---|---|
| 134512477715232 "003 pbr map probe" | colour + normal + metallicRoughness maps | MeshPart with **TextureID empty** and a **SurfaceAppearance child** (AlphaMode Overlay, Color 1,1,1) |
| 97517529825661 "003 normal map probe" | normal map only, no colour map | MeshPart with a **SurfaceAppearance child** too: the normal map alone triggers it |
- So Open Cloud's glTF importer turns any PBR map into a SurfaceAppearance; the base-colour-only path (earlier spike)
  still gives `MeshPart.TextureID` and no SurfaceAppearance.
- Server scripts can't read `ColorMap/NormalMap/MetalnessMap/RoughnessMap` ("lacking capability Plugin"), so the map IDs
  themselves are unverifiable headless; the SurfaceAppearance only appears when a PBR map is embedded, which is the
  evidence that the maps were carried. Green-up orientation is still unverified until a render/Studio look.
- Use: every boss node except `Bin` ships colour + normal + metallicRoughness. `Bin` ships colour only (TextureID) so
  `Transparency` behaves as before. Don't set `MeshPart.TextureID` in code on SA nodes (it's ignored under an SA).
