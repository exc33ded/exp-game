"""Builds every character with a skeleton and animations, and renders their cards. Run inside Blender."""
import math
import os

import bpy
from mathutils import Matrix, Vector

ROOT = r"E:\Projects\Exp-Game"
exec(compile(open(os.path.join(ROOT, "art", "concept", "rig.py"), encoding="utf-8").read(), "rig.py", "exec"), globals())
MODELS, CARDS = os.path.join(ROOT, "climb", "models"), os.path.join(ROOT, "climb", "cards")

SCENE = "Climb Characters"
old = bpy.data.scenes.get(SCENE)
S = bpy.data.scenes.new(SCENE + " new")
bpy.context.window.scene = S
if old:
    for o in list(old.collection.all_objects):
        bpy.data.objects.remove(o)
    bpy.data.scenes.remove(old)
S.name = SCENE
S.render.fps = 30
for a in list(bpy.data.actions):
    if a.name.split("_")[0] in ("climber", "odran", "wren", "isaura", "sentinel", "weigher", "inkbeast"):
        bpy.data.actions.remove(a)

M = material
OUTLINE = M("Ch outline", (0.012, 0.010, 0.022), 1)
OUTLINE.use_backface_culling = True
_t = OUTLINE.node_tree  # the outline must not cast shadows of its own
_out = next(n for n in _t.nodes if n.type == "OUTPUT_MATERIAL")
_mix, _ray, _dark, _clear = (_t.nodes.new("ShaderNode" + n) for n in ("MixShader", "LightPath", "Emission", "BsdfTransparent"))
_dark.inputs[0].default_value = (0.012, 0.010, 0.022, 1)
for _a, _b in ((next(o for o in _ray.outputs if o.name == "Is Shadow Ray"), _mix.inputs[0]), (_dark.outputs[0], _mix.inputs[1]), (_clear.outputs[0], _mix.inputs[2]), (_mix.outputs[0], _out.inputs[0])):
    _t.links.new(_a, _b)
SKIN, SKIN2 = M("Ch skin", (0.66, 0.36, 0.21)), M("Ch skin dark", (0.32, 0.15, 0.075))
WHITE, INKY = M("Ch eye white", (0.86, 0.83, 0.76), 0.4), M("Ch black", (0.018, 0.014, 0.03), 0.35)
NAVY, TEAL, SAND = M("Ch navy", (0.045, 0.085, 0.23)), M("Ch teal cloth", (0.02, 0.27, 0.33)), M("Ch sand cloth", (0.52, 0.37, 0.20))
HIDE, HIDE2 = M("Ch leather", (0.23, 0.095, 0.035), 0.6), M("Ch dark leather", (0.075, 0.038, 0.025), 0.6)
GOLD, IRON = M("Ch brass", (0.72, 0.38, 0.09), 0.35, 0.75), M("Ch iron", (0.17, 0.18, 0.23), 0.45, 0.6)
BROWN, GINGER, SNOW = M("Ch brown hair", (0.10, 0.042, 0.02)), M("Ch red hair", (0.55, 0.115, 0.02)), M("Ch white hair", (0.72, 0.69, 0.64))
CRIMSON, WINE = M("Ch crimson", (0.42, 0.028, 0.03)), M("Ch wine", (0.17, 0.012, 0.03))
CREAM, OLIVE = M("Ch linen", (0.62, 0.52, 0.35)), M("Ch olive", (0.12, 0.16, 0.075))
G_MIND, G_MIGHT, G_HEART, G_WARM = (M("Ch glow " + n, c, 0.4, 0, 3) for n, c in
                                    (("mind", (0.04, 0.6, 0.85)), ("might", (1, 0.22, 0.03)), ("heart", (1, 0.10, 0.32)), ("warm", (1, 0.55, 0.18))))
GHOST, GHOST2, GHOST3 = M("Ch ghost skin", (0.40, 0.75, 0.90), 0.5, 0, 0.5, 0.86), M("Ch ghost dress", (0.10, 0.36, 0.62), 0.5, 0, 0.35, 0.80), M("Ch ghost hair", (0.68, 0.92, 1), 0.5, 0, 0.7, 0.84)
MARBLE, MARBLE2 = M("Ch marble", (0.50, 0.46, 0.50), 0.75), M("Ch grey marble", (0.25, 0.22, 0.30), 0.8)
TAR, TAR2 = M("Ch tar", (0.030, 0.018, 0.075), 0.22), M("Ch tar edge", (0.10, 0.045, 0.24), 0.25)
sin, cos, pi = math.sin, math.cos, math.pi


def both(fn):
    fn(1), fn(-1)


# ---------- shared parts ----------
def head(c, skin, eye=INKY, brow=BROWN, size=1.0, wide=1.0, old=False, smile=0.0):
    o = c.bones["head"][0]
    P = lambda x, y, z: o + V((x * size * wide, y * size, z * size))
    c.loft([(P(0, 0.01, -0.12), (0.052 * size, 0, 0), (0, 0.055 * size, 0), "neck"), (P(0, 0, 0.03), (0.055 * size, 0, 0), (0, 0.06 * size, 0), "head")], skin)
    rows = ((-0.025, 0.04, 0.035, -0.075), (0.005, 0.072, 0.075, -0.045), (0.06, 0.107, 0.118, -0.012), (0.12, 0.126, 0.135, 0), (0.185, 0.128, 0.138, 0.002),
            (0.25, 0.126, 0.140, 0.006), (0.315, 0.104, 0.118, 0.01), (0.355, 0.055, 0.065, 0.012))
    c.loft([(P(0, y, z), (a * size * wide, 0, 0), (0, b * size, 0), "head") for z, a, b, y in rows], skin, sides=12, square=0.86)
    for s in (1, -1):
        c.loft([(P(0.052 * s, y, 0.150), (a * size, 0, 0), (0, 0, b * size), "head") for y, a, b in ((-0.115, 0.033, 0.042), (-0.139, 0.030, 0.039), (-0.143, 0.02, 0.028))], WHITE, sides=8, square=0.9)
        c.loft([(P(0.047 * s, y, 0.148), (a * size, 0, 0), (0, 0, b * size), "head") for y, a, b in ((-0.135, 0.016, 0.027), (-0.1475, 0.0155, 0.026))], eye, sides=8, square=0.9)
        c.box(P(0.041 * s, -0.1485, 0.160), V((0.008, 0.004, 0.010)) * size, WHITE, "head")
        c.box(P(0.055 * s, -0.140, 0.212), V((0.070, 0.026, 0.018 if not old else 0.028)) * size, brow, "head", Ry(s * (12 if old else -8 + smile * 4)))
        c.path([P(0.118 * s, 0.01, 0.12), P(0.145 * s, 0.018, 0.145), P(0.150 * s, 0.028, 0.185), P(0.120 * s, 0.022, 0.19)], [0.018 * size, 0.022 * size, 0.018 * size, 0.012 * size], skin, "head", sides=5)
    c.loft([(P(0, y, z), (a * size, 0, 0), (0, b * size, 0), "head") for z, a, b, y in ((0.078, 0.024, 0.018, -0.128), (0.092, 0.022, 0.034, -0.130), (0.165, 0.010, 0.012, -0.133))], skin, sides=6)
    c.path([P(-0.036, -0.119, 0.044 + 0.01 * smile), P(0, -0.128, 0.038), P(0.036, -0.119, 0.044 + 0.01 * smile)], [0.005 * size, 0.007 * size, 0.005 * size], WINE, "head", sides=4)
    return P


def torso(c, mat, w=1.0, d=1.0):
    b = c.bones
    hip, waist, chest, neck = (b[n][0].z for n in ("hips", "spine", "chest", "neck"))
    rows = ((hip - 0.07, 0.115, 0.095, "hips"), (hip + 0.01, 0.165, 0.118, "hips"), (waist, 0.138, 0.100, {"hips": 0.5, "spine": 0.5}), ((waist + chest) / 2, 0.142, 0.106, "spine"),
            (chest, 0.168, 0.120, {"spine": 0.5, "chest": 0.5}), (chest + 0.12, 0.192, 0.128, "chest"), (neck - 0.05, 0.178, 0.105, "chest"), (neck, 0.10, 0.078, "chest"), (neck + 0.03, 0.062, 0.06, "neck"))
    c.loft([((0, 0, z), (x * w, 0, 0), (0, y * d, 0), g) for z, x, y, g in rows], mat, sides=10, square=0.8)


def skirt(c, rows, mat, sides=12, stiff=0.35):
    top, low = rows[0][0], rows[-1][0]

    def w(co):
        t = (top - co.z) / (top - low)
        left = min(1, max(0, 0.5 + co.x / 0.2))
        return {"hips": 1 - t * (1 - stiff) + 0.001, "thigh_l": t * (1 - stiff) * left, "thigh_r": t * (1 - stiff) * (1 - left)}
    c.upright(rows, mat, w, sides=sides, square=0.88)


def staff(c, bone="hand_r", low=1.0, high=0.92):
    o = c.bones[bone][0]
    s = 1 if o.x > 0 else -1
    P = lambda along, up=0, out=0: o + V((0.105 * s + out, -along, -0.036 + up))
    c.path([P(-low), P(-0.3, 0.008), P(0.35, -0.006), P(high - 0.14)], [0.018, 0.021, 0.022, 0.020], HIDE, bone, sides=6)
    for a in (-0.62, 0.28, high - 0.17):
        c.path([P(a - 0.03), P(a + 0.03)], [0.030, 0.030], GOLD, bone, sides=6)
    c.path([P(-0.13), P(0.13)], [0.026, 0.026], HIDE2, bone, sides=6)
    for k in (1, -1):  # two curved horns hold the crystal
        c.path([P(high - 0.15), P(high - 0.05, 0, 0.085 * k), P(high + 0.07, 0, 0.105 * k), P(high + 0.20, 0, 0.055 * k)], [0.024, 0.024, 0.018, 0.004], GOLD, bone, sides=5)
    c.path([P(high - 0.07), P(high + 0.02), P(high + 0.12)], [0.008, 0.055, 0.006], G_MIND, bone, sides=6, flat=True)


def ring_of(n, start=0.0, stop=360.0):
    return [RAD(start + (stop - start) * i / max(1, n - 1)) for i in range(n)]


