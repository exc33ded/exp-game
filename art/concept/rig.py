"""Tools for building low-detail characters with a skeleton. Used by build_characters.py.

Everything faces -Y. The character's left is +X. Arms are modelled straight out to the sides.
Meshes are made of lofts: rings of points joined into a skin, each ring tied to one or two bones.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

V = Vector
RAD = math.radians


def Rx(a): return Matrix.Rotation(RAD(a), 3, "X")
def Ry(a): return Matrix.Rotation(RAD(a), 3, "Y")
def Rz(a): return Matrix.Rotation(RAD(a), 3, "Z")


def material(name, color, rough=0.8, metal=0.0, glow=0.0, alpha=1.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    out, b = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeBsdfPrincipled")
    t.links.new(b.outputs[0], out.inputs[0])
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    m.diffuse_color = (*color, alpha)
    return m


class Char:
    def __init__(self, name, bones, scale=1.0):
        self.name, self.scale, self.bones = name, scale, bones  # bones: name -> (head, tail, parent)
        self.bm = bmesh.new()
        self.deform = self.bm.verts.layers.deform.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats, self.order = [], list(bones)

    # ---------- skin ----------
    def _weigh(self, vert, w):
        if callable(w):
            w = w(vert.co)
        if isinstance(w, str):
            w = {w: 1}
        total = sum(w.values())
        for bone, amount in w.items():
            if amount > 0.001:
                vert[self.deform][self.order.index(bone)] = amount / total

    def loft(self, rings, mat, sides=8, square=0.8, turn=0.5, flat=False):
        """rings: (centre, half-width vector, half-depth vector, weights)."""
        if mat not in self.mats:
            self.mats.append(mat)
        index, loops, run, last = self.mats.index(mat), [], 0.0, None
        for c, u, v, w in rings:
            c, u, v = V(c), V(u), V(v)
            if last is not None:
                run += (c - last).length + 0.02
            last, ring = c, []
            for i in range(sides):
                a = math.tau * (i + turn) / sides
                ca, sa = math.cos(a), math.sin(a)
                k = lambda x: math.copysign(abs(x) ** square, x)
                vert = self.bm.verts.new(c + u * k(ca) + v * k(sa))
                self._weigh(vert, w)
                ring.append(vert)
            loops.append((ring, run, max(u.length, v.length)))
        faces = []
        for (a, ra, wa), (b, rb, wb) in zip(loops, loops[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                f = self.bm.faces.new((a[i], a[j], b[j], b[i]))
                for loop, (x, y, r) in zip(f.loops, ((i, ra, wa), (i + 1, ra, wa), (i + 1, rb, wb), (i, rb, wb))):
                    loop[self.uv].uv = (x / sides * max(wa, wb) * 6, y)
                faces.append(f)
        for ring in (loops[0][0][::-1], loops[-1][0]):
            f = self.bm.faces.new(ring)
            for loop in f.loops:
                loop[self.uv].uv = (loop.vert.co.x, loop.vert.co.y + loop.vert.co.z)
            faces.append(f)
        for f in faces:
            f.material_index, f.smooth = index, not flat
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)

    def upright(self, rows, mat, w, x=0.0, **k):
        """Stacked rings. rows: (height, half-width, half-depth, y offset)."""
        self.loft([((x, r[3] if len(r) > 3 else 0, r[0]), (r[1], 0, 0), (0, r[2], 0), w) for r in rows], mat, **k)

    def path(self, points, radii, mat, w, wide=1.0, sides=6, **k):
        """A tube along any line: hair, fingers, tails, horns, straps."""
        pts = [V(p) for p in points]
        rings, side = [], None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None:
                side = d.cross(V((0, 1, 0)) if abs(d.y) < 0.9 else V((0, 0, 1))).normalized()
            side = (side - d * side.dot(d)).normalized()
            rings.append((p, side * radii[i] * wide, d.cross(side) * radii[i], w[i] if isinstance(w, list) else w))
        self.loft(rings, mat, sides=sides, **k)

    def box(self, at, size, mat, w, rot=None, taper=1.0, **k):
        rot = rot or Matrix.Identity(3)
        x, y, z = (V(size) / 2)
        r2 = math.sqrt(2)
        self.loft([(V(at) + rot @ V((0, 0, -z)), rot @ V((x * r2, 0, 0)), rot @ V((0, y * r2, 0)), w),
                   (V(at) + rot @ V((0, 0, z)), rot @ V((x * r2 * taper, 0, 0)), rot @ V((0, y * r2 * taper, 0)), w)],
                  mat, sides=4, square=1, turn=0.5, flat=True, **k)

    def blob(self, at, r, mat, w, size=(1, 1, 1), sides=8, rows=5, **k):
        at, (sx, sy, sz) = V(at), size
        self.loft([(at + V((0, 0, -r * sz * math.cos(math.pi * (i + 0.35) / (rows - 0.3)))),
                    (r * sx * math.sin(math.pi * (i + 0.35) / (rows - 0.3)), 0, 0),
                    (0, r * sy * math.sin(math.pi * (i + 0.35) / (rows - 0.3)), 0), w) for i in range(rows)], mat, sides=sides, square=1, **k)

    def hoop(self, at, r, thick, mat, w, rot=None, steps=20, sides=5):
        rot, at = rot or Matrix.Identity(3), V(at)
        if mat not in self.mats:
            self.mats.append(mat)
        rings = []
        for i in range(steps):
            a = math.tau * i / steps
            out = V((math.cos(a), math.sin(a), 0))
            ring = []
            for j in range(sides):
                b = math.tau * j / sides
                vert = self.bm.verts.new(at + rot @ (out * (r + thick * math.cos(b)) + V((0, 0, thick * math.sin(b)))))
                self._weigh(vert, w)
                ring.append(vert)
            rings.append(ring)
        faces = []
        for i in range(steps):
            a, b = rings[i], rings[(i + 1) % steps]
            for j in range(sides):
                faces.append(self.bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides])))
        for f in faces:
            f.material_index, f.smooth = self.mats.index(mat), True
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)

    # ---------- limbs, with bending joints ----------
    def arm(self, s, rows, mat, **k):
        """rows: (place, half-depth, half-height). Place 0 is the shoulder, 1 the elbow, 2 the wrist."""
        t = "l" if s > 0 else "r"
        sh, el, wr = (self.bones[b + t][0] for b in ("arm_", "fore_", "hand_"))

        def at(p):
            return sh.lerp(el, p) if p < 1 else el.lerp(wr, p - 1)

        def w(p):
            if p < 0.15:
                return {"chest": 0.45 - p * 2, "arm_" + t: 0.7}
            bend = min(1, max(0, 0.5 + (p - 1) / 0.3))
            return {"arm_" + t: 1 - bend, "fore_" + t: bend}
        self.loft([(at(r[0]), (0, r[1], 0), (0, 0, r[2]), w(r[0])) for r in rows], mat, **k)

    def leg(self, s, rows, mat, **k):
        """rows: (place, half-width, half-depth, y offset). Place 0 is the hip, 1 the knee, 2 the ankle."""
        t = "l" if s > 0 else "r"
        hip, knee, ankle = (self.bones[b + t][0] for b in ("thigh_", "shin_", "foot_"))

        def at(p):
            return hip.lerp(knee, p) if p < 1 else knee.lerp(ankle, p - 1)

        def w(p):
            if p < 0.15:
                return {"hips": 0.5, "thigh_" + t: 0.5}
            bend = min(1, max(0, 0.5 + (p - 1) / 0.3))
            return {"thigh_" + t: 1 - bend, "shin_" + t: bend}
        self.loft([(at(r[0]) + V((0, r[3] if len(r) > 3 else 0, 0)), (r[1], 0, 0), (0, r[2], 0), w(r[0])) for r in rows], mat, **k)

    def hand(self, s, mat, size=1.0, grip=True):
        t = "hand_" + ("l" if s > 0 else "r")
        o = self.bones[t][0]

        def p(x, y, z):
            return o + V((x * s, y, z)) * size
        self.loft([(p(x, 0, z), (0, a * size, 0), (0, 0, b * size), t) for x, z, a, b in
                   ((-0.01, 0, 0.034, 0.028), (0.03, 0, 0.052, 0.032), (0.085, -0.004, 0.054, 0.027), (0.105, -0.008, 0.048, 0.02))], mat, square=0.6)
        curl = [(0.085, 0), (0.135, -0.012), (0.142, -0.055), (0.105, -0.075)] if grip else [(0.085, 0), (0.125, -0.006), (0.158, -0.026), (0.176, -0.055)]
        for i in range(4):
            y = -0.042 + i * 0.028
            self.path([p(x, y, z) for x, z in curl], [0.0155 * size] * 3 + [0.011 * size], mat, t, sides=5)
        thumb = [(0.02, -0.045, -0.01), (0.055, -0.075, -0.03), (0.095, -0.062, -0.062)] if grip else [(0.02, -0.045, -0.005), (0.055, -0.078, -0.015), (0.095, -0.086, -0.03)]
        self.path([p(*q) for q in thumb], [0.02 * size, 0.018 * size, 0.012 * size], mat, t, sides=5)

    def boot(self, s, mat, sole, size=1.0):
        t = "l" if s > 0 else "r"
        o = self.bones["foot_" + t][0]
        rows = ((0.075, 0.035, 0.05, 0.055), (0.05, 0.052, 0.068, 0.07), (-0.02, 0.058, 0.075, 0.078), (-0.10, 0.066, 0.055, 0.058), (-0.17, 0.062, 0.044, 0.047), (-0.205, 0.038, 0.03, 0.034))
        self.loft([((o.x, y * size, z * size), (a * size, 0, 0), (0, 0, b * size), "foot_" + t) for y, a, b, z in rows], mat, square=0.62)
        self.loft([((o.x, y * size, 0.014 * size), (a * size * 1.1, 0, 0), (0, 0, 0.016 * size), "foot_" + t) for y, a, b, z in rows], sole, square=0.5)

    # ---------- finish ----------
    def build(self, scene, outline, thick=0.011):
        for f in self.bm.faces:  # painted-on shading: darker underneath and a little uneven
            f.normal_update()
        paint = self.bm.loops.layers.float_color.new("Color")
        top = max(v.co.z for v in self.bm.verts)
        dice = random.Random(3)
        for f in self.bm.faces:
            uneven = dice.uniform(0.93, 1.04)
            for loop in f.loops:
                n = (loop.vert.normal if f.smooth else f.normal).z
                c = (0.66 + 0.34 * min(1, max(0, n * 0.6 + 0.6))) * (0.80 + 0.20 * min(1, loop.vert.co.z / top * 1.3)) * uneven
                loop[paint] = (c, c * 0.985, min(1, c * 1.02), 1)
        for e in self.bm.edges:
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < RAD(55)
        for v in self.bm.verts:
            v.co *= self.scale
        mesh = bpy.data.meshes.new(self.name + "_skin")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in self.mats:
            mesh.materials.append(m)
        mesh.color_attributes.active_color_index = 0
        arm = bpy.data.armatures.new(self.name + "_bones")
        self.rig = bpy.data.objects.new(self.name + "_rig", arm)
        scene.collection.objects.link(self.rig)
        self.skin = bpy.data.objects.new(self.name + "_skin", mesh)
        scene.collection.objects.link(self.skin)
        bpy.context.view_layer.objects.active = self.rig
        bpy.ops.object.mode_set(mode="EDIT")
        for name, (head, tail, parent) in self.bones.items():
            b = arm.edit_bones.new(name)
            b.head, b.tail = head * self.scale, tail * self.scale
            if parent:
                b.parent = arm.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        for name in self.order:
            self.skin.vertex_groups.new(name=name)
        self.skin.parent = self.rig
        self.skin.modifiers.new("Bones", "ARMATURE").object = self.rig
        line = self.skin.modifiers.new("Outline", "SOLIDIFY")  # only for pictures; the game draws its own
        line.thickness, line.offset, line.use_flip_normals, line.material_offset = thick * self.scale, 1, True, 99
        line.use_rim = False
        mesh.materials.append(outline)
        self.rest = {b.name: b.matrix_local.to_3x3() for b in arm.bones}
        for p in self.rig.pose.bones:
            p.rotation_mode = "QUATERNION"
        self.tracks = []
        return self

    # ---------- poses ----------
    def turns(self, pose):
        """Turns a readable pose into one rotation per bone, measured in the character's own axes.

        hips, spine, chest, neck, head, jaw: (forward, to the left, turn)   at: (x, forward, up)
        armL, armR: (swing forward, lift out, elbow, twist)                handL, handR: (roll, bend, turn)
        legL, legR: (foot forward, foot up, toes down, foot out)           cape: (first, second)
        """
        out = {}
        for b in ("hips", "spine", "chest", "neck", "head", "jaw"):
            if b in self.bones:
                p = pose.get(b, (0, 0, 0))
                out[b] = Rz(p[2]) @ Ry(p[1]) @ Rx(p[0])
        x, f, u = pose.get("at", (0, 0, 0))
        move = V((x, -f, u))
        for side, s in (("L", 1), ("R", -1)):
            t = side.lower()
            if "hand_" + t in self.bones:
                swing, lift, elbow, twist = pose.get("arm" + side, (0, 12, 15, 0))
                out["arm_" + t] = Rx(-swing) @ Ry(s * (90 - lift)) @ Rx(twist)
                out["fore_" + t] = Rz(-s * elbow)
                r, b, k = pose.get("hand" + side, (0, 0, 0))
                out["hand_" + t] = Rx(r) @ Ry(s * b) @ Rz(-s * k)
            pairs = [("leg", "thigh_", "shin_", "foot_")]
            if "paw_" + t in self.bones:
                pairs.append(("fore", "arm_", "fore_", "paw_"))
            for chan, up, low, end in pairs:
                fwd, lift, toe, away = pose.get(chan + side, (0, 0, 0, 0))
                hip, knee, ankle = (self.bones[b + t][0] for b in (up, low, end))
                base, pivot = out["hips"], self.bones["hips"][0]
                start = pivot + move + base @ (hip - pivot)
                parent = base
                if chan == "fore":  # front legs hang from the chest
                    sp, ch = self.bones["spine"][0], self.bones["chest"][0]
                    sp_at = pivot + move + base @ (sp - pivot)
                    ch_at = sp_at + base @ out["spine"] @ (ch - sp)
                    parent = base @ out["spine"] @ out["chest"]
                    start = ch_at + parent @ (hip - ch)
                goal = V((ankle.x + s * away, ankle.y - fwd, ankle.z + lift))
                a, b = (knee - hip).length, (ankle - knee).length
                v = goal - start
                d = min(max(v.length, abs(a - b) + 0.02), (a + b) * 0.998)
                v.normalize()
                ahead = V((0, -1, 0)) if chan == "leg" else V((0, 1, 0))
                pole = (ahead - v * ahead.dot(v)).normalized()
                angle = math.acos(max(-1, min(1, (a * a + d * d - b * b) / (2 * a * d))))
                first = v * math.cos(angle) + pole * math.sin(angle)
                second = (v * d - first * a).normalized()
                front = pole if chan == "leg" else -pole
                hinge = front.cross(v).normalized()

                def frame(direction):
                    z = -direction
                    return Matrix((hinge, z.cross(hinge), z)).transposed()
                # the legs may be bent at rest, so compare with their rest frames
                def rest(p, q):
                    z = -(q - p).normalized()
                    x = V((1, 0, 0))
                    x = (x - z * x.dot(z)).normalized()
                    return Matrix((x, z.cross(x), z)).transposed()
                up_r, low_r = frame(first) @ rest(hip, knee).transposed(), frame(second) @ rest(knee, ankle).transposed()
                out[up + t] = parent.transposed() @ up_r
                out[low + t] = up_r.transposed() @ low_r
                out[end + t] = low_r.transposed() @ Rx(toe)
        for i, chain in enumerate(("cape", "tail")):
            for k, a in enumerate(pose.get(chain, (0, 0, 0))):
                if f"{chain}{k + 1}" in self.bones:
                    a = a if isinstance(a, tuple) else (a, 0, 0)
                    out[f"{chain}{k + 1}"] = Rz(a[2]) @ Ry(a[1]) @ Rx(a[0])
        return out, move

    def set_pose(self, pose, key=None):
        turns, move = self.turns(pose)
        for p in self.rig.pose.bones:
            r = self.rest[p.name]
            q = (r.transposed() @ turns.get(p.name, Matrix.Identity(3)) @ r).to_quaternion()
            if key is not None:
                q.make_compatible(p.rotation_quaternion)
            p.rotation_quaternion = q
            p.location = r.transposed() @ (move * self.scale) if p.name == "hips" else (0, 0, 0)
            if key is not None:
                p.keyframe_insert("rotation_quaternion", frame=key)
                if p.name == "hips":
                    p.keyframe_insert("location", frame=key)

    def animate(self, name, keys):
        """keys: [(frame, pose)], or (length, function of 0..1) for a loop."""
        data = self.rig.animation_data_create()
        data.action = None
        for p in self.rig.pose.bones:
            p.rotation_quaternion = (1, 0, 0, 0)
        if isinstance(keys, tuple):
            n, make = keys
            step = max(1, n // 12)
            keys = [(f, make((f % n) / n)) for f in list(range(0, n, step)) + [n]]
        for frame, pose in keys:
            self.set_pose(pose, frame)
        action, slot = data.action, data.action_slot
        action.name = f"{self.name}_{name}"
        data.action = None
        track = data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.action_slot = slot
        track.mute = True
        self.tracks.append(name)

    def export(self, path):
        for t in self.rig.animation_data.nla_tracks:
            t.mute = False
        for o in bpy.context.view_layer.objects:
            o.select_set(o in (self.rig, self.skin))
        line = self.skin.modifiers["Outline"]
        outline = self.skin.data.materials.pop()
        self.skin.modifiers.remove(line)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, use_active_scene=True, export_yup=True,
                                  export_animations=True, export_animation_mode="NLA_TRACKS", export_vertex_color="ACTIVE",
                                  export_force_sampling=True, export_lights=False, export_cameras=False)
        self.skin.data.materials.append(outline)
        line = self.skin.modifiers.new("Outline", "SOLIDIFY")
        line.thickness, line.offset, line.use_flip_normals, line.material_offset, line.use_rim = 0.011 * self.scale, 1, True, 99, False
        for t in self.rig.animation_data.nla_tracks:
            t.mute = True


def human(hip=0.92, waist=1.04, chest=1.20, neck=1.47, head=1.54, top=1.90, shx=0.175, shz=1.41, elx=0.43, wrx=0.665, lx=0.095,
          knee=0.50, ankle=0.10, extra=None):
    b = {"hips": (V((0, 0, hip)), V((0, 0, waist)), None), "spine": (V((0, 0, waist)), V((0, 0, chest)), "hips"),
         "chest": (V((0, 0, chest)), V((0, 0, neck)), "spine"), "neck": (V((0, 0, neck)), V((0, 0, head)), "chest"),
         "head": (V((0, 0, head)), V((0, 0, top)), "neck")}
    for t, s in (("l", 1), ("r", -1)):
        b["arm_" + t] = (V((shx * s, 0, shz)), V((elx * s, 0, shz)), "chest")
        b["fore_" + t] = (V((elx * s, 0, shz)), V((wrx * s, 0, shz)), "arm_" + t)
        b["hand_" + t] = (V((wrx * s, 0, shz)), V(((wrx + (wrx - elx) * 0.5) * s, 0, shz)), "fore_" + t)
        b["thigh_" + t] = (V((lx * s, 0, hip)), V((lx * s, 0, knee)), "hips")
        b["shin_" + t] = (V((lx * s, 0, knee)), V((lx * s, 0, ankle)), "thigh_" + t)
        b["foot_" + t] = (V((lx * s, 0, ankle)), V((lx * s, -ankle * 1.6, ankle * 0.3)), "shin_" + t)
    b.update(extra or {})
    return b


def flip(pose):
    """The same pose seen in a mirror."""
    out = {}
    for k, p in pose.items():
        if k[-1] in "LR" and k[:-1] in ("arm", "hand", "leg", "fore"):
            out[k[:-1] + ("R" if k[-1] == "L" else "L")] = p
        elif k == "at":
            out[k] = (-p[0], p[1], p[2])
        elif k in ("cape", "tail"):
            out[k] = p
        else:
            out[k] = (p[0], -p[1], -p[2])
    return out
