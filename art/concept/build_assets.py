"""Makes the rooms, items and machines for the game, and the item cards. Run inside Blender.

Rebuilds the concept tower first, then cuts the rooms out of it. Characters are made by
build_characters.py.
Everything faces -Y here, which becomes +Z in Godot.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = r"E:\Projects\Exp-Game"
MODELS = os.path.join(ROOT, "climb", "models")
CARDS = os.path.join(ROOT, "climb", "cards")
os.makedirs(MODELS, exist_ok=True)
os.makedirs(CARDS, exist_ok=True)

T = {"__name__": "tower"}
_src = os.path.join(ROOT, "art", "concept", "build_tower.py")
exec(compile(open(_src, encoding="utf-8").read(), _src, "exec"), T)
box, cone, ball, ring, arc, gear, material = (T[n] for n in ("box", "cone", "ball", "ring", "arc", "gear", "material"))
STONE, STONE_DARK, PALE, BRASS, WOOD, CLOTH, RED, INK, MIND, MIGHT, HEART, WARM = (T[n] for n in (
    "STONE", "STONE_DARK", "STONE_PALE", "BRASS", "WOOD", "CLOTH", "CLOTH_RED", "INK", "MIND", "MIGHT", "HEART", "WARM"))
SKIN_A = material("Skin A", (0.62, 0.36, 0.22), 0.6)
SKIN_B = material("Skin B", (0.30, 0.15, 0.08), 0.6)
HAIR_WHITE = material("White hair", (0.72, 0.70, 0.68), 0.9)
HAIR_RED = material("Red hair", (0.42, 0.10, 0.03), 0.8)
LEATHER = material("Leather", (0.24, 0.11, 0.045), 0.7)
LINEN = material("Linen", (0.55, 0.47, 0.33), 0.9)
GHOST = material("Ghost skin", (0.45, 0.72, 0.85), 0.5, 0, 0.55, 0.62)
GHOST_HAIR = material("Ghost hair", (0.70, 0.88, 0.95), 0.5, 0, 0.8, 0.5)
STEEL = material("Steel", (0.30, 0.32, 0.38), 0.35, 0.8)
PAPER = material("Paper", (0.78, 0.68, 0.48), 0.9)
BLUE = material("Tide blue", (0.02, 0.13, 0.36), 0.5)
GLASS = material("Glass", (0.55, 0.75, 0.80), 0.08, 0, 0, 0.3)
TOOTH = material("Tooth", (0.80, 0.76, 0.66), 0.5)

SCENE = "Climb Assets"
old = bpy.data.scenes.get(SCENE)
if old:
    for o in list(old.collection.all_objects):
        bpy.data.objects.remove(o)
    for c in list(old.collection.children_recursive):
        bpy.data.collections.remove(c)
    bpy.data.scenes.remove(old)
S = bpy.data.scenes.new(SCENE)
bpy.context.window.scene = S


def merge(objects, name, pivot=(0, 0, 0), scale=1.0):
    """Many objects into one mesh whose origin is the pivot."""
    bm, mats = bmesh.new(), []
    move = Matrix.Scale(scale, 4) @ Matrix.Translation(-Vector(pivot))
    for o in objects:
        if o.type != "MESH":
            continue
        m = o.data.materials[0]
        if m not in mats:
            mats.append(m)
        me = o.data.copy()
        me.transform(move @ o.matrix_basis)
        for p in me.polygons:
            p.material_index = mats.index(m)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    out = bpy.data.meshes.new(name)
    bm.to_mesh(out)
    bm.free()
    for m in mats:
        out.materials.append(m)
    ob = bpy.data.objects.new(name, out)
    ob.location = Vector(pivot) * scale
    S.collection.objects.link(ob)
    return ob


def lathe(name, profile, mat, col, loc=(0, 0, 0), sides=14, smooth=False):
    bm = bmesh.new()
    loops = [[bm.verts.new((r * math.cos(math.tau * i / sides), r * math.sin(math.tau * i / sides), z))
              for i in range(sides)] for r, z in profile]
    for a, b in zip(loops, loops[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(loops[0][::-1])
    bm.faces.new(loops[-1])
    return T["add"](name, bm, mat, col, loc, smooth=smooth)


class Model:
    """Collects named parts, then exports them under one root."""

    def __init__(self, name, scale=1.0):
        self.name, self.scale, self.parts = name, scale, []

    def part(self, name, pivot, build):
        c = bpy.data.collections.new("temp")
        S.collection.children.link(c)
        build(c)
        self.parts.append(merge(c.objects, name, pivot, self.scale))
        for o in list(c.objects):
            bpy.data.objects.remove(o)
        bpy.data.collections.remove(c)
        return self


ALL = {}


def export(model):
    for o in S.collection.all_objects:
        o.select_set(False)
    names = []
    for o in model.parts:
        # Exact node names matter to the game, so free the name from any earlier model.
        want = o.name.split(".")[0]
        other = bpy.data.objects.get(want)
        if other and other is not o:
            other.name = want + ".used"
        o.name = want
        o.select_set(True)
        names.append(want)
    bpy.context.view_layer.objects.active = model.parts[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, model.name + ".glb"), export_format="GLB",
                              use_selection=True, use_active_scene=True, export_yup=True, export_animations=False, export_lights=False,
                              export_cameras=False)
    ALL[model.name] = model
    for o in model.parts:
        o.hide_render = o.hide_viewport = True
        o.select_set(False)
    print(model.name, names, sum(len(o.data.polygons) for o in model.parts))


# ---------- rooms cut from the tower ----------
def cut(name, prefixes_out, collections, z, extra=None, only=None):
    objs = []
    for c in collections:
        for o in T["scene"].collection.children[c].objects:
            if o.type != "MESH" or any(o.name.startswith(p) for p in prefixes_out):
                continue
            if only and not any(o.name.startswith(p) for p in only):
                continue
            objs.append(o)
    m = Model(name)
    m.parts.append(merge(objs, "room", (0, 0, z)))
    m.parts[0].location = (0, 0, 0)
    if extra:
        m.part("extra", (0, 0, 0), extra)
    export(m)


OUTER = ["Buttress", "Brass band", "Outer gear", "Waterfall", "Vine", "Guardian banner", "Tower eye", "Climber"]


def hub_door(c):
    for x in (-1.32, 1.32):
        box("Door", (2.6, 0.3, 6.1), (x, -12.4, 3.05), WOOD, c)
        for z in (1.2, 3.0, 4.8):
            box("Hinge", (2.3, 0.4, 0.18), (x, -12.4, z), BRASS, c)
        ring("Handle", 0.2, 0.035, (x * 0.35, -12.15, 1.3), BRASS, c, (math.pi / 2, 0, 0), 20)
    for x in (-3.6, 3.6):
        box("Door side", (2.0, 1.0, 9), (x, -12.5, 4.5), STONE, c)


cut("threshold", OUTER + ["Keeper", "Gate", "Doorway glow", "Banner"], ["0 Threshold", "0 Threshold front"], 0, hub_door)
cut("orrery", OUTER + ["Caretaker", "Sentinel", "Orbit", "Planet", "Sun", "Loose gear"], ["1 Orrery", "1 Orrery front"], T["Z"]["one"])


def library_extra(c):
    box("Back walk", (2.2, 4.2, 0.5), (0, 6.4, 0.95), PALE, c)
    cone("Lift isle", 1.9, 1.9, 0.35, (0, 7.6, 0.9), PALE, c, sides=32)
    for x in (-2.6, 2.6):
        box("Ramp", (3.4, 1.6, 0.16), (x, -6.2, 0.62), WOOD, c, (0, math.copysign(0.39, x), 0))
    box("Drain rim", (2.4, 2.4, 0.2), (-7.0, -2.2, 0.1), STONE_DARK, c)
    for i in range(5):
        box("Drain bar", (0.12, 2.2, 0.16), (-7.9 + i * 0.45, -2.2, 0.22), STEEL, c)


cut("library", OUTER + ["Librarian", "Ink", "Flood", "Wheel", "Sluice", "Spoke", "Floating book"],
    ["2 Sunken Library", "2 Sunken Library front"], T["Z"]["two"], library_extra)
cut("scales", OUTER + ["Guardian body", "Guardian head", "Guardian halo", "Guardian eye", "Shoulder", "Arm", "Leg", "Shin",
                       "Scale beam", "Chain", "Pan", "Weight"], ["3 Guardian", "3 Guardian front"], T["Z"]["three"])

SHELLS = [f"{n} {part}" for n in ("0 Threshold", "1 Orrery", "2 Sunken Library", "3 Guardian")
          for part in ("slab", "wall", "rib", "window", "bar", "sill", "head", "lintel")]
cut("outside", ["Climber", "Star", "Moon", "Cloud", "Gate"][:4] + ["Gate"], [c.name for c in T["scene"].collection.children], 0,
    lambda c: (hub_door(c),
               [box("Gate post", (1.2, 1.8, 7), (x, -13, 3.5), PALE, c) for x in (-3.3, 3.3)],
               box("Gate top", (8.6, 2, 1.1), (0, -13, 7.3), PALE, c)),
    only=SHELLS + OUTER[:-1] + ["Roof slab", "Drifting wall", "Binding ring", "Core", "Spire", "Island", "Step", "Lamp", "Crystal rock"])


def staff_shape(c, x=0.0, y=0.0, z=0.0, gem=MIND):
    cone("Staff", 0.026, 0.021, 1.75, (x, y, z), WOOD, c, sides=8)
    for h in (0.75, 1.05, 1.66):
        cone("Band", 0.035, 0.035, 0.05, (x, y, z + h), BRASS, c, sides=8)
    ring("Head ring", 0.13, 0.02, (x, y, z + 1.88), BRASS, c, (math.pi / 2, 0, 0), 28)
    for s in (-1, 1):
        cone("Horn", 0.022, 0.003, 0.20, (x + 0.13 * s, y, z + 1.93), BRASS, c, (0, 0.35 * s, 0), 6)
    ball("Gem", 0.065, (x, y, z + 1.88), gem, c, (0.8, 0.8, 1.3), 1, False)


def two(fn):
    for s in (-1, 1):
        fn(s)


# ---------- items and machines ----------
def simple(name, build, scale=1.0):
    m = Model(name, scale)
    m.part(name, (0, 0, 0), build)
    export(m)


simple("staff", lambda c: staff_shape(c))
simple("hand", lambda c: (
    cone("Sleeve", 0.085, 0.065, 0.32, (0, 0.10, 0), CLOTH, c, (math.pi / 2, 0, 0), 10),
    cone("Cuff", 0.09, 0.09, 0.03, (0, -0.21, 0), BRASS, c, (math.pi / 2, 0, 0), 10),
    box("Palm", (0.095, 0.11, 0.045), (0, -0.29, 0), SKIN_A, c, bevel=0.014),
    [box("Finger", (0.019, 0.085 - abs(i - 1.4) * 0.008, 0.021), (-0.036 + i * 0.024, -0.375, -0.012), SKIN_A, c, (0.3, 0, 0), 0.006)
     for i in range(4)],
    box("Thumb", (0.024, 0.075, 0.024), (0.063, -0.30, -0.005), SKIN_A, c, (0, 0, 0.6), 0.007)))
simple("draught", lambda c: (
    lathe("Flask", [(0.10, 0), (0.17, 0.04), (0.19, 0.15), (0.13, 0.27), (0.055, 0.33), (0.055, 0.43), (0.075, 0.45)], GLASS, c, sides=16, smooth=True),
    lathe("Liquid", [(0.09, 0.02), (0.15, 0.05), (0.165, 0.15), (0.13, 0.21)], MIGHT, c, sides=16, smooth=True),
    cone("Cork", 0.05, 0.06, 0.09, (0, 0, 0.42), LEATHER, c, sides=10),
    ring("Cord", 0.062, 0.012, (0, 0, 0.36), BRASS, c, steps=16)))
simple("core", lambda c: (
    ball("Core", 0.20, (0, 0, 0.3), MIGHT, c),
    [ring("Cage", 0.25, 0.02, (0, 0, 0.3), BRASS, c, r, 32) for r in ((0, 0, 0), (math.pi / 2, 0, 0), (0, math.pi / 2, 0))],
    cone("Stud", 0.07, 0.05, 0.08, (0, 0, 0.0), STEEL, c, sides=8)))
simple("letter", lambda c: (
    box("Sheet", (0.32, 0.012, 0.42), (0, 0, 0.24), PAPER, c, (-0.12, 0.08, 0), 0),
    [box("Line", (0.22 - (i % 3) * 0.03, 0.004, 0.008), (0, -0.012 - 0.0, 0.36 - i * 0.035), WOOD, c, (-0.12, 0.08, 0), 0) for i in range(6)],
    cone("Seal", 0.035, 0.035, 0.012, (0.07, -0.006, 0.10), RED, c, (math.pi / 2, 0, 0), 14)))
simple("toy", lambda c: (
    ball("Toy planet", 0.13, (0, 0, 0.30), BLUE, c),
    ring("Toy ring", 0.21, 0.018, (0, 0, 0.30), WARM, c, (0.35, 0.2, 0), 32),
    cone("Peg", 0.018, 0.018, 0.17, (0, 0, 0.03), WOOD, c, sides=8),
    box("Block", (0.22, 0.22, 0.05), (0, 0, 0.025), WOOD, c),
    box("Name", (0.13, 0.012, 0.022), (0, -0.112, 0.025), PAPER, c, bevel=0)))
simple("tidebook", lambda c: (
    box("Pages", (0.29, 0.075, 0.40), (0.008, 0, 0.23), PAPER, c, bevel=0),
    two(lambda s: box("Cover", (0.32, 0.018, 0.44), (0, 0.046 * s, 0.23), BLUE, c, bevel=0.006)),
    box("Spine", (0.03, 0.11, 0.44), (-0.155, 0, 0.23), BLUE, c, bevel=0.01),
    ring("Moon", 0.075, 0.014, (0, -0.058, 0.27), MIND, c, (math.pi / 2, 0, 0), 28),
    [box("Wave", (0.17 - i * 0.03, 0.008, 0.012), (0, -0.058, 0.13 - i * 0.03), BRASS, c, bevel=0) for i in range(3)]))
simple("pearl", lambda c: (
    ball("Pearl", 0.15, (0, 0, 0.24), INK, c),
    ball("Glimmer", 0.045, (-0.05, -0.12, 0.30), MIND, c, detail=2),
    [cone("Claw", 0.03, 0.006, 0.22, (0.14 * math.cos(a), 0.14 * math.sin(a), 0.04), BRASS, c,
          (0.3 * math.sin(a), -0.3 * math.cos(a), 0), 6) for a in (0.5, 2.1, 3.7, 5.3)],
    cone("Setting", 0.15, 0.13, 0.05, (0, 0, 0), BRASS, c, sides=16)))
simple("lever", lambda c: (
    lathe("Plinth", [(0.36, 0), (0.36, 0.12), (0.24, 0.2), (0.2, 0.8), (0.3, 0.92), (0.3, 1.0)], STONE_DARK, c, sides=8),
    ring("Handwheel", 0.30, 0.035, (0, 0, 1.12), BRASS, c, steps=32),
    [box("Spoke", (0.58, 0.04, 0.03), (0, 0, 1.12), BRASS, c, (0, 0, a), 0) for a in (0, 1.05, 2.1)],
    cone("Axle", 0.06, 0.05, 0.16, (0, 0, 1.0), STEEL, c, sides=10)))
simple("lectern", lambda c: (
    lathe("Column", [(0.32, 0), (0.32, 0.1), (0.12, 0.2), (0.10, 0.95), (0.2, 1.05)], WOOD, c, sides=8),
    box("Rest", (0.62, 0.46, 0.05), (0, 0, 1.12), WOOD, c, (0.45, 0, 0), 0.015)))
simple("lift", lambda c: (
    cone("Plate", 1.35, 1.25, 0.12, (0, 0, 0), STONE_DARK, c, sides=40),
    ring("Outer", 1.2, 0.05, (0, 0, 0.12), BRASS, c, steps=48),
    ring("Inner", 0.75, 0.035, (0, 0, 0.12), BRASS, c, steps=40)))
beam = Model("beam")
beam.part("beam", (0, 0, 0), lambda c: (
    box("Beam", (9.4, 0.22, 0.28), (0, 0, 0), BRASS, c),
    ball("Hub", 0.3, (0, 0, 0), BRASS, c),
    two(lambda s: ring("End", 0.16, 0.04, (4.6 * s, 0, -0.12), BRASS, c, (math.pi / 2, 0, 0), 20))))
export(beam)


def pan(c):
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        foot, top = Vector((1.2 * math.cos(a), 1.2 * math.sin(a), -2.7)), Vector((0, 0, -0.1))
        d = top - foot
        cone("Chain", 0.03, 0.03, d.length, foot, BRASS, c, d.to_track_quat("Z", "Y").to_euler(), 6)
    cone("Dish", 0.9, 1.4, 0.3, (0, 0, -2.95), BRASS, c, sides=32)


simple("pan", pan)
for i in range(4):
    simple(f"weight{i}", lambda c, i=i: (
        lathe("Weight", [(0.2, 0), (0.24, 0.05), (0.22, 0.3), (0.12, 0.38), (0.06, 0.4)], BRASS, c, sides=12),
        ring("Loop", 0.07, 0.02, (0, 0, 0.46), BRASS, c, (math.pi / 2, 0, 0), 16),
        [ball("Pip", 0.03, (-0.045 * i + 0.09 * k, -0.225, 0.17), MIND, c, detail=1) for k in range(i + 1)]), 0.75 + 0.3 * i)
for i, m in enumerate((MIND, MIGHT, HEART)):
    r = (2.2, 3.3, 4.4)[i]
    simple(f"orbit{i}", lambda c, r=r, m=m, i=i: (
        ring("Orbit", r, 0.07, (0, 0, 0), BRASS, c, steps=80),
        two(lambda s: box("Strut", (r, 0.07, 0.07), (r / 2 * s, 0, 0), BRASS, c, bevel=0.01)),
        ball("Planet", (0.34, 0.42, 0.5)[i], (0, -r, 0), m, c),
        ring("Planet ring", (0.34, 0.42, 0.5)[i] * 1.6, 0.035, (0, -r, 0), BRASS, c, (0.4, 0.2, 0), 32)))

# ---------- gift emblems, for the cards ----------
simple("sight", lambda c: (
    ring("Rim", 0.5, 0.045, (0, 0, 0.6), BRASS, c, (math.pi / 2, 0, 0)),
    ball("Iris", 0.27, (0, 0, 0.6), MIND, c, (1, 0.5, 1)),
    ball("Pupil", 0.12, (0, -0.12, 0.6), INK, c, (0.6, 0.4, 1.4)),
    [cone("Lash", 0.035, 0.004, 0.24, (0.55 * math.cos(a), 0, 0.6 + 0.55 * math.sin(a)), BRASS, c, (0, math.pi / 2 - a, 0), 6)
     for a in (math.tau * i / 10 for i in range(10))]))
simple("force", lambda c: (
    box("Fist", (0.44, 0.40, 0.40), (0, 0, 0.6), STONE_DARK, c, bevel=0.09),
    [box("Knuckle", (0.095, 0.12, 0.17), (-0.16 + i * 0.107, -0.22, 0.68), STONE_DARK, c, bevel=0.03) for i in range(4)],
    cone("Wrist", 0.17, 0.19, 0.3, (0, 0, 0.12), STONE_DARK, c, sides=8),
    ring("Bracer", 0.20, 0.035, (0, 0, 0.3), BRASS, c, steps=28),
    [ring("Shock", 0.42 + i * 0.12, 0.018, (0, -0.1, 0.6), MIGHT, c, (math.pi / 2, 0, 0)) for i in range(3)]))
simple("echo", lambda c: (
    lathe("Bell", [(0.42, 0.25), (0.36, 0.33), (0.24, 0.62), (0.17, 0.85), (0.04, 0.92)], BRASS, c, sides=20, smooth=True),
    ball("Clapper", 0.10, (0, 0, 0.22), HEART, c, detail=2),
    ring("Bell loop", 0.08, 0.022, (0, 0, 0.99), BRASS, c, (math.pi / 2, 0, 0), 20),
    [ring("Wave", 0.52 + i * 0.13, 0.013, (0, 0, 0.55), HEART, c, (math.pi / 2, 0, 0)) for i in range(3)]))

# ---------- card pictures ----------
exec(compile(open(os.path.join(ROOT, "art", "concept", "cards.py"), encoding="utf-8").read(), "cards.py", "exec"), globals())
halos = bpy.data.collections.new("Card stage")
S.collection.children.link(halos)
stage = Stage(S, CARDS, lambda name, at, r, thick, mat: ring(name, r, thick, at, mat, halos, (math.pi / 2, 0, 0), 72) or halos.objects[-1])
for n, a in (("staff", MIND), ("draught", MIGHT), ("core", MIGHT), ("letter", HEART), ("toy", HEART), ("tidebook", MIND), ("pearl", MIND),
             ("sight", MIND), ("force", MIGHT), ("echo", HEART)):
    for m in ALL.values():
        for o in m.parts:
            o.hide_render = m is not ALL[n]
    stage.card(n, ALL[n].parts, a)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art", "concept", "assets.blend"), copy=True, compress=True)
print("assets done")