# ---------- the Climber ----------
def make_climber():
    cape = {"cape1": (V((0, 0.12, 1.42)), V((0, 0.17, 1.17)), "chest"), "cape2": (V((0, 0.17, 1.17)), V((0, 0.20, 0.88)), "cape1")}
    c = Char("climber", human(extra=cape))
    torso(c, SAND)
    P = head(c, SKIN, brow=BROWN, size=1.06, smile=1)
    H = 1.06
    # hair: a cap and thick pointed locks swept to one side
    c.loft([(P(0, y, z), (a * H, 0, 0), (0, b * H, 0), "head") for z, a, b, y in ((0.13, 0.128, 0.09, 0.062), (0.20, 0.140, 0.115, 0.044), (0.27, 0.142, 0.150, 0.012), (0.34, 0.118, 0.130, 0.012), (0.385, 0.055, 0.065, 0.015))], BROWN, sides=10)
    for x, l, k in ((-0.105, 0.10, -0.03), (-0.06, 0.13, -0.045), (-0.01, 0.12, -0.055), (0.045, 0.10, -0.06), (0.09, 0.09, -0.035)):
        c.path([P(x, -0.07, 0.345), P(x + k * 0.6, -0.155, 0.315), P(x + k * 1.5, -0.168, 0.315 - l * 0.75)], [0.045 * H, 0.038 * H, 0.004], BROWN, "head", wide=0.95, sides=5)
    for x, z, dx, dz in ((-0.10, 0.31, -0.10, -0.02), (0.10, 0.31, 0.10, 0.0), (0.0, 0.37, 0.05, 0.09), (-0.06, 0.36, -0.07, 0.07), (0.07, 0.355, 0.10, 0.05), (-0.11, 0.20, -0.06, -0.09), (0.11, 0.20, 0.06, -0.09), (-0.05, 0.15, -0.03, -0.09), (0.05, 0.15, 0.03, -0.09), (0, 0.24, 0.0, -0.02)):
        c.path([P(x * 0.8, 0.05, z), P(x + dx * 0.55, 0.12, z + dz * 0.4), P(x + dx, 0.17, z + dz)], [0.058 * H, 0.042 * H, 0.004], BROWN, "head", sides=5)
    # tunic, belt and trousers
    skirt(c, [(1.05, 0.146, 0.110), (0.97, 0.182, 0.142), (0.88, 0.206, 0.172), (0.78, 0.222, 0.196), (0.745, 0.226, 0.201)], SAND, stiff=0.08)
    c.upright([(1.005, 0.163, 0.126), (1.02, 0.170, 0.132), (1.07, 0.160, 0.124), (1.08, 0.150, 0.115)], HIDE2, {"hips": 0.6, "spine": 0.4}, sides=10)
    c.box((0, -0.132, 1.043), (0.075, 0.03, 0.062), GOLD, {"hips": 0.6, "spine": 0.4})
    c.box((0.165, -0.03, 0.965), (0.075, 0.12, 0.13), HIDE, "hips", Ry(-8))
    c.box((0.172, -0.03, 1.02), (0.085, 0.13, 0.04), HIDE2, "hips", Ry(-8))
    c.path([(0.15, -0.09, 1.02), (0.06, -0.142, 1.20), (-0.08, -0.137, 1.37), (-0.15, -0.05, 1.47), (-0.12, 0.09, 1.42), (0.08, 0.142, 1.16), (0.17, 0.05, 1.02)], [0.015] * 7, HIDE2,
           [{"hips": 0.5, "spine": 0.5}, "spine", "chest", "chest", "chest", "spine", "hips"], wide=1.5, sides=4)

    def limb(s):
        t = "l" if s > 0 else "r"
        c.leg(s, [(0.0, 0.088, 0.095), (0.3, 0.084, 0.092), (0.75, 0.066, 0.072), (1.0, 0.062, 0.068, -0.006), (1.25, 0.060, 0.070, 0.006), (1.5, 0.058, 0.066, 0.008)], NAVY)
        c.leg(s, [(1.27, 0.079, 0.085, 0.004), (1.36, 0.083, 0.090, 0.006), (1.42, 0.068, 0.076, 0.006), (1.7, 0.062, 0.070, 0.006), (1.95, 0.052, 0.060, 0.004), (2.05, 0.050, 0.058)], HIDE)
        c.leg(s, [(1.58, 0.069, 0.077, 0.006), (1.65, 0.069, 0.077, 0.006)], GOLD)
        c.boot(s, HIDE, HIDE2)
        c.arm(s, [(-0.12, 0.075, 0.075), (0.05, 0.085, 0.085), (0.4, 0.068, 0.068), (0.85, 0.060, 0.058), (1.0, 0.057, 0.055), (1.25, 0.058, 0.056)], SAND)
        c.arm(s, [(1.12, 0.069, 0.067), (1.20, 0.073, 0.071), (1.32, 0.060, 0.058), (1.75, 0.048, 0.046), (1.98, 0.050, 0.046)], HIDE)
        c.arm(s, [(1.55, 0.060, 0.058), (1.64, 0.060, 0.058)], GOLD)
        c.hand(s, HIDE2, 1.18, grip=s < 0)
        c.box(c.bones["hand_" + t][0] + V((0.062 * s, 0, 0.038)), (0.045, 0.045, 0.014), G_MIND if s > 0 else GOLD, "hand_" + t, Rz(45))
    both(limb)
    # hood lying on the shoulders, scarf and cape
    c.upright([(1.375, 0.225, 0.165, 0.01), (1.43, 0.215, 0.158, 0.012), (1.50, 0.150, 0.125, 0.014), (1.535, 0.110, 0.108, 0.012)], TEAL, "chest", sides=12)
    c.path([(-0.12, 0.05, 1.505), (-0.09, 0.135, 1.525), (0, 0.175, 1.53), (0.09, 0.135, 1.525), (0.12, 0.05, 1.505)], [0.035, 0.058, 0.07, 0.058, 0.035], TEAL, "chest", sides=7)
    c.path([(0, 0.17, 1.50), (0, 0.235, 1.42), (0, 0.225, 1.29)], [0.07, 0.05, 0.006], TEAL, "chest", wide=1.4, sides=6)
    c.box((0, -0.162, 1.445), (0.055, 0.028, 0.055), GOLD, "chest", Ry(45))
    c.loft([((0, y, z), (x, 0, 0), (0, d, 0), w) for z, y, x, d, w in (
        (1.44, 0.115, 0.165, 0.022, "chest"), (1.30, 0.158, 0.205, 0.017, {"chest": 0.35, "cape1": 0.65}), (1.17, 0.176, 0.225, 0.014, {"cape1": 0.55, "cape2": 0.45}),
        (1.02, 0.190, 0.240, 0.012, "cape2"), (0.86, 0.205, 0.255, 0.010, "cape2"))], TEAL, sides=10, square=0.7)
    c.loft([((0, y, z), (x, 0, 0), (0, 0.017, 0), "cape2") for z, y, x in ((0.905, 0.201, 0.254), (0.855, 0.206, 0.260))], GOLD, sides=10, square=0.7)
    staff(c)
    c.build(S, OUTLINE)

    # Staff arm: elbow bent so the staff stands upright beside the climber.
    hold = {"armR": (12, 18, 78, 0), "handR": (0, 0, 0)}
    ready = dict(hold, armL=(6, 14, 28, 0), at=(0, 0, -0.025), legL=(0.05, 0, 0, 0.035), legR=(-0.07, 0, 0, 0.035), hips=(0, 0, -8), chest=(3, 0, 6), cape=(2, 3))

    def idle(p):
        a = sin(math.tau * p)
        return dict(ready, at=(0.006 * a, 0, -0.028 - 0.008 * cos(math.tau * p * 2)), chest=(3 + 1.6 * a, 0, 6), head=(-2 - a, 1.5 * a, 4 * sin(math.tau * p + 1)),
                    armL=(6 + 2 * a, 14 + a, 28, 0), armR=(12 + 1.5 * a, 18, 78, 0), cape=(2 + 2 * a, 3 + 3 * sin(math.tau * p - 1)))

    def foot(p, stride, lift, kick):
        """One foot through one cycle: on the ground sliding back, then swinging forward."""
        p %= 1
        f = stride * cos(math.tau * p)
        swing = max(0, -sin(math.tau * p))
        early = swing * max(0, -cos(math.tau * p))  # heel comes up just after leaving the ground
        return f, lift * swing + kick * early * 2, 62 * early * 2 * (kick * 4) - 18 * max(0, cos(math.tau * p)) * (1 if p > 0.8 or p < 0.08 else 0), 0

    def walk(p):
        a = cos(math.tau * p)
        return dict(at=(0.012 * sin(math.tau * p), 0, -0.035 + 0.022 * cos(math.tau * 2 * p + 2.2)), hips=(2, 2 * sin(math.tau * p), 7 * a), spine=(3, 0, -4 * a), chest=(3, 0, -8 * a), head=(-4, 0, 5 * a),
                    legL=foot(p, 0.27, 0.07, 0.07), legR=foot(p + 0.5, 0.27, 0.07, 0.07), armL=(-26 * a + 4, 13, 26 - 12 * a, 0), armR=(12 + 10 * a, 18, 76, 0),
                    cape=(9 + 3 * cos(math.tau * 2 * p), 8 + 5 * cos(math.tau * 2 * p - 1)))

    def run(p):
        a = cos(math.tau * p)
        return dict(at=(0, 0.02, -0.05 + 0.055 * cos(math.tau * 2 * p + 2.7)), hips=(10, 3 * sin(math.tau * p), 14 * a), spine=(8, 0, -8 * a), chest=(7, 0, -16 * a), head=(-20, 0, 10 * a),
                    legL=foot(p, 0.44, 0.16, 0.24), legR=foot(p + 0.5, 0.44, 0.16, 0.24), armL=(-58 * a + 4, 16, 92, 0), armR=(6 + 34 * a, 24, 84, 0), handR=(0, 0, 14),
                    cape=(36 + 7 * cos(math.tau * 2 * p), 20 + 12 * cos(math.tau * 2 * p - 1.2)))

    def sneak(moving):
        def make(p):
            a = cos(math.tau * p) if moving else 0.25 * sin(math.tau * p)
            return dict(at=(0, -0.05, -0.30 + 0.008 * sin(math.tau * p)), hips=(18, 0, 6 * a), spine=(16, 0, -4 * a), chest=(10, 0, -4 * a), head=(-34, 0, 0),
                        legL=foot(p, 0.22, 0.07, 0.05) if moving else (0.16, 0, 0, 0.05), legR=foot(p + 0.5, 0.22, 0.07, 0.05) if moving else (-0.18, 0.02, 25, 0.05),
                        armL=(26 - 10 * a, 24, 58, 0), armR=(26 + 6 * a, 28, 66, 0), cape=(12, 8 + 2 * a))
        return make
    c.animate("idle", (72, idle))
    c.animate("walk", (24, walk))
    c.animate("run", (18, run))

    def jog(p):  # the everyday pace: a lighter run
        a = cos(math.tau * p)
        return dict(at=(0, 0, -0.045 + 0.036 * cos(math.tau * 2 * p + 2.7)), hips=(5, 2 * sin(math.tau * p), 10 * a), spine=(4, 0, -6 * a), chest=(4, 0, -11 * a), head=(-11, 0, 7 * a),
                    legL=foot(p, 0.36, 0.11, 0.15), legR=foot(p + 0.5, 0.36, 0.11, 0.15), armL=(-40 * a + 4, 14, 66, 0), armR=(12 + 18 * a, 20, 80, 0), handR=(0, 0, 6),
                    cape=(22 + 5 * cos(math.tau * 2 * p), 14 + 9 * cos(math.tau * 2 * p - 1.2)))
    c.animate("jog", (20, jog))

    def backward(stride, lift, lean):  # feet run the cycle in reverse, weight stays over the toes, eyes glance back
        def make(p):
            a = cos(math.tau * p)
            return dict(at=(0.01 * sin(math.tau * p), -0.02, -0.06 + 0.024 * cos(math.tau * 2 * p + 2.2)), hips=(-lean, 2 * sin(math.tau * p), 7 * a), spine=(3, 0, -4 * a), chest=(5, 0, -8 * a - 6), head=(-3, 0, -16),
                        legL=foot(-p, stride, lift, 0.03), legR=foot(0.5 - p, stride, lift, 0.03), armL=(16 - 16 * a, 32, 52, 0), armR=(18 + 8 * a, 24, 76, 0), cape=(1 + 3 * a, -4 + 4 * sin(math.tau * 2 * p)))
        return make
    c.animate("backwalk", (24, backward(0.21, 0.07, 2)))
    c.animate("back", (18, backward(0.30, 0.12, 5)))

    def strafe(s):  # s: 1 to the left, -1 to the right; one foot passes in front of the other
        def make(p):
            a = cos(math.tau * p)

            def side(q, front):
                x = 0.24 * cos(math.tau * q)
                return front, 0.12 * max(0, -sin(math.tau * q)), 16 * max(0, -sin(math.tau * q)), x * s
            left, right = side(p, 0.07), side(p + 0.5, -0.07)
            return dict(at=(0, 0, -0.07 + 0.03 * cos(math.tau * 2 * p + 2.4)), hips=(4, 5 * s, 24 * s + 5 * a), spine=(3, 0, -10 * s), chest=(4, -2 * s, -13 * s - 4 * a), head=(-6, 0, -2 * s),
                        legL=left, legR=(right[0], right[1], right[2], -right[3]), armL=(14 + 14 * a, 30, 56, 0), armR=(16 - 8 * a, 24, 76, 0), cape=((8, -14 * s, 0), (8 + 4 * a, -12 * s, 0)))
        return make
    c.animate("strafe_l", (18, strafe(1)))
    c.animate("strafe_r", (18, strafe(-1)))
    c.animate("crouch", (60, sneak(False)))
    c.animate("sneak", (26, sneak(True)))
    crouch = dict(ready, at=(0, 0, -0.24), hips=(16, 0, 0), spine=(10, 0, 0), chest=(6, 0, 0), head=(-20, 0, 0), legL=(0.03, 0, 0, 0.03), legR=(-0.05, 0, 0, 0.03), armL=(-50, 24, 30, 0), armR=(-14, 26, 70, 0), cape=(10, 14))
    leap = dict(at=(0, 0, 0.06), hips=(4, 0, -6), chest=(-6, 0, 8), head=(-8, 0, 0), legL=(0.22, 0.42, 20, 0.02), legR=(-0.20, 0.10, 48, 0.02), armL=(120, 34, 40, 0), armR=(52, 36, 70, 0), cape=(-6, -16))
    drop = dict(at=(0, 0, 0.02), hips=(6, 0, 0), chest=(4, 0, 0), head=(2, 0, 0), legL=(0.12, 0.20, 14, 0.06), legR=(-0.12, 0.12, 30, 0.06), armL=(28, 78, 34, 0), armR=(18, 66, 58, 0), cape=(48, 38))
    c.animate("jump", [(0, crouch), (4, leap), (13, dict(leap, armL=(96, 46, 40, 0), legR=(-0.14, 0.16, 40, 0.03)))])
    c.animate("fall", (16, lambda p: dict(drop, armL=(28 + 9 * sin(math.tau * p), 78 + 8 * cos(math.tau * p), 34, 0), cape=(48 + 6 * sin(math.tau * p), 38 + 12 * cos(math.tau * p)))))
    c.animate("land", [(0, drop), (3, dict(crouch, armL=(14, 40, 40, 0))), (9, ready)])
    tuck = lambda turn, up: dict(at=(0, 0, up), hips=(turn, 0, 0), spine=(38, 0, 0), chest=(26, 0, 0), head=(28, 0, 0), armL=(66, 18, 105, 0), armR=(56, 26, 95, 0), cape=(14, 20))

    def roll(turn, up):
        pose = tuck(turn, up)  # feet follow the body instead of staying on the floor
        d = Rx(turn) @ V((0, -0.16, -0.36))
        pose["legL"] = (-d.y, d.z + 0.82 + up, turn, 0)
        pose["legR"] = (-d.y - 0.03, d.z + 0.82 + up, turn, 0)
        return pose
    c.animate("dodge", [(0, crouch), (2, roll(70, -0.36)), (5, roll(170, -0.50)), (8, roll(270, -0.46)), (11, dict(roll(350, -0.32), legL=(0.1, 0, 0, 0), legR=(-0.1, 0.03, 20, 0))), (15, dict(ready, hips=(360, 0, -8)))])
    stance = dict(legL=(0.20, 0, 0, 0.05), legR=(-0.24, 0, 8, 0.06), at=(0, 0.02, -0.10))
    c.animate("swing1", [(0, dict(ready, **hold)), (3, dict(stance, spine=(2, 0, -22), chest=(0, 0, -34), head=(0, 0, 40), armR=(38, 96, 52, 40), handR=(0, 0, -20), armL=(40, 30, 50, 0), cape=(4, 6))),
                         (6, dict(stance, spine=(10, 0, 18), chest=(10, 0, 34), head=(-10, 0, -36), armR=(88, 26, 10, 60), handR=(0, 0, 50), armL=(-24, 40, 50, 0), cape=(16, 22))),
                         (9, dict(stance, spine=(12, 0, 26), chest=(12, 0, 46), head=(-12, 0, -46), armR=(84, -18, 26, 70), handR=(0, 0, 60), armL=(-34, 40, 60, 0), cape=(12, 14))), (15, ready)])
    c.animate("swing2", [(0, dict(stance, spine=(12, 0, 26), chest=(12, 0, 46), head=(-12, 0, -46), armR=(84, -18, 40, 70), handR=(0, 0, 50), armL=(-30, 40, 60, 0))),
                         (3, dict(stance, spine=(8, 0, 30), chest=(8, 0, 52), head=(-10, 0, -50), armR=(80, -28, 62, 70), handR=(0, 0, 40), armL=(-30, 44, 60, 0))),
                         (6, dict(stance, spine=(8, 0, -14), chest=(8, 0, -26), head=(-8, 0, 28), armR=(82, 44, 8, 60), handR=(0, 0, 60), armL=(36, 34, 60, 0), cape=(16, -10))),
                         (9, dict(stance, spine=(6, 0, -24), chest=(6, 0, -42), head=(-6, 0, 44), armR=(60, 92, 16, 50), handR=(0, 0, 50), armL=(40, 34, 60, 0), cape=(12, 4))), (15, ready)])
    c.animate("swing3", [(0, dict(ready, **hold)), (4, dict(stance, at=(0, -0.04, 0.0), spine=(-14, 0, -6), chest=(-16, 0, -10), head=(16, 0, 8), armR=(176, 14, 54, 0), handR=(0, 0, 0), armL=(150, 20, 50, 0), cape=(-8, -10))),
                         (7, dict(stance, at=(0, 0.12, -0.24), legL=(0.34, 0, 0, 0.05), spine=(26, 0, 4), chest=(26, 0, 6), head=(-34, 0, 0), armR=(74, 10, 14, 0), handR=(0, 0, 66), armL=(60, 14, 40, 0), cape=(46, 40))),
                         (11, dict(stance, at=(0, 0.12, -0.26), legL=(0.34, 0, 0, 0.05), spine=(26, 0, 4), chest=(28, 0, 6), head=(-34, 0, 0), armR=(66, 10, 16, 0), handR=(0, 0, 66), armL=(50, 16, 40, 0), cape=(16, 10))), (18, ready)])
    guard = dict(stance, at=(0, -0.02, -0.12), spine=(8, 0, -8), chest=(6, 0, -10), head=(-10, 0, 16), armR=(82, 10, 74, 62), handR=(0, 0, 0), armL=(92, 26, 58, -10), handL=(0, -50, 0), cape=(6, 8))
    c.animate("ward", (30, lambda p: dict(guard, at=(0, -0.02, -0.12 + 0.006 * sin(math.tau * p)))))
    c.animate("hurt", [(0, ready), (3, dict(ready, at=(0, -0.10, -0.08), hips=(-8, 0, 0), spine=(-14, 0, 10), chest=(-14, 0, 12), head=(16, 0, -10), armL=(34, 58, 50, 0), armR=(10, 50, 60, 0), legR=(-0.24, 0, 0, 0.04))), (10, ready)])
    c.animate("use", [(0, ready), (4, dict(ready, spine=(8, 0, -10), chest=(8, 0, -12), head=(-6, 0, 14), armL=(82, 6, 14, 0))), (8, dict(ready, spine=(9, 0, -10), chest=(8, 0, -14), head=(-6, 0, 14), armL=(76, 0, 24, 0))), (14, ready)])
    c.animate("drink", [(0, ready), (6, dict(ready, chest=(-8, 0, 0), head=(-20, 0, 0), armL=(74, 10, 118, 0))), (18, dict(ready, chest=(-10, 0, 0), head=(-26, 0, 0), armL=(80, 12, 122, 0))), (24, ready)])
    c.animate("cast", [(0, ready), (5, dict(ready, at=(0, 0, -0.10), chest=(14, 0, 0), armL=(30, 20, 100, 0), armR=(30, 24, 96, 0))), (9, dict(ready, at=(0, 0, 0.0), spine=(-6, 0, 0), chest=(-12, 0, 0), head=(-10, 0, 0), armL=(120, 60, 8, 0), armR=(150, 28, 24, 0), cape=(30, 26))), (17, dict(ready, chest=(-8, 0, 0), armL=(110, 58, 10, 0), armR=(146, 28, 26, 0), cape=(12, 14))), (24, ready)])
    down = dict(at=(0, -0.10, -0.74), hips=(-82, 0, 12), spine=(-4, 0, 0), chest=(4, 0, 0), head=(-12, 0, 30), legL=(0.52, 0.06, -60, 0.10), legR=(0.42, 0.10, -60, 0.08), armL=(20, 70, 20, 0), armR=(10, 62, 20, 0), handR=(90, 0, 0), cape=(-4, 0))
    c.animate("die", [(0, ready), (6, dict(ready, at=(0, -0.05, -0.40), hips=(8, 0, 0), chest=(20, 0, 0), head=(24, 0, 0), legR=(-0.22, 0.02, 40, 0.04), armL=(10, 20, 20, 0))), (16, down), (18, dict(down, at=(0, -0.10, -0.72))), (20, down)])
    c.portrait = dict(ready, armL=(24, 30, 96, 0), head=(-2, 3, 10), chest=(2, 0, 4))
    return c


