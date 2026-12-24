"""Shared body parts: head, torso, skirt. Needs rig.py and the default materials."""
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


