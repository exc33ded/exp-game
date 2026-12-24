"""Reads human motion from Quaternius' Universal Animation Library (CC0): where every bone is, over time, in Kit's
axes (facing -Y, Z up, metres). Plain numpy; the figure stands in a T pose at rest.
    python library.py UAL1_Standard.glb UAL2_Standard.glb     packs the clips Kit uses into human.npz"""
import json, os, struct, sys
import numpy as np
TYPES = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}
AXES = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)  # glTF to Blender

def mat(q):
    x, y, z, w = np.moveaxis(q/np.linalg.norm(q, axis=-1, keepdims=True), -1, 0)
    return np.stack([1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w), 2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w), 2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)], -1).reshape(q.shape[:-1]+(3, 3))

class Library:
    def __init__(self, path):
        raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; self.j = j = json.loads(raw[20:20+n]); self.bin = raw[28+n:]
        self.nodes = j["nodes"]; self.up = {c: i for i, x in enumerate(self.nodes) for c in x.get("children", [])}; self.clips = {a["name"]: a for a in j["animations"]}
        skin = j["skins"][0]["joints"]; self.order = []
        def walk(i): self.order.append(i); [walk(c) for c in self.nodes[i].get("children", [])]
        walk(next(i for i in range(len(self.nodes)) if i not in self.up)); self.bones = {self.nodes[i]["name"]: i for i in skin}
        inv = self._read(j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1); rest = np.linalg.inv(inv)
        self.rest = {self.nodes[i]["name"]: (AXES @ rest[k, :3, :3] @ AXES.T, AXES @ rest[k, :3, 3]) for k, i in enumerate(skin)}
    def _read(self, i):
        a = self.j["accessors"][i]; v = self.j["bufferViews"][a["bufferView"]]; assert a["componentType"] == 5126
        o = v.get("byteOffset", 0)+a.get("byteOffset", 0); k = TYPES[a["type"]]; return np.frombuffer(self.bin, "<f4", a["count"]*k, o).reshape(-1, k).astype(float)
    def length(self, name): return max(self.j["accessors"][s["input"]]["max"][0] for s in self.clips[name]["samplers"])
    def sample(self, name, ts):
        """bone -> (rotation change from the T pose [n,3,3], place [n,3]) at the times ts."""
        ts = np.asarray(ts, float); tr = {}; a = self.clips[name]
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]; t, v = self._read(s["input"])[:, 0], self._read(s["output"]); assert s.get("interpolation", "LINEAR") != "CUBICSPLINE"
            if c["target"]["path"] == "scale": continue
            i = np.clip(np.searchsorted(t, ts, "right")-1, 0, max(0, len(t)-2)); k = np.minimum(i+1, len(t)-1); u = np.clip((ts-t[i])/np.maximum(t[k]-t[i], 1e-9), 0, 1)[:, None]; b = v[k]
            if v.shape[1] == 4: b = b*np.where((v[i]*b).sum(1) < 0, -1, 1)[:, None]
            tr[c["target"]["node"], c["target"]["path"]] = v[i]*(1-u)+b*u
        W = {}; out = {}
        for i in self.order:
            x = self.nodes[i]; R = mat(tr.get((i, "rotation"), np.tile(x.get("rotation", (0, 0, 0, 1)), (len(ts), 1)).astype(float))); p = tr.get((i, "translation"), np.tile(x.get("translation", (0, 0, 0)), (len(ts), 1)).astype(float))
            if i in self.up: Q, o = W[self.up[i]]; W[i] = (Q @ R, o+(Q @ p[..., None])[..., 0])
            else: W[i] = (R, p)
        for n, i in self.bones.items(): out[n] = (AXES @ W[i][0] @ AXES.T @ self.rest[n][0].T, W[i][1] @ AXES.T)
        return out

USED = "Idle_Loop Jog_Fwd_Loop Sprint_Loop Jump_Start Jump_Loop Jump_Land Roll Hit_Chest Hit_Head Death01 Sword_Idle Sword_Attack Swim_Fwd_Loop Swim_Idle_Loop Interact Sword_Regular_A Sword_Regular_A_Rec Sword_Regular_B Sword_Regular_B_Rec Sword_Regular_C Sword_Heavy_Combo Sword_Block Sword_Dash Hit_Knockback ClimbUp_1m OverhandThrow Consume NinjaJump_Start NinjaJump_Idle_Loop".split()
if __name__ == "__main__":
    out = {}
    for path in sys.argv[1:]:
        L = Library(path); keep = [b for b in L.bones if b != "root" and "leaf" not in b]; out["bones"] = np.array([b.replace("Head", "head") for b in keep]); out["rest"] = np.array([L.rest[b][1] for b in keep], np.float32)
        for c in L.clips:
            if c in USED and c not in out: T = L.length(c); s = L.sample(c, np.linspace(0, T, round(T*30)+1)); out[c] = np.concatenate([np.concatenate([s[b][0].reshape(-1, 9), s[b][1]], 1)[:, None] for b in keep], 1).astype(np.float32)
    assert all(c in out for c in USED), [c for c in USED if c not in out]
    np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), "human.npz"), **out)