def talkers(c, base, sway=1.0, hand="armL", talk=((62, 26, 74, 0), (40, 34, 58, 0))):
    """Idle and talking loops for people who stand still."""
    def idle(p):
        a = sin(math.tau * p)
        out = dict(base)
        x, f, u = base.get("at", (0, 0, 0))
        q = base.get("chest", (0, 0, 0))
        h = base.get("head", (0, 0, 0))
        out.update(at=(x + 0.008 * a * sway, f, u - 0.005 * cos(math.tau * 2 * p)), chest=(q[0] + 1.8 * a, q[1], q[2]), head=(h[0] - 1.5 * a, h[1] + 2 * a, h[2] + 7 * sin(math.tau * p + 0.8)))
        for k in ("armL", "armR"):
            v = base[k]
            out[k] = (v[0] + 2 * a, v[1] + 1.5 * a, v[2], v[3])
        out["cape"] = (3 * a, 5 * sin(math.tau * p - 1), 7 * sin(math.tau * p - 2))
        return out

    def talking(p):
        out = idle(p)
        k = 0.5 + 0.5 * sin(math.tau * p * 2)
        out[hand] = tuple(a + (b - a) * k for a, b in zip(*talk))
        h = out["head"]
        out["head"] = (h[0] + 5 * sin(math.tau * p * 4), h[1] + 4 * sin(math.tau * p * 2), h[2])
        return out
    c.animate("idle", (90, idle))
    c.animate("talk", (60, talking))


