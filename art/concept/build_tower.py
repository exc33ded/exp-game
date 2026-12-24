"""Concept model of the watching tower. Run inside Blender; it rebuilds the "Tower Concept" scene.

1 unit = 1 metre. The camera side is -Y. Each floor has a "front" collection that is
hidden for the cutaway and room views.
"""
import math
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

SCENE = "Tower Concept"
random.seed(7)

old = bpy.data.scenes.get(SCENE)
if old:
    for o in list(old.collection.all_objects):
        bpy.data.objects.remove(o)
    for c in list(old.collection.children_recursive):
        bpy.data.collections.remove(c)
    if len(bpy.data.scenes) > 1:
        bpy.data.scenes.remove(old)
scene = bpy.data.scenes.new(SCENE)
bpy.context.window.scene = scene


# ---------- materials ----------
def material(name, color, rough=0.8, metal=0.0, glow=0.0, alpha=1.0):
    m = bpy.data.materials.get("TC " + name) or bpy.data.materials.new("TC " + name)
    if m.node_tree is None:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgba = (*color, 1)
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = rgba
    b.inputs["Emission Strength"].default_value = glow
    b.inputs["Alpha"].default_value = alpha
    m.diffuse_color = rgba
    return m


STONE = material("Stone", (0.36, 0.33, 0.40))
STONE_DARK = material("Dark stone", (0.12, 0.11, 0.17))
STONE_PALE = material("Pale stone", (0.62, 0.56, 0.52))
ROCK = material("Rock", (0.10, 0.09, 0.14), 0.95)
BRASS = material("Brass", (0.80, 0.46, 0.14), 0.3, 0.9)
WOOD = material("Wood", (0.17, 0.075, 0.04))
CLOTH = material("Cloth", (0.09, 0.10, 0.22))
CLOTH_RED = material("Red cloth", (0.45, 0.06, 0.09))
INK = material("Ink", (0.012, 0.01, 0.025), 0.15)
WATER = material("Water", (0.02, 0.32, 0.36), 0.05, 0, 0.15, 0.72)
MIRROR = material("Mirror", (0.75, 0.8, 0.9), 0.04, 1.0)
CLOUD = material("Cloud", (0.42, 0.40, 0.62), 1.0)
MOON = material("Moon", (1.0, 0.86, 0.66), 1, 0, 1.6)
STAR = material("Star", (0.9, 0.92, 1.0), 1, 0, 4)
MIND = material("Mind", (0.02, 0.62, 0.80), 0.4, 0, 1.7)
MIGHT = material("Might", (1.0, 0.16, 0.015), 0.4, 0, 1.9)
HEART = material("Heart", (0.95, 0.05, 0.30), 0.4, 0, 1.8)
WARM = material("Warm light", (1.0, 0.42, 0.08), 0.4, 0, 2.2)
PANE_WARM = material("Warm glass", (1.0, 0.42, 0.10), 0.4, 0, 0.8)
PANE_MIND = material("Teal glass", (0.03, 0.45, 0.60), 0.4, 0, 0.7)
PANE_HEART = material("Rose glass", (0.75, 0.05, 0.24), 0.4, 0, 0.7)
VINE = material("Vine", (0.05, 0.20, 0.10))
BOOKS = [material(f"Book {i}", c) for i, c in enumerate(
    [(0.4, 0.07, 0.07), (0.07, 0.2, 0.3), (0.42, 0.26, 0.07), (0.1, 0.24, 0.13), (0.27, 0.1, 0.3)])]


# ---------- shapes ----------
def group(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c


def add(name, bm, mat, col, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    if smooth:
        me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    o.location, o.rotation_euler, o.scale = loc, rot, scale
    col.objects.link(o)
    return o


def box(name, size, loc, mat, col, rot=(0, 0, 0), bevel=0.06):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Diagonal((*size, 1)))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.3), segments=1, affect="EDGES")
    return add(name, bm, mat, col, loc, rot)


