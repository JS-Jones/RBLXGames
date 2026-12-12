"""Tiny numpy-only glTF 2.0 binary (.glb) writer and shape helpers for Roblox Model uploads.

    from mesh_glb import Mesh, icosphere, write_glb
    m = icosphere(3).scaled(1, 1.2, 1).with_color((0.8, 0.1, 0.1))
    write_glb("out.glb", [("Glove", m)])

Each (name, Mesh) becomes its own node, which Roblox imports as its own MeshPart named after the node.
Per-vertex colours go in COLOR_0. A Mesh may carry a PNG texture (bytes) plus UVs: it is embedded as a
baseColorTexture. Optional PBR maps (PNG bytes): `normal_png` -> normalTexture (tangent space, OpenGL green-up) and
`mr_png` -> metallicRoughnessTexture (glTF packing: roughness in G, metalness in B); with a map present the matching
factors are 1.0. `nrm` overrides the computed smooth normals (use it for hard edges); `tan` (n, 4) writes TANGENT.
Units are studs (Roblox imports glTF metres 1:1 as studs, see design/mesh-pipeline.md).
"""

import json
import struct
from dataclasses import dataclass, field

import numpy as np


@dataclass
class Mesh:
    pos: np.ndarray                    # (n, 3) float
    tri: np.ndarray                    # (m, 3) int
    col: np.ndarray | None = None      # (n, 3) float 0..1
    uv: np.ndarray | None = None       # (n, 2) float
    png: bytes | None = None
    extra: dict = field(default_factory=dict)
    nrm: np.ndarray | None = None      # (n, 3) explicit normals
    tan: np.ndarray | None = None      # (n, 4) tangents (xyz, w = bitangent sign)
    normal_png: bytes | None = None
    mr_png: bytes | None = None
    metallic: float = 0.0              # factors used when there is no metallicRoughness map
    roughness: float = 0.6

    def normals(self) -> np.ndarray:
        if self.nrm is not None:
            return self.nrm
        n = np.zeros_like(self.pos)
        a, b, c = (self.pos[self.tri[:, i]] for i in range(3))
        fn = np.cross(b - a, c - a)
        for i in range(3):
            np.add.at(n, self.tri[:, i], fn)
        ln = np.linalg.norm(n, axis=1, keepdims=True)
        return n / np.where(ln == 0, 1, ln)

    def scaled(self, x, y, z):
        return Mesh(self.pos * [x, y, z], self.tri, self.col, self.uv, self.png)

    def moved(self, x, y, z):
        return Mesh(self.pos + [x, y, z], self.tri, self.col, self.uv, self.png)

    def with_color(self, rgb):
        return Mesh(self.pos, self.tri, np.tile(np.asarray(rgb, float), (len(self.pos), 1)), self.uv, self.png)


def merge(meshes: list[Mesh]) -> Mesh:
    pos, tri, col, off = [], [], [], 0
    for m in meshes:
        pos.append(m.pos)
        tri.append(m.tri + off)
        col.append(m.col if m.col is not None else np.ones((len(m.pos), 3)))
        off += len(m.pos)
    return Mesh(np.vstack(pos), np.vstack(tri), np.vstack(col))


def icosphere(subdiv: int) -> Mesh:
    t = (1 + 5 ** 0.5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
         (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6),
         (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10),
         (8, 6, 7), (9, 8, 1)]
    verts = [np.array(p, float) / np.linalg.norm(p) for p in v]
    for _ in range(subdiv):
        cache, nf = {}, []

        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                p = verts[a] + verts[b]
                verts.append(p / np.linalg.norm(p))
                cache[key] = len(verts) - 1
            return cache[key]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        f = nf
    return Mesh(np.array(verts), np.array(f, dtype=np.int64))


def lathe(profile: list[tuple[float, float]], seg: int) -> Mesh:
    """Revolve (radius, y) points around Y. UV u = angle, v = profile index. Open ends are capped by r=0 points."""
    rows = len(profile)
    ang = np.linspace(0, 2 * np.pi, seg + 1)
    pos, uv = [], []
    for j, (r, y) in enumerate(profile):
        for i, a in enumerate(ang):
            pos.append((r * np.cos(a), y, r * np.sin(a)))
            uv.append((i / seg, j / (rows - 1)))
    tri = []
    w = seg + 1
    for j in range(rows - 1):
        for i in range(seg):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i, (j + 1) * w + i + 1
            tri += [(a, c, b), (b, c, d)]
    return Mesh(np.array(pos, float), np.array(tri, dtype=np.int64), uv=np.array(uv, float))


def write_glb(path: str, parts: list[tuple[str, Mesh]]) -> int:
    """Write a .glb; returns the total triangle count."""
    bin_ = bytearray()
    views, accessors, meshes, nodes, materials, textures, images = [], [], [], [], [], [], []

    def add(arr: np.ndarray, comp: int, typ: str, target: int | None, minmax=False) -> int:
        while len(bin_) % 4:
            bin_.append(0)
        data = arr.tobytes()
        view = {"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data)}
        if target:
            view["target"] = target
        views.append(view)
        bin_.extend(data)
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            acc["min"] = arr.min(axis=0).tolist()
            acc["max"] = arr.max(axis=0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    def add_png(png: bytes) -> int:
        while len(bin_) % 4:
            bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(png)})
        bin_.extend(png)
        images.append({"bufferView": len(views) - 1, "mimeType": "image/png"})
        textures.append({"source": len(images) - 1, "sampler": 0})
        return len(textures) - 1

    tris = 0
    for name, m in parts:
        attrs = {"POSITION": add(m.pos.astype(np.float32), 5126, "VEC3", 34962, True),
                 "NORMAL": add(m.normals().astype(np.float32), 5126, "VEC3", 34962)}
        if m.col is not None:
            attrs["COLOR_0"] = add(np.hstack([m.col, np.ones((len(m.col), 1))]).astype(np.float32), 5126, "VEC4", 34962)
        if m.tan is not None:
            attrs["TANGENT"] = add(m.tan.astype(np.float32), 5126, "VEC4", 34962)
        pbr = {"metallicFactor": float(m.metallic), "roughnessFactor": float(m.roughness)}
        mat = {"name": name + "Mat", "pbrMetallicRoughness": pbr}
        if m.uv is not None:
            attrs["TEXCOORD_0"] = add(m.uv.astype(np.float32), 5126, "VEC2", 34962)
        if m.png is not None:
            pbr["baseColorTexture"] = {"index": add_png(m.png)}
        if m.mr_png is not None:
            pbr["metallicRoughnessTexture"] = {"index": add_png(m.mr_png)}
            pbr["metallicFactor"] = 1.0
            pbr["roughnessFactor"] = 1.0
        if m.normal_png is not None:
            mat["normalTexture"] = {"index": add_png(m.normal_png)}
        materials.append(mat)
        idx = add(m.tri.astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        meshes.append({"name": name, "primitives": [{"attributes": attrs, "indices": idx, "material": len(materials) - 1}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
        tris += len(m.tri)
    while len(bin_) % 4:
        bin_.append(0)
    gltf = {"asset": {"version": "2.0", "generator": "RBLXGames mesh_glb"}, "scene": 0,
            "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
            "materials": materials, "accessors": accessors, "bufferViews": views,
            "buffers": [{"byteLength": len(bin_)}]}
    if images:
        gltf.update(images=images, textures=textures, samplers=[{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}])
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    with open(path, "wb") as fh:
        fh.write(out)
    return tris