# ---------- Odran, the Keeper ----------
def make_odran():
    c = Char("odran", human(shx=0.19), 1.14)
    torso(c, CRIMSON, 1.12, 1.12)
    P = head(c, SKIN, brow=SNOW, size=1.02, old=True)
    # coat open at the front over darker robes
    skirt(c, [(1.06, 0.152, 0.120), (0.95, 0.180, 0.140), (0.55, 0.215, 0.175), (0.10, 0.250, 0.215)], WINE, stiff=0.6)
    for s in (1, -1):
        c.loft([((x * s, y, z), (a, 0, 0), (0, b, 0), {"hips": 1 - t, ("thigh_l" if s > 0 else "thigh_r"): t}) for z, x, y, a, b, t in (
            (1.06, 0.095, 0.0, 0.085, 0.140, 0), (0.85, 0.125, 0.012, 0.105, 0.175, 0.2), (0.45, 0.155, 0.025, 0.125, 0.225, 0.35), (0.06, 0.180, 0.035, 0.145, 0.270, 0.4))], CRIMSON, sides=10)
        c.loft([((x * s, y, z), (a, 0, 0), (0, b, 0), {"hips": 0.6, ("thigh_l" if s > 0 else "thigh_r"): 0.4}) for z, x, y, a, b in ((0.13, 0.180, 0.033, 0.147, 0.271), (0.05, 0.184, 0.035, 0.151, 0.277))], GOLD, sides=10)
        c.boot(s, HIDE2, INKY, 1.05)
        c.arm(s, [(-0.12, 0.085, 0.085), (0.05, 0.108, 0.105), (0.45, 0.082, 0.080), (1.0, 0.075, 0.072), (1.4, 0.090, 0.095), (1.82, 0.115, 0.130)], CRIMSON)
        c.arm(s, [(1.76, 0.119, 0.134), (1.86, 0.121, 0.137)], GOLD)
        c.arm(s, [(1.80, 0.105, 0.121), (1.864, 0.105, 0.121)], INKY)
        c.arm(s, [(1.5, 0.044, 0.044), (1.98, 0.040, 0.038)], WINE)
        c.hand(s, SKIN, 1.08, grip=s < 0)
        c.loft([((0.165 * s, 0, z), (a, 0, 0), (0, b, 0), "chest") for z, a, b in ((1.385, 0.125, 0.150), (1.44, 0.118, 0.140), (1.49, 0.075, 0.100))], WINE, sides=8)
    c.upright([(1.0, 0.180, 0.142), (1.075, 0.166, 0.132)], GOLD, {"hips": 0.6, "spine": 0.4}, sides=10)
    c.box((0, -0.16, 0.80), (0.13, 0.022, 0.46), GOLD, {"hips": 0.8, "thigh_l": 0.1, "thigh_r": 0.1}, Rx(-6))
    # hood, beard and the ring of keys
    h = 1.02
    c.loft([(P(0, y, z), (a * h, 0, 0), (0, b * h, 0), "head") for z, a, b, y in ((-0.05, 0.150, 0.118, 0.062), (0.08, 0.158, 0.118, 0.066), (0.20, 0.156, 0.120, 0.060), (0.30, 0.142, 0.135, 0.030), (0.375, 0.100, 0.120, 0.030), (0.42, 0.045, 0.07, 0.075), (0.43, 0.01, 0.02, 0.14))], CRIMSON, sides=10)
    c.path([P(0.146 * cos(a), -0.055 - 0.035 * sin(a), 0.14 + 0.225 * sin(a)) for a in ring_of(9, -40, 220)], [0.026] * 9, WINE, "head", sides=5)
    for x, l, r in ((-0.085, 0.16, 0.040), (-0.045, 0.27, 0.050), (0.0, 0.34, 0.056), (0.045, 0.27, 0.050), (0.085, 0.16, 0.040)):
        c.path([P(x, -0.085, 0.055), P(x * 1.05, -0.135, -l * 0.35), P(x * 0.7, -0.128, -l * 0.75), P(x * 0.3, -0.115, -l)], [r * 0.8, r, r * 0.7, 0.004], SNOW, {"head": 0.8, "chest": 0.2}, sides=6)
    for s in (1, -1):
        c.path([P(0.006 * s, -0.142, 0.068), P(0.050 * s, -0.146, 0.052), P(0.098 * s, -0.128, 0.012)], [0.020, 0.022, 0.004], SNOW, "head", sides=5)
    c.hoop(P(0, 0.175, 0.22), 0.27, 0.012, GOLD, "head", Rx(90), 28)
    for a in ring_of(7, 0, 180):
        c.box(P(0.315 * cos(a), 0.175, 0.22 + 0.315 * sin(a)), (0.022, 0.014, 0.09), GOLD, "head", Ry(90 - math.degrees(a)))
        c.box(P(0.355 * cos(a), 0.175, 0.22 + 0.355 * sin(a)), (0.045, 0.014, 0.018), GOLD, "head", Ry(90 - math.degrees(a)))
    # lantern staff
    o = c.bones["hand_r"][0]
    Q = lambda along, up=0, out=0: o + V((-0.105 + out, -along, -0.036 + up))
    c.path([Q(-0.96), Q(-0.3), Q(0.4), Q(0.86)], [0.020, 0.022, 0.024, 0.022], HIDE, "hand_r", sides=6)
    c.path([Q(0.84), Q(1.0, 0.0), Q(1.08, 0.08), Q(1.04, 0.19), Q(0.94, 0.22)], [0.024, 0.022, 0.020, 0.017, 0.010], HIDE, "hand_r", sides=6)
    c.path([Q(0.92, 0.21), Q(0.87, 0.21), Q(0.84, 0.21)], [0.006, 0.05, 0.085], GOLD, "hand_r", sides=6)
    c.path([Q(0.83, 0.21), Q(0.74, 0.21), Q(0.65, 0.21)], [0.045, 0.062, 0.040], G_WARM, "hand_r", sides=6)
    c.path([Q(0.64, 0.21), Q(0.61, 0.21)], [0.080, 0.070], GOLD, "hand_r", sides=6)
    for a in ring_of(5, 0, 288):
        c.path([Q(0.84, 0.21 + 0.072 * sin(a), 0.072 * cos(a)), Q(0.64, 0.21 + 0.068 * sin(a), 0.068 * cos(a))], [0.007, 0.007], GOLD, "hand_r", sides=4)
    c.build(S, OUTLINE)
    base = dict(at=(0, 0, -0.02), spine=(6, 0, 0), chest=(9, 0, 0), head=(-10, 0, 0), armL=(18, 16, 62, 0), armR=(18, 26, 74, 0), legL=(0.03, 0, 0, 0.02), legR=(-0.02, 0, 0, 0.02))
    talkers(c, base)
    c.portrait = dict(base, armL=(40, 24, 88, 0), head=(-8, 0, 8))
    return c


# ---------- Wren, the caretaker ----------
def make_wren():
    c = Char("wren", human(), 0.92)
    torso(c, CREAM, 1.0, 1.02)
    P = head(c, SKIN2, brow=GINGER, size=1.22, smile=1.6)
    h = 1.22
    o = c.bones["head"][0]
    c.loft([(P(0, y, z), (a * h, 0, 0), (0, b * h, 0), "head") for z, a, b, y in ((0.10, 0.125, 0.09, 0.062), (0.18, 0.140, 0.115, 0.046), (0.26, 0.142, 0.146, 0.014), (0.33, 0.120, 0.130, 0.012), (0.38, 0.06, 0.07, 0.015))], GINGER, sides=10)
    c.blob(P(0.02, 0.07, 0.44), 0.085 * h, GINGER, "head", (1.1, 1, 0.95))
    for dx, dy, dz in ((0.09, 0.02, 0.05), (-0.08, 0.03, 0.06), (0.03, 0.06, 0.09), (0.0, -0.05, 0.08), (0.07, 0.07, -0.03), (-0.07, 0.07, -0.02)):
        c.path([P(0.02 + dx * 0.4, 0.07 + dy * 0.4, 0.44 + dz * 0.4), P(0.02 + dx * 1.7, 0.07 + dy * 1.7, 0.44 + dz * 1.6)], [0.045 * h, 0.004], GINGER, "head", sides=5)
    for x, k in ((-0.08, -0.05), (-0.03, -0.03), (0.04, 0.04), (0.09, 0.05)):
        c.path([P(x, -0.10, 0.315), P(x + k * 0.6, -0.155, 0.29), P(x + k * 1.3, -0.158, 0.225)], [0.036 * h, 0.030 * h, 0.004], GINGER, "head", sides=5)
    both(lambda s: c.path([P(0.115 * s, -0.045, 0.24), P(0.142 * s, -0.055, 0.12), P(0.128 * s, -0.06, 0.02)], [0.030 * h, 0.024 * h, 0.004], GINGER, "head", sides=5))
    # goggles pushed up on the forehead
    c.hoop(P(0, 0.008, 0.285), 0.150 * h, 0.013, HIDE2, "head", Rx(6), 22)
    for s in (1, -1):
        c.path([P(0.055 * s, -0.125, 0.285), P(0.055 * s, -0.178, 0.30)], [0.052 * h, 0.050 * h], GOLD, "head", sides=10, square=1)
        c.path([P(0.055 * s, -0.172, 0.298), P(0.055 * s, -0.184, 0.302)], [0.040 * h, 0.036 * h], G_MIND, "head", sides=10, square=1)
    # overalls
    c.upright([(0.835, 0.135, 0.115), (0.94, 0.178, 0.132), (1.05, 0.152, 0.114), (1.10, 0.150, 0.114)], OLIVE, {"hips": 0.75, "spine": 0.25}, sides=10)
    c.loft([((0, -0.112 - 0.012 * k, z), (x, 0, 0), (0, 0.020, 0), w) for k, z, x, w in ((0, 1.08, 0.118, "spine"), (1, 1.20, 0.108, "spine"), (1.4, 1.34, 0.090, "chest"))], OLIVE, sides=6, square=0.6)
    c.box((0, -0.150, 1.245), (0.095, 0.022, 0.075), HIDE, {"spine": 0.5, "chest": 0.5})
    c.path([(0.025, -0.165, 1.24), (0.030, -0.168, 1.33)], [0.009, 0.007], G_WARM, "chest", sides=5)
    for s in (1, -1):
        c.path([(0.075 * s, -0.135, 1.33), (0.095 * s, -0.10, 1.45), (0.095 * s, 0.02, 1.49), (0.07 * s, 0.125, 1.36), (0.05 * s, 0.125, 1.12)], [0.013] * 5, HIDE2, ["chest", "chest", "chest", "chest", "spine"], wide=1.7, sides=4)
        c.box((0.076 * s, -0.150, 1.335), (0.034, 0.016, 0.034), GOLD, "chest")
        c.leg(s, [(0.0, 0.094, 0.100), (0.3, 0.092, 0.098), (0.8, 0.080, 0.086), (1.0, 0.077, 0.083), (1.4, 0.080, 0.088), (1.62, 0.084, 0.092)], OLIVE)
        c.leg(s, [(0.80, 0.082, 0.040, -0.052), (1.14, 0.080, 0.040, -0.052)], HIDE)
        c.leg(s, [(1.55, 0.074, 0.082), (1.72, 0.078, 0.086), (1.95, 0.064, 0.070)], HIDE2)
        c.boot(s, HIDE2, INKY, 1.18)
        c.arm(s, [(-0.12, 0.072, 0.072), (0.05, 0.082, 0.082), (0.5, 0.072, 0.072), (0.85, 0.076, 0.076)], CREAM)
        c.arm(s, [(0.78, 0.082, 0.082), (0.90, 0.084, 0.084)], CREAM)
        c.arm(s, [(0.7, 0.044, 0.044), (1.0, 0.042, 0.042), (1.4, 0.045, 0.043), (1.9, 0.034, 0.032)], SKIN2)
        c.arm(s, [(1.60, 0.062, 0.062), (1.72, 0.066, 0.064), (1.96, 0.050, 0.046)], HIDE)
        c.hand(s, HIDE, 1.34, grip=s < 0)
    c.upright([(0.985, 0.190, 0.142), (1.035, 0.180, 0.134)], HIDE2, "hips", sides=10)
    c.box((-0.175, -0.05, 0.93), (0.07, 0.11, 0.12), HIDE, "hips")
    c.path([(-0.185, -0.07, 0.96), (-0.19, -0.075, 1.07)], [0.014, 0.012], CRIMSON, "hips", sides=5)
    c.path([(0.17, -0.06, 0.94), (0.185, -0.065, 0.76)], [0.012, 0.020], IRON, "hips", sides=5)
    # wrench
    o = c.bones["hand_r"][0]
    Q = lambda along, out=0: o + V((-0.125 + out, -along, -0.045))
    c.path([Q(-0.13), Q(0.30)], [0.020, 0.018], IRON, "hand_r", wide=1.3, sides=6)
    for k in (1, -1):
        c.path([Q(0.28), Q(0.35, 0.05 * k), Q(0.42, 0.036 * k)], [0.028, 0.026, 0.014], IRON, "hand_r", sides=5)
    c.build(S, OUTLINE)
    base = dict(at=(0.012, 0, -0.03), hips=(0, 3, 6), spine=(2, -3, 0), chest=(2, -3, -4), head=(-4, 5, 0), armL=(-14, 44, 84, 30), handL=(0, 0, 40), armR=(20, 18, 70, 0), legL=(0.05, 0, 0, 0.05), legR=(-0.04, 0, 0, 0.05))
    talkers(c, base, 1.6)
    c.portrait = dict(base, armR=(44, 24, 100, 0), head=(-4, 6, 8))
    return c