def cone(name, r1, r2, h, loc, mat, col, rot=(0, 0, 0), sides=24):
    """A cylinder or cone standing on loc."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r1, radius2=r2, depth=h,
                          matrix=Matrix.Translation((0, 0, h / 2)))
    return add(name, bm, mat, col, loc, rot)


def ball(name, r, loc, mat, col, scale=(1, 1, 1), detail=3, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    return add(name, bm, mat, col, loc, scale=scale, smooth=smooth)


def ring(name, big, small, loc, mat, col, rot=(0, 0, 0), steps=64, sides=8):
    bm = bmesh.new()
    loops = []
    for i in range(steps):
        a = math.tau * i / steps
        loops.append([bm.verts.new(((big + small * math.cos(b)) * math.cos(a),
                                    (big + small * math.cos(b)) * math.sin(a), small * math.sin(b)))
                      for b in (math.tau * j / sides for j in range(sides))])
    for i in range(steps):
        p, q = loops[i], loops[(i + 1) % steps]
        for j in range(sides):
            k = (j + 1) % sides
            bm.faces.new((p[j], q[j], q[k], p[k]))
    return add(name, bm, mat, col, loc, rot, smooth=True)


def arc(name, r0, r1, a0, a1, z0, z1, mat, col):
    """A curved wall block between two angles, in degrees."""
    bm = bmesh.new()
    corners = []
    for a in (math.radians(a0), math.radians(a1)):
        for r in (r0, r1):
            for z in (z0, z1):
                corners.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
    v = corners
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([v[i] for i in f])
    return add(name, bm, mat, col)


def gear(name, r, loc, mat, col, rot=(0, 0, 0), teeth=14, depth=0.35):
    bm = bmesh.new()
    pts = []
    for i in range(teeth * 4):
        a = math.tau * i / (teeth * 4)
        rr = r if i % 4 < 2 else r * 0.84
        pts.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), 0)))
    face = bm.faces.new(pts)
    top = bmesh.ops.extrude_face_region(bm, geom=[face])
    bmesh.ops.translate(bm, vec=(0, 0, depth), verts=[g for g in top["geom"] if isinstance(g, bmesh.types.BMVert)])
    return add(name, bm, mat, col, loc, rot)


def light(name, loc, color, watts, col, size=0.6, shine=1.0):
    d = bpy.data.lights.new(name, "POINT")
    d.color, d.energy, d.shadow_soft_size, d.specular_factor = color, watts, size, shine
    o = bpy.data.objects.new(name, d)
    o.location = loc
    col.objects.link(o)
    return o


def person(name, x, y, z, col, robe=CLOTH, face=STONE_PALE, glow=None, tall=1.8):
    s = tall / 1.8
    cone(name + " robe", 0.42 * s, 0.16 * s, 1.4 * s, (x, y, z), robe, col, sides=10)
    ball(name + " head", 0.19 * s, (x, y, z + 1.55 * s), face, col, detail=2)
    cone(name + " hood", 0.27 * s, 0.03 * s, 0.5 * s, (x, y + 0.05, z + 1.45 * s), robe, col, sides=10)
    if glow:
        ball(name + " mark", 0.09, (x + 0.38 * s, y - 0.25, z + 0.95 * s), glow, col, detail=2)


# ---------- a floor's shell ----------
def is_front(a):
    a = (a + 180) % 360 - 180
    return -155 < a < -25


def shell(label, z, h, r, wall, pane, sill=2.6, door=False, eye=False):
    room, front = group(label), group(label + " front")
    cone(label + " slab", r + 0.9, r + 0.9, 0.7, (0, 0, z - 0.7), STONE_DARK, room, sides=72)
    cone(label + " floor", r - 1.1, r - 1.1, 0.05, (0, 0, z), STONE, room, sides=72)
    cone(label + " ceiling", r - 0.9, r - 0.9, 0.05, (0, 0, z + h - 0.76), STONE_DARK, room, sides=72)
    for i in range(36):
        a0, a1 = i * 10, i * 10 + 10
        mid = a0 + 5
        plain = eye and 245 < mid < 295  # leave room for the tower's eye
        col = front if is_front(mid) else room
        if door and -105 < (mid + 180) % 360 - 180 < -75:
            arc(label + " lintel", r - 1, r, a0, a1, z + 6.2, z + h - 0.7, wall, col)
            continue
        if i % 4 == 1 and not plain:
            arc(label + " sill", r - 1, r, a0, a1, z, z + sill, wall, col)
            arc(label + " head", r - 1, r, a0, a1, z + h - 2.6, z + h - 0.7, wall, col)
            arc(label + " window", r - 0.6, r - 0.45, a0, a1, z + sill, z + h - 2.6, pane, col)
            arc(label + " bar", r - 0.7, r - 0.3, a0 + 4.6, a1 - 4.6, z + sill, z + h - 2.6, BRASS, col)
            mid_z = (z + sill + z + h - 2.6) / 2
            arc(label + " bar", r - 0.7, r - 0.3, a0, a1, mid_z - 0.08, mid_z + 0.08, BRASS, col)
        else:
            # Three courses with slight steps, so the stone catches the light.
            cuts = [z, z + (h - 0.7) * 0.36, z + (h - 0.7) * 0.7, z + h - 0.7]
            arc(label + " liner", r - 0.92, r - 0.12, a0, a1, z, z + h - 0.7, wall, col)
            for k in range(3):
                arc(label + " wall", r - 1, r + random.uniform(-0.05, 0.13), a0 + 0.12, a1 - 0.12,
                    cuts[k] + 0.03, cuts[k + 1] - 0.03, wall, col)
        if i % 4 == 3 and not plain:
            arc(label + " rib", r, r + 0.75, a0 + 3, a1 - 3, z, z + h - 0.7, STONE_DARK, col)
    return room, front


Z = dict(hub=0, one=9, two=20, three=30, up=42.5)

# ---------- Ground hall: the Threshold ----------
z = Z["hub"]
hub, hub_front = shell("0 Threshold", z, 9, 13, STONE, PANE_WARM, door=True)
for i in range(3):
    cone("Dais", 4.2 - i * 0.6, 4.2 - i * 0.6, 0.25, (0, 1, z + i * 0.25), STONE_PALE, hub, sides=48)
cone("Dial post", 0.7, 0.45, 1.0, (0, 1, z + 0.75), STONE_DARK, hub, sides=12)
cone("Dial", 1.25, 1.25, 0.18, (0, 1, z + 1.72), BRASS, hub, rot=(math.radians(18), 0, 0), sides=36)
for i, m in enumerate((MIND, MIGHT, HEART)):
    a = math.radians(90 + (i - 1) * -38)
    d = 11.2
    x, y = d * math.cos(a), d * math.sin(a)
    turn = a - math.pi / 2
    at = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    for sx in (-1.45, 1.45):
        box("Arch post", (0.7, 0.9, 4.6), at @ Vector((sx, 0, 2.3)), STONE_PALE, hub, (0, 0, turn))
    box("Arch top", (4.1, 1.0, 0.8), at @ Vector((0, 0, 4.95)), STONE_PALE, hub, (0, 0, turn))
    box("Doorway", (2.2, 0.1, 4.5), at @ Vector((0, 0.2, 2.25)), INK, hub, (0, 0, turn))
    ring("Sigil", 0.62, 0.07, at @ Vector((0, 0, 3.1)), m, hub, (math.pi / 2, 0, turn), 36)
    ball("Sigil eye", 0.2, at @ Vector((0, 0, 3.1)), m, hub, detail=2)
    ball("Dial gem", 0.17, (0.75 * (i - 1), 1.05 + 0.1 * abs(i - 1), z + 1.98), m, hub, detail=2)
    light("Arch light", at @ Vector((0, -1.6, 3)), m.diffuse_color[:3], 260, hub)
for x in (-7.5, 7.5):
    cone("Pillar", 0.75, 0.6, 8.2, (x, 3, z), STONE_PALE, hub, sides=8)
    box("Banner", (1.3, 0.06, 4.2), (x, 2.2, z + 5), CLOTH_RED if x > 0 else CLOTH, hub)
person("Climber", -1.0, -4.3, z, hub, glow=MIND)
person("Keeper", 3.9, -0.6, z, hub, robe=CLOTH_RED, glow=WARM, tall=2.2)
light("Hub key", (0, -5, z + 6.8), (1, 0.72, 0.45), 1100, hub, 1.5)
light("Doorway glow", (0, -15.5, z + 3), (1, 0.55, 0.2), 900, hub_front)
box("Gate", (5.4, 0.3, 6), (0, -12.2, z + 3), WARM, hub_front)
for x in (-3.3, 3.3):
    box("Gate post", (1.2, 1.8, 7), (x, -13, z + 3.5), STONE_PALE, hub_front)
box("Gate top", (8.6, 2, 1.1), (0, -13, z + 7.3), STONE_PALE, hub_front)

# ---------- Floor 1: the Orrery ----------
z = Z["one"]
one, one_front = shell("1 Orrery", z, 11, 12, STONE_PALE, PANE_WARM)
cone("Orrery base", 2.6, 1.5, 1.0, (0, 1.5, z), STONE_DARK, one, sides=16)
cone("Orrery post", 0.25, 0.25, 3.4, (0, 1.5, z + 1), BRASS, one, sides=12)
c = Vector((0, 1.5, z + 5.2))
ball("Sun", 0.95, c, WARM, one)
for r, tilt, turn, planet, m in ((2.2, 12, 20, 0.34, MIND), (3.3, -20, 110, 0.5, HEART), (4.4, 28, 215, 0.42, MIGHT)):
    rot = Euler((math.radians(tilt), math.radians(tilt * 0.6), 0))
    ring("Orbit", r, 0.09, c, BRASS, one, rot, 80)
    p = Vector((r * math.cos(math.radians(turn)), r * math.sin(math.radians(turn)), 0))
    p.rotate(rot)
    ball("Planet", planet, c + p, m, one)
for x, y, r, h in ((-6.2, 8.4, 1.9, 5.2), (-3.9, 9.6, 1.1, 7.2), (6.0, 8.6, 2.2, 4.6), (3.4, 9.7, 1.2, 7.0)):
    gear("Wall gear", r, (x, y, z + h), BRASS, one, (math.pi / 2, 0, -math.atan2(x, y)), 16)
# Might: the sentinel whose core can also power the lift.
sx, sy = -6.4, 1.0
for dx in (-0.55, 0.55):
    box("Sentinel leg", (0.6, 0.8, 1.5), (sx + dx, sy, z + 0.75), BRASS, one)
box("Sentinel body", (2.1, 1.3, 1.8), (sx, sy, z + 2.4), BRASS, one, bevel=0.25)
box("Sentinel head", (0.9, 0.9, 0.7), (sx, sy, z + 3.75), STONE_DARK, one, bevel=0.15)
ball("Sentinel eye", 0.17, (sx, sy - 0.46, z + 3.78), MIGHT, one, detail=2)
ball("Sentinel core", 0.33, (sx, sy - 0.6, z + 2.5), MIGHT, one, detail=2)
for dx in (-1.45, 1.45):
    box("Sentinel arm", (0.6, 0.7, 2.1), (sx + dx, sy - 0.1, z + 2.1), STONE_DARK, one)
# Heart: the caretaker who broke the machine on purpose.
person("Caretaker", 6.0, -0.4, z, one, robe=WOOD, glow=HEART, tall=1.6)
box("Workbench", (2.6, 1.0, 0.95), (6.4, 1.6, z + 0.48), WOOD, one)
gear("Loose gear", 0.5, (6.3, 1.5, z + 0.98), BRASS, one)
person("Climber", 0.4, -5.6, z, one, glow=MIND)
light("Sun light", c + Vector((0, -1.4, 0)), (1, 0.6, 0.28), 1500, one, 1)
light("Sentinel light", (sx, -1.8, z + 3), (1, 0.3, 0.1), 260, one)
light("Caretaker light", (6, -2.6, z + 3), (1, 0.35, 0.55), 240, one)
light("Orrery fill", (0, -8, z + 7), (0.5, 0.75, 1), 600, one, 2)

# ---------- Floor 2: the Sunken Library ----------
z = Z["two"]
two, two_front = shell("2 Sunken Library", z, 10, 12.6, STONE, PANE_MIND, sill=6.9)
cone("Flood", 11.5, 11.5, 0.9, (0, 0, z + 0.05), WATER, two, sides=72)
for a in range(-5, 186, 19):
    t = math.radians(a)
    x, y, turn = 10.4 * math.cos(t), 10.4 * math.sin(t), t - math.pi / 2
    at = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    box("Shelf back", (3.4, 0.15, 6.6), at @ Vector((0, 0.45, 3.3)), WOOD, two, (0, 0, turn))
    for sx in (-1.66, 1.66):
        box("Shelf side", (0.15, 1, 6.6), at @ Vector((sx, 0, 3.3)), WOOD, two, (0, 0, turn))
    for k in range(6):
        h = 0.5 + k * 1.2
        box("Shelf", (3.3, 0.95, 0.1), at @ Vector((0, 0, h)), WOOD, two, (0, 0, turn), 0)
        if k == 5:
            break
        bx = -1.55
        while bx < 1.4:
            w, bh = random.uniform(0.13, 0.3), random.uniform(0.6, 0.98)
            if random.random() > 0.14:
                box("Book", (w * 0.9, 0.6, bh), at @ Vector((bx + w / 2, -0.05, h + 0.05 + bh / 2)),
                    random.choice(BOOKS), two, (0, 0, turn), 0)
            bx += w
box("Walkway", (2.2, 15, 0.5), (0, -2, z + 0.95), STONE_PALE, two)
box("Walkway", (13, 2.2, 0.5), (0, 2, z + 0.951), STONE_PALE, two)
cone("Reading isle", 2.7, 2.7, 0.35, (0, 2, z + 1.1), STONE_PALE, two, sides=32)
# Mind: three wheels that move the water.
for i, x in enumerate((-1.3, 0, 1.3)):
    cone("Wheel post", 0.1, 0.1, 1.1, (x, 2.4, z + 1.45), BRASS, two, sides=8)
    ring("Sluice wheel", 0.45, 0.06, (x, 2.2, z + 2.7), BRASS, two, (math.pi / 2, 0, 0), 28)
    box("Spoke", (0.86, 0.05, 0.06), (x, 2.2, z + 2.7), BRASS, two, (0, 0.5 * i, 0), 0)
    ball("Wheel gem", 0.12, (x, 2.13, z + 2.7), MIND, two, detail=2)
# Might: ink beasts blocking the drain.
for x, y, s in ((-6.1, -1.6, 1.25), (-8.2, -0.2, 0.8), (-4.2, -4.6, 0.65)):
    ball("Ink beast", s, (x, y, z + 0.95 + s * 0.45), INK, two, (1.15, 1, 1))
    for dx in (-0.3, 0.3):
        ball("Ink eye", 0.13 * s, (x + dx * s, y - 0.93 * s, z + 0.95 + s * 0.7), MIGHT, two, detail=2)
    for k in range(5):
        cone("Ink spike", 0.2 * s, 0, 0.8 * s, (x + (k - 2) * 0.35 * s, y, z + 0.95 + s * 1.25), INK, two,
             (0, (k - 2) * 0.35, 0), 6)
# Heart: the librarian's ghost.
person("Librarian", 5.0, 1.4, z + 1.35, two, robe=material("Ghost", (0.55, 0.75, 0.9), 0.6, 0, 0.9, 0.6),
       face=STONE_PALE, glow=HEART, tall=2.3)
for i in range(7):
    a = i * 0.9
    box("Floating book", (0.5, 0.36, 0.1), (5.0 + 1.5 * math.cos(a), 1.4 + 1.2 * math.sin(a), z + 2.4 + i * 0.36),
        BOOKS[i % 5], two, (0.4 * math.sin(i), 0.5 * math.cos(i), a), 0)
person("Climber", 0.35, -6.4, z + 1.2, two, glow=MIND)
light("Library key", (0, -4.5, z + 7.6), (1, 0.72, 0.42), 1200, two, 1.5, shine=0)
light("Water light", (-2, -6, z + 2.4), (0.1, 0.8, 0.9), 420, two, shine=0)
light("Ghost light", (4.6, -1, z + 3.6), (1, 0.4, 0.65), 260, two, shine=0)
light("Ink light", (-6, -4.6, z + 3), (1, 0.32, 0.1), 260, two, shine=0)
# Water pouring from the outside wall.
for a in (15, 165, -52, -128):
    t = math.radians(a)
    col = two_front if is_front(a) else two
    box("Waterfall", (0.35, 1.7, 14), (13.4 * math.cos(t), 13.4 * math.sin(t), z - 5.6), WATER, col, (0, 0, t))

# ---------- Floor 3: the Guardian's Scales ----------
z = Z["three"]
three, three_front = shell("3 Guardian", z, 12, 11.6, STONE_DARK, PANE_HEART, eye=True)
for a in (20, 46, 134, 160):
    t = math.radians(a)
    at, turn = Vector((9.7 * math.cos(t), 9.7 * math.sin(t), z + 4)), t - math.pi / 2
    box("Mirror frame", (2.6, 0.25, 6.4), at, BRASS, three, (0, 0, turn))
    box("Mirror", (2.1, 0.1, 5.9), at - Vector((math.cos(t), math.sin(t), 0)) * 0.13, MIRROR, three, (0, 0, turn))
# The Guardian, seated behind the scales.
box("Throne", (6, 2.6, 2.4), (0, 7.4, z + 1.2), STONE, three)
box("Throne back", (5, 0.8, 8), (0, 8.9, z + 4), STONE, three)
box("Guardian body", (3.6, 2.0, 3.6), (0, 7.2, z + 4.1), STONE_PALE, three, bevel=0.5)
box("Guardian head", (2.0, 1.7, 1.9), (0, 6.9, z + 7.1), STONE_PALE, three, bevel=0.45)
ring("Guardian halo", 2.0, 0.12, (0, 7.9, z + 7.2), BRASS, three, (math.pi / 2, 0, 0))
ball("Guardian eye", 0.45, (0, 6.05, z + 7.15), WARM, three, (1.35, 0.5, 0.8))
for x in (-1, 1):
    ball("Shoulder", 1.05, (2.35 * x, 7.1, z + 5.2), STONE_PALE, three, detail=2, smooth=False)
    box("Arm", (1.1, 1.1, 2.8), (2.6 * x, 6.5, z + 3.5), STONE_PALE, three, (0.35, 0, 0), 0.25)
    box("Leg", (1.3, 2.6, 1.2), (1.05 * x, 5.4, z + 2.4), STONE_PALE, three, bevel=0.25)
    box("Shin", (1.2, 1.1, 2.4), (1.05 * x, 4.4, z + 1.2), STONE_PALE, three, bevel=0.25)
# The scales: the side you lean on is heavy, the side you avoid is light.
cone("Scale foot", 1.5, 0.5, 0.7, (0, 0.6, z), BRASS, three, sides=16)
cone("Scale post", 0.2, 0.14, 4.3, (0, 0.6, z + 0.6), BRASS, three, sides=12)
tip = math.radians(9)
box("Scale beam", (9.4, 0.22, 0.28), (0, 0.6, z + 4.9), BRASS, three, (0, -tip, 0))
for s, m in ((-1, MIND), (1, MIGHT)):
    ex, ez = 4.6 * s, z + 4.9 + s * 4.6 * math.sin(tip)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        foot = Vector((ex + 1.2 * math.cos(a), 0.6 + 1.2 * math.sin(a), ez - 2.7))
        top = Vector((ex, 0.6, ez))
        d = top - foot
        cone("Chain", 0.03, 0.03, d.length, foot, BRASS, three, d.to_track_quat("Z", "Y").to_euler(), 6)
    cone("Pan", 0.9, 1.4, 0.3, (ex, 0.6, ez - 2.95), BRASS, three, sides=32)
    ball("Weight", 0.75 if s < 0 else 0.38, (ex, 0.6, ez - (2.0 if s < 0 else 2.3)), m, three)
person("Climber", 0.2, -5.4, z, three, glow=MIND)
light("Guardian light", (0, 2.8, z + 9), (1, 0.7, 0.42), 1300, three, 1)
light("Mind side", (-5, -2.5, z + 3), (0.1, 0.75, 1), 480, three)
light("Might side", (5, -2.5, z + 4), (1, 0.3, 0.08), 480, three)
light("Guardian fill", (0, -8, z + 7), (0.6, 0.6, 1), 500, three, 2)
# The tower's eye, on the outside.
eye = (0, -11.9, z + 5.6)
ring("Tower eye rim", 3.0, 0.38, eye, BRASS, three_front, (math.pi / 2, 0, 0))
ring("Tower eye inner", 2.2, 0.14, eye, BRASS, three_front, (math.pi / 2, 0, 0))
cone("Tower eye socket", 3.0, 3.0, 0.5, (0, -11.3, z + 5.6), INK, three_front, (math.pi / 2, 0, 0), 48)
ball("Tower eye iris", 1.35, eye, WARM, three_front, (1, 0.45, 1))
ball("Tower eye pupil", 0.62, (0, -12.45, z + 5.6), INK, three_front, (0.55, 0.4, 1.5))
light("Tower eye light", (0, -15, z + 5.6), (1, 0.5, 0.15), 900, three_front)

# ---------- Outside details, so each floor reads from far away ----------
for i in range(12):  # Threshold: heavy buttresses
    a = i * 30 + 15
    if abs(a - 270) < 20:
        continue
    col = hub_front if is_front(a) else hub
    arc("Buttress", 13, 15.0, a - 3.5, a + 3.5, -0.5, 4.2, STONE_DARK, col)
    arc("Buttress", 13, 14.2, a - 2.8, a + 2.8, 4.2, 7.2, STONE_DARK, col)
for a in range(5, 360, 10):  # Orrery: brass bands
    col = one_front if is_front(a) else one
    for band in (Z["one"] + 1.0, Z["one"] + 9.4):
        arc("Brass band", 12, 12.9, a - 5, a + 5, band, band + 0.45, BRASS, col)
for a, r, h in ((-90, 2.7, 5.4), (-112, 1.7, 7.0), (-70, 1.9, 3.6), (-38, 2.2, 5.6), (-142, 2.2, 4.4)):
    t = math.radians(a)
    gear("Outer gear", r, (12.75 * math.cos(t), 12.75 * math.sin(t), Z["one"] + h), BRASS, one_front,
         (math.pi / 2, 0, t + math.pi / 2), 18, 0.4)
for i in range(70):  # Library: hanging greenery
    a = random.uniform(0, 360)
    t, drop = math.radians(a), random.uniform(1, 4.5)
    cone("Vine", 0.10, 0.34, drop, (13.2 * math.cos(t), 13.2 * math.sin(t), Z["two"] + 9.4 - drop), VINE,
         two_front if is_front(a) else two, sides=5)
for a in (-140, -40):  # Guardian: long banners
    t = math.radians(a)
    box("Guardian banner", (2.0, 0.15, 8.5), (12.6 * math.cos(t), 12.6 * math.sin(t), Z["three"] + 6), CLOTH_RED,
        three_front, (0, 0, t + math.pi / 2))

# ---------- Upper floors: still rebuilding themselves ----------
upper = group("4 Unbuilt floors")
cone("Roof slab", 12.5, 12.5, 0.7, (0, 0, Z["up"] - 1.2), STONE_DARK, upper, sides=72)
for n, (base, h, r, gap, m) in enumerate(((44, 6, 10.4, 0.25, MIND), (53, 5, 8.6, 0.4, MIGHT), (61, 4.5, 6.6, 0.5, HEART))):
    for i in range(24):
        if random.random() < gap:
            continue
        lift, push = random.uniform(-0.5, 0.5) * (n + 1), random.uniform(0, 0.55) * (n + 1)
        a = i * 15
        o = arc("Drifting wall", r - 1, r, a + 0.6, a + 14.4, base + lift, base + h + lift, (STONE, STONE_PALE)[i % 2], upper)
        t = math.radians(a + 7.5)
        o.location = (push * math.cos(t), push * math.sin(t), 0)
    ring("Binding ring", r + 1.4, 0.16, (0, 0, base + h / 2), m, upper, (0.10 * (n + 1), 0.07 * (n - 1), 0), 96)
    cone("Core", 1.8 - n * 0.3, 1.5 - n * 0.3, h + 4, (0, 0, base - 2), STONE_DARK, upper, sides=8)
    light("Core light", (0, -r - 3, base + h / 2), m.diffuse_color[:3], 700, upper, 1)
cone("Spire", 2.4, 0, 9, (0, 0, 68), STONE_DARK, upper, sides=8)
ball("Spire star", 0.8, (0, 0, 78), WARM, upper)

# ---------- Outside ----------
out = group("Outside")
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
for v in bm.verts:
    v.co *= random.uniform(0.93, 1.07)
    v.co.z = min(v.co.z, 0.02) if v.co.z > 0 else v.co.z * (1.5 - 0.5 * math.hypot(v.co.x, v.co.y))
add("Island", bm, ROCK, out, (0, -3, -0.9), scale=(25, 25, 19))
for i in range(13):
    box("Step", (6.5 + i * 0.25, 1.05, 0.5), (0, -14.4 - i * 0.95, -0.1 - i * 0.09), STONE_PALE, out)
for i in range(6):
    for x in (-5.2, 5.2):
        y = -15 - i * 2.1
        if i % 2 == 0:
            cone("Lamp post", 0.16, 0.1, 2.4, (x, y, -0.8), STONE_DARK, out, sides=6)
            ball("Lamp", 0.28, (x, y, 1.75), WARM, out, detail=2)
for i in range(16):
    a, d = random.uniform(0, math.tau), random.uniform(16, 21)
    x, y = d * math.cos(a), d * math.sin(a) - 3
    if abs(x) < 7 and y < 0:
        continue
    s = random.uniform(1, 2.4)
    cone("Crystal rock", s * 0.6, 0.05, s * 2, (x, y, -1.2), ROCK, out, (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0), 6)
person("Climber", 0.5, -21.5, -0.65, out, glow=MIND)
for i in range(120):
    a, d = random.uniform(0, math.tau), random.uniform(34, 95)
    x, y = d * math.cos(a), d * math.sin(a)
    if y < -48:
        continue
    s = random.uniform(5, 12)
    ball("Cloud", s, (x, y, -20 + random.uniform(-5, 3) + max(0, y) * 0.07), CLOUD, out, (1.5, 1.1, 0.55), 3)
ball("Moon", 21, (27, 190, 72), MOON, out, detail=5)
for i in range(260):
    ball("Star", random.uniform(0.15, 0.42), (random.uniform(-150, 150), 210, random.uniform(-10, 160)), STAR, out, detail=1)

sun = bpy.data.lights.new("Moonlight", "SUN")
sun.color, sun.energy, sun.angle = (0.62, 0.70, 1.0), 3.2, 0.05
o = bpy.data.objects.new("Moonlight", sun)
o.rotation_euler = (math.radians(52), 0, math.radians(-42))
out.objects.link(o)

world = bpy.data.worlds.get("Tower sky") or bpy.data.worlds.new("Tower sky")
if world.node_tree is None:
    world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.012, 0.011, 0.045, 1)
bg.inputs["Strength"].default_value = 1.0
scene.world = world


# ---------- cameras ----------
def camera(name, loc, target, lens):
    d = bpy.data.cameras.new(name)
    d.lens, d.clip_end = lens, 600
    o = bpy.data.objects.new(name, d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(o)
    return o


camera("Cam outside", (-34, -118, 14), (0, 0, 32), 42)
camera("Cam cutaway", (0, -125, 27), (0, 0, 20.5), 62)
camera("Cam 0 Threshold", (-2.6, -13.5, 3.6), (0.3, 3, 3.1), 21)
camera("Cam 1 Orrery", (-2.0, -13.5, Z["one"] + 3.6), (0.2, 3, Z["one"] + 4.0), 20)
camera("Cam 2 Sunken Library", (2.4, -14, Z["two"] + 4.6), (-0.3, 3, Z["two"] + 3.0), 21)
camera("Cam 3 Guardian", (-1.8, -14, Z["three"] + 3.2), (0.1, 3, Z["three"] + 4.3), 20)
scene.camera = bpy.data.objects["Cam outside"]
scene.render.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "AgX"
scene.eevee.taa_render_samples = 64
scene.eevee.use_raytracing = True

# A soft bloom around everything that glows.
tree = bpy.data.node_groups.get("TC Bloom") or bpy.data.node_groups.new("TC Bloom", "CompositorNodeTree")
tree.nodes.clear()
if not tree.interface.items_tree:
    tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
layers, glare, end = (tree.nodes.new(t) for t in ("CompositorNodeRLayers", "CompositorNodeGlare", "NodeGroupOutput"))
layers.scene = scene
glare.inputs["Type"].default_value = "Bloom"
glare.inputs["Threshold"].default_value = 1.0
glare.inputs["Strength"].default_value = 0.35
tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
tree.links.new(glare.outputs["Image"], end.inputs[0])
scene.compositing_node_group = tree


def show(view):
    """Set the scene up for one view: "outside", "cutaway" or a room's collection name."""
    rooms = ["0 Threshold", "1 Orrery", "2 Sunken Library", "3 Guardian"]
    for r in rooms:
        single = view in rooms
        scene.collection.children[r].hide_render = single and r != view
        scene.collection.children[r].hide_viewport = single and r != view
        scene.collection.children[r + " front"].hide_render = view != "outside"
        scene.collection.children[r + " front"].hide_viewport = view != "outside"
    for c in ("4 Unbuilt floors", "Outside"):
        scene.collection.children[c].hide_render = view in rooms
        scene.collection.children[c].hide_viewport = view in rooms
    scene.camera = next(o for o in scene.collection.objects if o.name.split(".")[0] == "Cam " + view)
    tall = view in ("outside", "cutaway")
    scene.render.resolution_x, scene.render.resolution_y = (1080, 1600) if tall else (1600, 900)


show("outside")
print("built", len(scene.collection.all_objects), "objects")