# ---------- Isaura, the librarian ----------
def make_isaura():
    cape = {"cape1": (V((0, 0.08, 1.72)), V((0, 0.20, 1.42)), "head"), "cape2": (V((0, 0.20, 1.42)), V((0, 0.28, 1.12)), "cape1"), "cape3": (V((0, 0.28, 1.12)), V((0, 0.36, 0.86)), "cape2")}
    c = Char("isaura", human(extra=cape, shx=0.16), 1.08)
    torso(c, GHOST2, 0.90, 0.92)
    P = head(c, GHOST, brow=GHOST3, size=1.04, wide=0.95)
    h = 1.04
    c.loft([(P(0, y, z), (a * h, 0, 0), (0, b * h, 0), "head") for z, a, b, y in ((0.10, 0.128, 0.09, 0.066), (0.20, 0.140, 0.116, 0.046), (0.28, 0.140, 0.148, 0.012), (0.34, 0.114, 0.128, 0.012), (0.385, 0.05, 0.06, 0.015))], GHOST3, sides=10)
    for s in (1, -1):
        c.path([P(0.02 * s, -0.10, 0.355), P(0.085 * s, -0.140, 0.30), P(0.132 * s, -0.115, 0.17), P(0.140 * s, -0.08, 0.0), P(0.115 * s, -0.09, -0.16)], [0.030, 0.040, 0.036, 0.028, 0.004], GHOST3, "head", sides=6)
        c.hoop(P(0.054 * s, -0.152, 0.148), 0.046, 0.005, GOLD, "head", Rx(90), 14, 4)
    c.path([P(-0.012, -0.155, 0.152), P(0.012, -0.155, 0.152)], [0.005, 0.005], GOLD, "head", sides=4)
    for i, x in enumerate((-0.115, -0.07, -0.025, 0.025, 0.07, 0.115)):  # long hair adrift, as if under water
        k = 0.07 * sin(i * 2.1)
        c.path([P(x * 0.8, 0.08, 0.24), (x * 1.1, 0.17, 1.52), (x * 1.5 + k, 0.24, 1.26), (x * 1.9 - k, 0.31, 1.03), (x * 1.6 + k, 0.38, 0.80)], [0.055, 0.052, 0.045, 0.032, 0.004], GHOST3,
               ["head", {"head": 0.4, "cape1": 0.6}, {"cape1": 0.4, "cape2": 0.6}, {"cape2": 0.4, "cape3": 0.6}, "cape3"], sides=6)
    # dress that thins into trailing water
    skirt(c, [(1.06, 0.128, 0.098), (0.94, 0.170, 0.135), (0.72, 0.215, 0.180), (0.50, 0.225, 0.195), (0.36, 0.190, 0.170)], GHOST2, stiff=0.8)
    for i, a in enumerate(ring_of(9, 0, 320)):
        l = 0.26 + 0.12 * (i % 3)
        c.path([(0.155 * cos(a), 0.145 * sin(a), 0.44), (0.175 * cos(a), 0.165 * sin(a) + 0.02, 0.44 - l * 0.6), (0.10 * cos(a), 0.10 * sin(a) + 0.08, 0.42 - l)], [0.075, 0.050, 0.004], GHOST2, "hips", sides=6)
    c.upright([(1.03, 0.142, 0.112), (1.08, 0.134, 0.104)], GOLD, {"hips": 0.5, "spine": 0.5}, sides=10)
    c.upright([(1.385, 0.200, 0.140), (1.44, 0.185, 0.130), (1.50, 0.095, 0.088)], GHOST3, "chest", sides=10)
    c.box((0, -0.138, 1.43), (0.04, 0.02, 0.05), G_MIND, "chest", Ry(45))
    for s in (1, -1):
        c.arm(s, [(-0.12, 0.062, 0.062), (0.05, 0.072, 0.070), (0.5, 0.054, 0.052), (1.0, 0.052, 0.050), (1.45, 0.078, 0.085), (1.85, 0.105, 0.130)], GHOST2)
        c.arm(s, [(1.79, 0.108, 0.134), (1.88, 0.110, 0.137)], GHOST3)
        c.arm(s, [(1.80, 0.095, 0.122), (1.884, 0.095, 0.122)], NAVY)
        c.arm(s, [(1.4, 0.032, 0.030), (1.98, 0.028, 0.026)], GHOST)
        c.hand(s, GHOST, 0.95, grip=False)
    # the open book lies on the right hand
    o = c.bones["hand_r"][0]
    for k in (1, -1):
        r = Rx(12 * k)
        c.box(o + V((-0.13, 0.095 * k, 0.050)), (0.24, 0.185, 0.014), NAVY, "hand_r", r)
        c.box(o + V((-0.13, 0.092 * k, 0.066)), (0.215, 0.165, 0.020), CREAM, "hand_r", r)
    c.build(S, OUTLINE)
    base = dict(at=(0, 0, 0.0), spine=(-3, 0, 0), chest=(4, 0, -4), head=(10, 0, -10), armR=(30, 14, 82, 90), armL=(22, 20, 78, 0), handL=(0, 20, 0), legL=(-0.06, 0.05, 40, 0), legR=(-0.10, 0.08, 40, 0))
    talkers(c, base, 2)
    c.portrait = dict(base, head=(2, 0, 0), armL=(34, 26, 100, 0))
    return c


# ---------- foes that walk on two legs ----------
def brute(c, base, step=0.34, slow=36, reach=0.12):
    """Sleep, walk, two attacks with clear warnings, stagger and a proper fall."""
    J = c.bones
    leg = J["thigh_l"][0].z
    z = lambda k: leg * k

    def foot(p):
        p %= 1
        return step * cos(math.tau * p), 0.28 * max(0, -sin(math.tau * p)) * leg, -14 * max(0, -sin(math.tau * p) * cos(math.tau * p) * 2), 0.04

    def idle(p):
        a = sin(math.tau * p)
        return dict(base, at=(0, 0, z(-0.05) + z(0.012) * a), chest=(8 + 2 * a, 0, 0), head=(-4, 0, 5 * sin(math.tau * p + 1)), armL=(12 + 2 * a, 24, 34, 0), armR=(14 - 2 * a, 24, 44, 0))

    def walk(p):
        a = cos(math.tau * p)
        return dict(base, at=(z(0.05) * sin(math.tau * p), 0, z(-0.06) + z(0.035) * cos(math.tau * 2 * p + 2.4)), hips=(4, 5 * sin(math.tau * p), 9 * a), spine=(6, 0, -6 * a), chest=(6, -3 * sin(math.tau * p), -12 * a), head=(-10, 0, 9 * a),
                    legL=foot(p), legR=foot(p + 0.5), armL=(-34 * a + 8, 24, 36, 0), armR=(22 * a + 14, 26, 50, 0))
    c.animate("idle", (70, idle))
    c.animate("walk", (slow, walk))
    asleep = dict(base, at=(0, 0, z(-0.10)), spine=(16, 0, 0), chest=(18, 0, 0), neck=(20, 0, 0), head=(22, 0, 0), armL=(26, 12, 8, 0), armR=(26, 12, 14, 0))
    c.animate("sleep", (90, lambda p: dict(asleep, chest=(18 + 1.5 * sin(math.tau * p), 0, 0))))
    wide = dict(legL=(step * 0.55, 0, 0, 0.10), legR=(-step * 0.7, 0, 0, 0.10))
    rear = dict(base, at=(0, -0.10, z(-0.08)), hips=(0, 0, -14), spine=(-10, 0, -18), chest=(-10, 0, -24), head=(8, 0, 42), armR=(168, 38, 62, 0), armL=(48, 34, 46, 0), **wide)
    hit = dict(base, at=(0, reach + 0.10, z(-0.22)), hips=(10, 0, 12), spine=(18, 0, 14), chest=(18, 0, 24), head=(-28, 0, -34), armR=(66, 2, 10, 0), handR=(0, 0, 40), armL=(-30, 40, 50, 0), **dict(wide, legL=(step * 1.0, 0, 0, 0.10)))
    c.animate("wind", [(0, idle(0)), (10, rear), (22, dict(rear, chest=(-14, 0, -28), armR=(176, 38, 70, 0))), (30, dict(rear, chest=(-16, 0, -30), armR=(180, 38, 74, 0)))])
    c.animate("hit", [(0, dict(rear, chest=(-16, 0, -30), armR=(180, 38, 74, 0))), (3, hit), (5, dict(hit, at=(0, reach + 0.10, z(-0.25)))), (18, hit), (32, idle(0))])
    up = dict(base, at=(0, -0.05, z(-0.02)), spine=(-14, 0, 0), chest=(-16, 0, 0), head=(18, 0, 0), armL=(178, 26, 52, 0), armR=(178, 26, 52, 0), **wide)
    smash = dict(base, at=(0, reach, z(-0.36)), hips=(22, 0, 0), spine=(26, 0, 0), chest=(24, 0, 0), head=(-44, 0, 0), armL=(64, 8, 8, 0), armR=(64, 8, 8, 0), handR=(0, 0, 40), **wide)
    c.animate("slamwind", [(0, idle(0)), (12, up), (30, dict(up, chest=(-20, 0, 0), at=(0, -0.05, z(0.0))))])
    c.animate("slam", [(0, dict(up, chest=(-20, 0, 0))), (3, smash), (5, dict(smash, at=(0, reach, z(-0.40)))), (20, smash), (34, idle(0))])
    dizzy = lambda p: dict(base, at=(z(0.06) * sin(math.tau * p), -0.08, z(-0.16)), hips=(-4, 5 * sin(math.tau * p), 0), spine=(8, 5 * cos(math.tau * p), 0), chest=(14, 0, 10 * sin(math.tau * p)), head=(20, 12 * cos(math.tau * p), 0), armL=(24, 18, 14, 0), armR=(20, 18, 18, 0), **wide)
    c.animate("stagger", (36, dizzy))
    knees = dict(base, at=(0, 0.02, -leg * 0.52), hips=(6, 0, 0), spine=(18, 0, 0), chest=(20, 0, 0), head=(26, 0, 0), armL=(24, 20, 14, 0), armR=(24, 20, 14, 0), legL=(-leg * 0.42, 0.04, 74, 0.05), legR=(-leg * 0.42, 0.04, 74, 0.05))
    face = dict(knees, at=(0, leg * 0.50, -leg * 0.72), hips=(80, 0, 0), spine=(4, 0, 0), chest=(4, 0, 0), head=(-14, 0, 24), armL=(70, 46, 40, 0), armR=(64, 52, 30, 0), legL=(-leg * 0.45, 0.10, 90, 0.10), legR=(-leg * 0.45, 0.10, 90, 0.10))
    c.animate("die", [(0, dizzy(0)), (12, knees), (22, dict(knees, head=(34, 0, 0))), (34, face), (37, dict(face, at=(0, leg * 0.50, -leg * 0.69))), (40, face)])
    c.portrait = idle(0.2)


def make_sentinel():
    c = Char("sentinel", human(hip=1.12, waist=1.32, chest=1.62, neck=2.30, head=2.36, top=2.95, shx=0.60, shz=2.08, elx=1.10, wrx=1.62, lx=0.27, knee=0.62, ankle=0.17))
    # barrel chest made of overlapping plates on a dark frame
    c.upright([(1.00, 0.24, 0.22), (1.14, 0.34, 0.28), (1.30, 0.26, 0.23)], IRON, "hips", sides=8, square=0.7, flat=True)
    c.upright([(1.24, 0.22, 0.20), (1.45, 0.25, 0.22), (1.62, 0.34, 0.28)], INKY, "spine", sides=8)
    for k in range(3):
        z = 1.30 + k * 0.105
        c.upright([(z, 0.27 + k * 0.03, 0.24 + k * 0.02), (z + 0.07, 0.29 + k * 0.03, 0.26 + k * 0.02)], GOLD, "spine", sides=8, square=0.7, flat=True)
    c.upright([(1.60, 0.38, 0.30), (1.78, 0.56, 0.44), (2.02, 0.66, 0.50), (2.20, 0.60, 0.44), (2.32, 0.34, 0.28)], GOLD, "chest", sides=10, square=0.72, flat=True)
    c.upright([(1.97, 0.675, 0.515), (2.05, 0.675, 0.515)], IRON, "chest", sides=10, square=0.72, flat=True)
    c.path([(0, -0.38, 1.90), (0, -0.55, 1.92)], [0.25, 0.22], IRON, "chest", sides=10, square=1, flat=True)
    c.path([(0, -0.50, 1.91), (0, -0.585, 1.925), (0, -0.61, 1.93)], [0.175, 0.155, 0.07], G_MIGHT, "chest", sides=10, square=1)
    for a in ring_of(6, 0, 300):
        c.box((0.215 * cos(a), -0.565, 1.92 + 0.215 * sin(a)), (0.05, 0.05, 0.05), GOLD, "chest", Ry(-math.degrees(a)))
    for s in (1, -1):  # chimneys and tassets
        c.path([(0.26 * s, 0.36, 1.85), (0.30 * s, 0.44, 2.25), (0.36 * s, 0.46, 2.62)], [0.10, 0.09, 0.075], IRON, "chest", sides=8)
        c.path([(0.355 * s, 0.46, 2.57), (0.365 * s, 0.46, 2.68)], [0.098, 0.104], GOLD, "chest", sides=8)
        c.loft([((0.30 * s, 0, 1.18), (0.13, 0, 0), (0, 0.26, 0), "hips"), ((0.37 * s, 0, 0.86), (0.10, 0, 0), (0, 0.24, 0), {"hips": 0.5, ("thigh_l" if s > 0 else "thigh_r"): 0.5})], GOLD, sides=6, square=0.6, flat=True)
        t = "l" if s > 0 else "r"
        c.leg(s, [(0.0, 0.15, 0.16), (0.5, 0.14, 0.15), (0.95, 0.10, 0.11), (1.1, 0.10, 0.11), (1.9, 0.11, 0.12)], IRON)
        c.leg(s, [(1.05, 0.15, 0.17, -0.01), (1.25, 0.20, 0.21, -0.01), (1.75, 0.19, 0.20, 0), (2.0, 0.16, 0.18)], GOLD, sides=8, square=0.65, flat=True)
        c.leg(s, [(0.82, 0.10, 0.08, -0.13), (1.0, 0.15, 0.12, -0.14), (1.16, 0.10, 0.08, -0.13)], GOLD, sides=8, flat=True)
        c.boot(s, IRON, INKY, 2.35)
        c.arm(s, [(-0.1, 0.17, 0.17), (0.4, 0.15, 0.15), (0.9, 0.12, 0.12), (1.1, 0.12, 0.12), (1.4, 0.14, 0.14)], IRON)
        o = c.bones["arm_" + t][0]
        c.loft([(o + V((x * s, 0, z)), (0, a, 0), (0, 0, b), {"arm_" + t: 0.8, "chest": 0.2}) for x, z, a, b in ((-0.10, 0.10, 0.22, 0.16), (0.04, 0.09, 0.35, 0.27), (0.22, 0.05, 0.36, 0.28), (0.36, 0.0, 0.27, 0.22))], GOLD, sides=8, square=0.75, flat=True)
        c.path([o + V((0.10 * s, 0, 0.32)), o + V((0.16 * s, 0, 0.56))], [0.07, 0.006], IRON, "arm_" + t, sides=5, flat=True)
        c.arm(s, [(1.08, 0.16, 0.16), (1.25, 0.24, 0.23), (1.7, 0.27, 0.25), (2.0, 0.21, 0.19)], GOLD, sides=8, square=0.65, flat=True)
        c.arm(s, [(1.55, 0.275, 0.26), (1.66, 0.28, 0.265)], IRON, sides=8, square=0.65, flat=True)
        c.hand(s, IRON, 2.9, grip=True)
    # small helmet sunk between the shoulders
    P = lambda x, y, z: c.bones["head"][0] + V((x, y, z))
    c.loft([(P(0, y, z), (a, 0, 0), (0, b, 0), "head") for z, a, b, y in ((-0.06, 0.17, 0.17, 0), (0.06, 0.23, 0.25, -0.02), (0.26, 0.24, 0.27, -0.02), (0.40, 0.19, 0.22, 0), (0.48, 0.08, 0.10, 0.01))], GOLD, sides=8, square=0.72, flat=True)
    c.box(P(0, -0.25, 0.20), (0.40, 0.08, 0.10), INKY, "head")
    both(lambda s: c.box(P(0.085 * s, -0.285, 0.20), (0.085, 0.03, 0.045), G_MIGHT, "head", Ry(-10 * s)))
    c.loft([(P(0, y, z), (0.028, 0, 0), (0, b, 0), "head") for z, y, b in ((0.34, 0.02, 0.27), (0.52, 0.05, 0.25), (0.64, 0.12, 0.13))], CRIMSON, sides=6)
    for k in range(3):
        c.box(P(0, -0.262, 0.105 - k * 0.045), (0.24 - k * 0.03, 0.05, 0.02), IRON, "head")
    # hammer
    o = c.bones["hand_r"][0]
    Q = lambda along, up=0, out=0: o + V((-0.305 + out, -along, -0.105 + up))
    c.path([Q(-0.45), Q(1.05)], [0.055, 0.055], HIDE, "hand_r", sides=6)
    c.path([Q(-0.52), Q(-0.42)], [0.085, 0.075], GOLD, "hand_r", sides=6, flat=True)
    c.box(Q(1.18), (0.40, 0.40, 0.80), IRON, "hand_r")
    for k in (1, -1):
        c.box(Q(1.18, 0.40 * k), (0.47, 0.47, 0.12), GOLD, "hand_r")
    c.box(Q(1.18), (0.44, 0.20, 0.30), G_MIGHT, "hand_r")
    c.build(S, OUTLINE, 0.018)
    brute(c, dict(legL=(0.10, 0, 0, 0.10), legR=(-0.10, 0, 0, 0.10), spine=(4, 0, 0)), 0.36, 32)
    return c


def make_weigher():
    c = Char("weigher", human(hip=1.42, waist=1.66, chest=2.02, neck=2.86, head=2.92, top=3.75, shx=0.74, shz=2.58, elx=1.36, wrx=1.98, lx=0.33, knee=0.78, ankle=0.22))
    c.upright([(1.26, 0.36, 0.30), (1.44, 0.46, 0.36), (1.64, 0.38, 0.30)], MARBLE2, "hips", sides=8, square=0.7, flat=True)
    c.upright([(1.58, 0.36, 0.29), (1.80, 0.40, 0.32), (2.06, 0.52, 0.38)], MARBLE, "spine", sides=8, square=0.72, flat=True)
    c.upright([(2.00, 0.54, 0.40), (2.24, 0.74, 0.52), (2.52, 0.86, 0.54), (2.74, 0.74, 0.44), (2.90, 0.34, 0.30)], MARBLE, "chest", sides=10, square=0.7, flat=True)
    for s in (1, -1):  # carved chest and belly
        c.loft([((0.27 * s, y, z), (a, 0, 0), (0, 0.10, 0), "chest") for z, y, a in ((2.18, -0.42, 0.20), (2.36, -0.50, 0.27), (2.56, -0.46, 0.25))], MARBLE, sides=6, square=0.6, flat=True)
        for k in range(2):
            c.box((0.13 * s, -0.31 - k * 0.03, 1.77 + k * 0.17), (0.22, 0.10, 0.14), MARBLE, "spine", Rx(-8))
    # cloth, girdle and medal
    skirt(c, [(1.62, 0.44, 0.35), (1.40, 0.60, 0.48), (1.05, 0.68, 0.56), (0.80, 0.72, 0.60)], CRIMSON, stiff=0.15)
    skirt(c, [(1.62, 0.40, 0.30), (0.86, 0.70, 0.58), (0.77, 0.735, 0.615)], GOLD, stiff=0.15)
    c.upright([(1.54, 0.485, 0.395), (1.68, 0.455, 0.370)], GOLD, {"hips": 0.6, "spine": 0.4}, sides=10, flat=True)
    c.path([(0, -0.36, 1.61), (0, -0.44, 1.61)], [0.15, 0.13], G_WARM, "hips", sides=8, square=1)
    c.hoop((0, -0.41, 1.61), 0.16, 0.03, GOLD, "hips", Rx(90), 16)
    c.box((0, -0.555, 1.15), (0.26, 0.03, 0.72), WINE, {"hips": 0.6, "thigh_l": 0.2, "thigh_r": 0.2}, Rx(-8))
    for x, z0, x1, z1 in ((0.10, 2.70, 0.02, 2.44), (0.02, 2.44, 0.14, 2.20), (0.14, 2.20, 0.05, 1.98), (0.02, 2.44, -0.12, 2.32), (0.14, 2.20, 0.25, 2.10)):
        c.path([(x, -0.585 + (2.44 - z0) ** 2 * 0.6, z0), (x1, -0.585 + (2.44 - z1) ** 2 * 0.6, z1)], [0.020, 0.012], G_HEART, "chest", sides=4)
    for s in (1, -1):
        t = "l" if s > 0 else "r"
        c.leg(s, [(0.0, 0.21, 0.22), (0.5, 0.22, 0.23), (0.9, 0.19, 0.20), (1.1, 0.18, 0.19), (1.4, 0.23, 0.25, 0.02), (1.9, 0.17, 0.19)], MARBLE, sides=8, square=0.72, flat=True)
        c.leg(s, [(1.55, 0.255, 0.27, 0.01), (1.78, 0.235, 0.25, 0.01)], GOLD, sides=8, square=0.72, flat=True)
        c.boot(s, MARBLE2, MARBLE2, 2.75)
        c.arm(s, [(-0.12, 0.26, 0.28), (0.12, 0.33, 0.33), (0.45, 0.27, 0.27), (0.9, 0.20, 0.20), (1.1, 0.21, 0.21), (1.45, 0.30, 0.29), (1.95, 0.22, 0.20)], MARBLE, sides=8, square=0.72, flat=True)
        c.arm(s, [(1.55, 0.325, 0.315), (1.86, 0.28, 0.27)], GOLD, sides=8, square=0.72, flat=True)
        c.arm(s, [(0.52, 0.29, 0.29), (0.62, 0.275, 0.275)], GOLD, sides=8, square=0.72, flat=True)
        c.hand(s, MARBLE2, 3.7, grip=True)
    # one-eyed carved head with a crown of rays
    P = lambda x, y, z: c.bones["head"][0] + V((x, y, z))
    c.loft([(P(0, 0, -0.10), (0.20, 0, 0), (0, 0.20, 0), "neck"), (P(0, 0, 0.10), (0.22, 0, 0), (0, 0.22, 0), "head")], MARBLE2, flat=True)
    c.loft([(P(0, y, z), (a, 0, 0), (0, b, 0), "head") for z, a, b, y in ((-0.02, 0.17, 0.14, -0.13), (0.10, 0.27, 0.27, -0.05), (0.32, 0.33, 0.34, 0), (0.55, 0.33, 0.35, 0), (0.72, 0.26, 0.28, 0.02))], MARBLE, sides=8, square=0.66, flat=True)
    c.loft([(P(0, y, 0.40), (a, 0, 0), (0, 0, b), "head") for y, a, b in ((-0.28, 0.20, 0.125), (-0.36, 0.17, 0.10))], INKY, sides=10, square=0.9)
    c.loft([(P(0, y, 0.40), (a, 0, 0), (0, 0, b), "head") for y, a, b in ((-0.34, 0.115, 0.095), (-0.385, 0.09, 0.075))], G_WARM, sides=10, square=1)
    c.loft([(P(0, y, 0.40), (0.022, 0, 0), (0, 0, 0.072), "head") for y in (-0.36, -0.395)], INKY, sides=6)
    c.box(P(0, -0.33, 0.56), (0.58, 0.16, 0.09), MARBLE2, "head", Rx(12))
    c.loft([(P(0, y, z), (a, 0, 0), (0, b, 0), "head") for z, a, b, y in ((0.20, 0.085, 0.05, -0.32), (0.34, 0.045, 0.04, -0.33))], MARBLE, sides=5, flat=True)
    c.box(P(0, -0.31, 0.115), (0.24, 0.05, 0.028), INKY, "head")
    c.hoop(P(0, 0.20, 0.44), 0.62, 0.035, GOLD, "head", Rx(90), 32)
    for i in range(12):
        a = math.tau * i / 12
        l = 0.30 if i % 3 == 0 else 0.18
        c.path([P(0.62 * cos(a), 0.20, 0.44 + 0.62 * sin(a)), P((0.66 + l) * cos(a), 0.20, 0.44 + (0.66 + l) * sin(a))], [0.045, 0.005], GOLD, "head", sides=4, flat=True)
    c.build(S, OUTLINE, 0.022)
    brute(c, dict(legL=(0.12, 0, 0, 0.12), legR=(-0.12, 0, 0, 0.12)), 0.40, 40)
    return c


# ---------- the ink beast ----------
def make_inkbeast():
    B = {"hips": (V((0, 0.42, 0.78)), V((0, 0.20, 0.84)), None), "spine": (V((0, 0.20, 0.84)), V((0, -0.10, 0.92)), "hips"), "chest": (V((0, -0.10, 0.92)), V((0, -0.42, 0.95)), "spine"),
         "neck": (V((0, -0.42, 0.95)), V((0, -0.58, 0.98)), "chest"), "head": (V((0, -0.58, 0.98)), V((0, -1.02, 0.90)), "neck"), "jaw": (V((0, -0.62, 0.86)), V((0, -1.00, 0.74)), "head"),
         "tail1": (V((0, 0.55, 0.80)), V((0, 0.90, 0.72)), "hips"), "tail2": (V((0, 0.90, 0.72)), V((0, 1.25, 0.82)), "tail1")}
    for t, s in (("l", 1), ("r", -1)):
        B["arm_" + t] = (V((0.30 * s, -0.26, 0.82)), V((0.37 * s, -0.16, 0.46)), "chest")
        B["fore_" + t] = (V((0.37 * s, -0.16, 0.46)), V((0.37 * s, -0.28, 0.10)), "arm_" + t)
        B["paw_" + t] = (V((0.37 * s, -0.28, 0.10)), V((0.37 * s, -0.45, 0.04)), "fore_" + t)
        B["thigh_" + t] = (V((0.22 * s, 0.42, 0.72)), V((0.28 * s, 0.34, 0.42)), "hips")
        B["shin_" + t] = (V((0.28 * s, 0.34, 0.42)), V((0.28 * s, 0.52, 0.10)), "thigh_" + t)
        B["foot_" + t] = (V((0.28 * s, 0.52, 0.10)), V((0.28 * s, 0.36, 0.04)), "shin_" + t)
    c = Char("inkbeast", B, 1.0)
    # one body from haunch to neck, high and heavy at the shoulders
    rows = ((0.62, 0.78, 0.10, 0.12, "hips"), (0.50, 0.79, 0.23, 0.23, "hips"), (0.26, 0.82, 0.25, 0.24, {"hips": 0.5, "spine": 0.5}), (0.02, 0.88, 0.31, 0.31, "spine"),
            (-0.20, 0.94, 0.40, 0.40, "chest"), (-0.40, 0.96, 0.36, 0.35, "chest"), (-0.56, 0.96, 0.24, 0.25, "neck"), (-0.66, 0.95, 0.18, 0.19, "head"))
    c.loft([((0, y, z), (a, 0, 0), (0, 0, b), w) for y, z, a, b, w in rows], TAR, sides=10, square=0.85)
    # skull with heavy brow, open jaw and teeth
    c.loft([((0, y, z), (a, 0, 0), (0, 0, b), "head") for y, z, a, b in ((-0.50, 1.00, 0.20, 0.17), (-0.66, 1.03, 0.26, 0.18), (-0.82, 1.00, 0.24, 0.14), (-0.98, 0.95, 0.18, 0.10), (-1.10, 0.93, 0.11, 0.065))], TAR, sides=8, square=0.72)
    c.loft([((0, y, z), (a, 0, 0), (0, 0, b), "jaw") for y, z, a, b in ((-0.58, 0.82, 0.19, 0.08), (-0.80, 0.76, 0.19, 0.06), (-1.02, 0.74, 0.12, 0.045))], TAR2, sides=8, square=0.72)
    c.loft([((0, y, z), (a, 0, 0), (0, 0, 0.03), "jaw") for y, z, a in ((-0.60, 0.88, 0.14), (-0.94, 0.80, 0.10))], G_MIGHT, sides=6)
    for i in range(5):
        for s in (1, -1):
            y = -1.05 + i * 0.075
            x = (0.085 + i * 0.024) * s
            c.path([(x, y, 0.905), (x * 1.02, y - 0.01, 0.905 - (0.13 if i == 0 else 0.075))], [0.026, 0.003], WHITE, "head", sides=4)
            c.path([(x * 0.92, y + 0.03, 0.775), (x * 0.95, y + 0.02, 0.775 + (0.11 if i == 1 else 0.06))], [0.022, 0.003], WHITE, "jaw", sides=4)
    for x, y, z, r in ((0.125, -0.885, 1.085, 0.050), (0.195, -0.78, 1.075, 0.036), (0.075, -0.80, 1.165, 0.026)):
        for s in (1, -1):
            c.blob((x * s, y, z), r, G_MIGHT, "head", (0.9, 1, 0.75), 6, 4)
    both(lambda s: c.path([(0.03 * s, -0.95, 1.06), (0.15 * s, -0.90, 1.145), (0.27 * s, -0.72, 1.17)], [0.02, 0.045, 0.02], TAR2, "head", sides=5))
    both(lambda s: c.path([(0.17 * s, -0.60, 1.12), (0.28 * s, -0.46, 1.32), (0.27 * s, -0.24, 1.44)], [0.075, 0.05, 0.004], TAR2, "head", sides=5))
    # quills like pen nibs down the back
    for i, (y, z, l) in enumerate(((-0.40, 1.24, 0.34), (-0.24, 1.30, 0.44), (-0.06, 1.24, 0.42), (0.12, 1.12, 0.36), (0.28, 1.04, 0.28), (0.42, 1.00, 0.22))):
        w = "chest" if y < -0.1 else "spine" if y < 0.2 else "hips"
        for x in ((-0.17, 0, 0.17) if i < 4 else (-0.09, 0.09)):
            k = 0.82 if x else 1
            c.path([(x, y, z - 0.10 - abs(x) * 0.35), (x * 1.5, y + l * 0.40 * k, z + l * 0.55 * k), (x * 1.8, y + l * 0.95 * k, z + l * 0.85 * k)], [0.070, 0.050, 0.003], TAR2 if i % 2 else TAR, w, wide=0.7, sides=5)
    for s in (1, -1):
        t = "l" if s > 0 else "r"
        a, f, p = (B[n + t][0] for n in ("arm_", "fore_", "paw_"))
        c.path([a + V((-0.08 * s, 0, 0.10)), a.lerp(f, 0.45), f, f.lerp(p, 0.4), p + V((0, 0, 0.02))], [0.19, 0.15, 0.105, 0.115, 0.085], TAR, ["chest", "arm_" + t, {"arm_" + t: 0.5, "fore_" + t: 0.5}, "fore_" + t, {"fore_" + t: 0.4, "paw_" + t: 0.6}], sides=7)
        c.path([f + V((0, 0.05, 0.02)), f + V((0.02 * s, 0.28, 0.12))], [0.07, 0.004], TAR2, "fore_" + t, sides=5)
        h, k, q = (B[n + t][0] for n in ("thigh_", "shin_", "foot_"))
        c.path([h + V((-0.06 * s, 0.02, 0.08)), h.lerp(k, 0.4), k, k.lerp(q, 0.5), q], [0.17, 0.155, 0.10, 0.07, 0.065], TAR, ["hips", "thigh_" + t, {"thigh_" + t: 0.5, "shin_" + t: 0.5}, "shin_" + t, {"shin_" + t: 0.4, "foot_" + t: 0.6}], sides=7)
        for bone, o, r in (("paw_" + t, p, 1.25), ("foot_" + t, q, 0.95)):
            c.loft([((o.x, o.y + y * r, z * r), (w * r, 0, 0), (0, 0, d * r), bone) for y, z, w, d in ((0.08, 0.06, 0.07, 0.06), (-0.04, 0.065, 0.11, 0.065), (-0.16, 0.045, 0.115, 0.045))], TAR, sides=7)
            for j in (-1, 0, 1):
                c.path([(o.x + j * 0.075 * r, o.y - 0.14 * r, 0.05 * r), (o.x + j * 0.085 * r, o.y - 0.24 * r, 0.055 * r), (o.x + j * 0.09 * r, o.y - 0.33 * r, 0.004)], [0.034 * r, 0.026 * r, 0.003], G_MIGHT if r > 1 else TAR2, bone, sides=5)
    c.path([(0, 0.55, 0.80), (0, 0.76, 0.76), (0, 0.95, 0.73), (0, 1.16, 0.80), (0, 1.38, 0.96)], [0.11, 0.075, 0.055, 0.075, 0.004], TAR, ["hips", "tail1", {"tail1": 0.5, "tail2": 0.5}, "tail2", "tail2"], sides=6)
    c.build(S, OUTLINE, 0.014)

    def breathe(p, k=1.0):
        a = sin(math.tau * p)
        return dict(at=(0, 0, -0.03 + 0.012 * a * k), spine=(1.5 * a, 0, 0), chest=(2 * a, 0, 0), head=(3 * a, 0, 6 * sin(math.tau * p + 1)), jaw=(10 + 5 * a, 0, 0), tail=((6 * a, 0, 14 * a), (10, 0, 24 * sin(math.tau * p - 1))))

    def paw(p, stride, lift):
        p %= 1
        return stride * cos(math.tau * p), lift * max(0, -sin(math.tau * p)), 40 * max(0, -sin(math.tau * p)) * max(0, -cos(math.tau * p)) * 2, 0

    def prowl(p):
        a = cos(math.tau * p)
        return dict(at=(0, 0.02, -0.05 + 0.045 * sin(math.tau * p)), hips=(8 * a, 0, 5 * a), spine=(-8 * a, 0, -4 * a), chest=(-7 * a, 4 * sin(math.tau * p), -5 * a), neck=(6 * a, 0, 0), head=(5 * a, 0, 4 * a), jaw=(16, 0, 0),
                    foreL=paw(p, 0.30, 0.17), foreR=paw(p + 0.42, 0.30, 0.17), legL=paw(p + 0.55, 0.28, 0.14), legR=paw(p + 0.95, 0.28, 0.14), tail=((10 * a, 0, 10 * a), (14, 0, 22 * sin(math.tau * p - 1))))
    c.animate("idle", (60, breathe))
    c.animate("walk", (22, prowl))
    curled = dict(at=(0, 0, -0.42), hips=(0, 6, 0), spine=(4, 0, 8), chest=(6, 0, 10), neck=(24, 0, 12), head=(26, 0, 16), jaw=(0, 0, 0), foreL=(0.16, 0, 0, 0.06), foreR=(0.20, 0, 0, 0.04), legL=(0.10, 0, 0, 0.10), legR=(0.14, 0, 0, 0.10), tail=((-20, 0, 40), (-8, 0, 60)))
    c.animate("sleep", (90, lambda p: dict(curled, at=(0, 0, -0.42 + 0.014 * sin(math.tau * p)), chest=(6 + 1.5 * sin(math.tau * p), 0, 10))))
    coil = dict(at=(0, -0.20, -0.18), hips=(4, 0, 0), spine=(-6, 0, 0), chest=(-10, 0, 0), neck=(-16, 0, 0), head=(4, 0, 0), jaw=(40, 0, 0), tail=((-34, 0, 0), (-40, 0, 0)))
    c.animate("wind", [(0, breathe(0)), (10, coil), (20, dict(coil, at=(0.02, -0.24, -0.21), jaw=(46, 0, 0))), (30, dict(coil, at=(-0.02, -0.26, -0.22), jaw=(50, 0, 0)))])
    bite = dict(at=(0, 0.42, 0.06), hips=(-10, 0, 0), spine=(6, 0, 0), chest=(8, 0, 0), neck=(16, 0, 0), head=(-4, 0, 0), jaw=(2, 0, 0), foreL=(0.55, 0.10, 0, 0.06), foreR=(0.50, 0.04, 0, 0.06), legL=(-0.02, 0, 20, 0), legR=(0.05, 0, 20, 0), tail=((20, 0, 0), (26, 0, 0)))
    c.animate("hit", [(0, dict(coil, jaw=(50, 0, 0))), (2, dict(bite, jaw=(52, 0, 0))), (4, bite), (9, dict(bite, at=(0, 0.34, -0.06), foreL=(0.45, 0, 0, 0.06), foreR=(0.40, 0, 0, 0.06))), (24, breathe(0))])
    rear = dict(at=(0, -0.12, 0.10), hips=(-34, 0, 0), spine=(-14, 0, 0), chest=(-12, 0, 0), neck=(26, 0, 0), head=(20, 0, 0), jaw=(44, 0, 0), foreL=(0.36, 0.95, 40, 0.10), foreR=(0.30, 0.88, 40, 0.10), tail=((26, 0, 0), (20, 0, 0)))
    c.animate("slamwind", [(0, breathe(0)), (12, rear), (30, dict(rear, hips=(-38, 0, 0), jaw=(52, 0, 0)))])
    pound = dict(at=(0, 0.14, -0.26), hips=(8, 0, 0), chest=(6, 0, 0), neck=(-10, 0, 0), head=(-6, 0, 0), jaw=(40, 0, 0), foreL=(0.22, 0, 0, 0.18), foreR=(0.22, 0, 0, 0.18), tail=((-20, 0, 0), (-26, 0, 0)))
    c.animate("slam", [(0, rear), (3, pound), (14, pound), (28, breathe(0))])
    c.animate("stagger", (30, lambda p: dict(at=(0.05 * sin(math.tau * p), -0.06, -0.20), hips=(0, 8 * sin(math.tau * p), 0), chest=(6, 10 * sin(math.tau * p + 0.6), 0), head=(26, 16 * cos(math.tau * p), 0), jaw=(24, 0, 0), foreL=(0.04, 0, 0, 0.14), foreR=(-0.04, 0, 0, 0.14))))
    flat = dict(at=(0.10, 0, -0.52), hips=(0, 76, 0), spine=(0, 6, 0), chest=(0, 4, 0), neck=(14, 0, 0), head=(14, 0, 0), jaw=(28, 0, 0), foreL=(0.3, 0.30, 30, -0.1), foreR=(0.25, 0.02, 30, 0.35), legL=(-0.2, 0.28, 30, -0.1), legR=(-0.15, 0.02, 30, 0.35), tail=((-10, 0, 10), (-10, 0, 20)))
    c.animate("die", [(0, breathe(0)), (5, dict(rear, jaw=(56, 0, 0))), (15, flat), (18, dict(flat, at=(0.10, 0, -0.49))), (21, flat)])
    c.portrait = dict(breathe(0.2), jaw=(34, 0, 0), head=(-4, 0, -14), foreL=(0.12, 0, 0, 0.04))
    return c


MAKERS = {"climber": make_climber, "odran": make_odran, "wren": make_wren, "isaura": make_isaura, "sentinel": make_sentinel, "weigher": make_weigher, "inkbeast": make_inkbeast}
PEOPLE = {}
for i, name in enumerate(ONLY if "ONLY" in globals() else MAKERS):
    c = PEOPLE[name] = MAKERS[name]()
    c.export(os.path.join(MODELS, name + ".glb"))
    c.rig.location.x = i * 2.2
    c.set_pose(c.portrait)
    print(name, len(c.skin.data.polygons), "faces", c.tracks)

# ---------- cards ----------
exec(compile(open(os.path.join(ROOT, "art", "concept", "cards.py"), encoding="utf-8").read(), "cards.py", "exec"), globals())
stage = Stage(S, CARDS, lambda name, at, r, thick, mat: hoop_object(name, at, r, thick, mat))


def hoop_object(name, at, r, thick, mat):
    bpy.ops.mesh.primitive_torus_add(location=at, rotation=(math.pi / 2, 0, 0), major_radius=r, minor_radius=thick, major_segments=72, minor_segments=8)
    o = bpy.context.object
    o.data.materials.append(mat)
    return o


for name, c in PEOPLE.items():
    for other in PEOPLE.values():
        other.skin.hide_render = other is not c
    accent = {"climber": G_MIND, "odran": G_WARM, "wren": G_HEART, "isaura": G_MIND, "weigher": G_HEART}.get(name, G_MIGHT)
    stage.card(name, [c.skin], accent, bust=name in ("climber", "odran", "wren", "isaura"))
for c in PEOPLE.values():
    c.skin.hide_render = False
if len(PEOPLE) == len(MAKERS):
    bpy.data.libraries.write(os.path.join(ROOT, "art", "concept", "characters.blend"), {S}, compress=True)
print("characters done")
