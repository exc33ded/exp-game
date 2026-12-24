"""Semi-realistic characters: an MPFB human body dressed in clothes grown from its own surface.
Run inside a Blender that has the MPFB add-on. Faces -Y, character's left is +X."""
import bpy, bmesh, math, random, os
from mathutils import Vector as V, Matrix, noise
from bl_ext.blender_org.mpfb.services.humanservice import HumanService
from bl_ext.blender_org.mpfb.services.targetservice import TargetService
import bl_ext.blender_org.mpfb as mpfb
TARGETS = os.path.join(os.path.dirname(mpfb.__file__), "data", "targets")
R = math.radians
def lin(h): return [((c/12.92) if c <= .04045 else ((c+.055)/1.055)**2.4) for c in (int(h[i:i+2], 16)/255 for i in (1, 3, 5))]

def mat(name, hexcol, rough=.8, metal=0, bump=.25, scale=260, var=.18, glow=0, sheen=0, sss=0, stretch=(1, 1, 1)):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; col = lin(hexcol)
    b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L.new(tc.outputs["Object"], mp.inputs[0])
    big, fine = N.new("ShaderNodeTexNoise"), N.new("ShaderNodeTexNoise")
    for n, s, d in ((big, 7, 5), (fine, scale, 2)): n.inputs["Scale"].default_value = s; n.inputs["Detail"].default_value = d; L.new(mp.outputs[0], n.inputs["Vector"])
    r = N.new("ShaderNodeValToRGB"); L.new(big.outputs[0], r.inputs[0]); e = r.color_ramp.elements; e[0].position, e[1].position = .32, .68
    e[0].color = [c*(1-var) for c in col]+[1]; e[1].color = [min(1, c*(1+var)) for c in col]+[1]; L.new(r.outputs[0], b.inputs["Base Color"])
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .002; L.new(fine.outputs[0], bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"])
    if glow: b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = glow
    if sheen: b.inputs["Sheen Weight"].default_value = sheen
    if sss: b.inputs["Subsurface Weight"].default_value = sss; b.inputs["Subsurface Radius"].default_value = (.012, .005, .003); b.inputs["Subsurface Scale"].default_value = 1
    return m

def eye_mat(hexcol, glow=0):
    m = bpy.data.materials.new("eye"); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = .06
    tc = N.new("ShaderNodeAttribute"); tc.attribute_name = "ball"; s = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Vector"], s.inputs[0])
    r = N.new("ShaderNodeValToRGB"); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = -1, -.6; L.new(s.outputs[1], mr.inputs[0]); L.new(mr.outputs[0], r.inputs[0])
    c = lin(hexcol); e = r.color_ramp.elements; e[0].position, e[0].color = 0, (.004, .004, .006, 1); e[1].position, e[1].color = 1, (.80, .76, .72, 1)
    for p, k in ((.075, (.004, .004, .006)), (.10, [x*.55 for x in c]), (.27, [min(1, x*1.5) for x in c]), (.34, [x*.12 for x in c]), (.40, (.80, .76, .72))): x = e.new(p); x.color = (*k, 1)
    L.new(r.outputs[0], b.inputs["Base Color"])
    if glow: L.new(r.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = glow
    return m

class Person:
    def __init__(self, name, macro, targets=(), head=1.07, eye="#5a3a1e", skin="#a9714c", eye_glow=0, freckles=0):
        self.name, self.parts, self.dice = name, [], random.Random(name)
        m = TargetService.get_default_macro_info_dict(); m.update({k: v for k, v in macro.items() if k != "race"}); m["race"] = dict(zip(("asian", "caucasian", "african"), macro["race"]))
        b = HumanService.create_human(macro_detail_dict=m)
        for t, w in targets:
            for side in (("l-", "r-") if t.split("/")[1].startswith("*") else ("",)):
                f, n = t.split("/"); n = n.replace("*", side); TargetService.load_target(b, os.path.join(TARGETS, f, n+".target.gz"), weight=w)
        self.rig = HumanService.add_builtin_rig(b, "game_engine"); TargetService.bake_targets(b)
        self.base = b; self.bones = {x.name: (x.head_local.copy(), x.tail_local.copy()) for x in self.rig.data.bones}
        gi = {g.index: g.name for g in b.vertex_groups}; self.groups = [{gi[g.group]: g.weight for g in v.groups} for v in b.data.vertices]
        self.dom, self.t = [], []
        for v, g in zip(b.data.vertices, self.groups):
            w = {k: x for k, x in g.items() if k in self.bones}; d = max(w, key=w.get) if w else "pelvis"; h, t = self.bones[d]; self.dom.append(d); self.t.append((v.co-h).dot(t-h)/(t-h).length_squared)
        # a slightly larger head: the halfway point between realistic and drawn
        nk = self.bones["head"][0]; self.big = head
        for v, g in zip(b.data.vertices, self.groups): v.co = v.co.lerp(nk+(v.co-nk)*head, g.get("head", 0))
        self.eyes = []
        for s in "lr":
            pts = [v.co for v, g in zip(b.data.vertices, self.groups) if f"helper-{s}-eye" in g]; c = sum(pts, V())/len(pts); r = max((p-c).length for p in pts)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=24, radius=1, location=c, rotation=(0, 0, 0)); o = bpy.context.object; at = o.data.attributes.new("ball", "FLOAT_VECTOR", "POINT"); [setattr(at.data[i], "vector", v.co) for i, v in enumerate(o.data.vertices)]; o.data.transform(Matrix.Translation(c) @ Matrix.Scale(r*.985, 4)); o.location = (0, 0, 0); print("eye", round(r, 4), [round(x, 3) for x in c]); o.data.materials.append(eye_mat(eye, eye_glow)); self._shade(o); self.pin(o, "head"); self.eyes.append((c, r))
        self.face = (self.eyes[0][0]+self.eyes[1][0])/2; self.skin(skin, freckles)
        from mathutils.bvhtree import BVHTree
        vs = [v.co.copy() for v in b.data.vertices]
        tree = lambda ok: BVHTree.FromPolygons(vs, [tuple(q.vertices) for q in b.data.polygons if all(ok(self.groups[i], self.dom[i]) for i in q.vertices)])
        self.torso_tree = tree(lambda g, d: "helper-tights" in g and d.startswith(("pelvis", "spine", "clavicle", "thigh"))); self.arm_tree = tree(lambda g, d: "body" in g and d.startswith(("upperarm", "lowerarm", "hand"))); self.head_tree = tree(lambda g, d: "body" in g and d.startswith("head"))

    def _shade(self, o):
        for p in o.data.polygons: p.use_smooth = True
    def pin(self, o, bone):
        g = o.vertex_groups.new(name=bone); g.add(range(len(o.data.vertices)), 1, "REPLACE"); self._arm(o); return o
    def _arm(self, o):
        md = o.modifiers.new("Rig", "ARMATURE"); md.object = self.rig; self.parts.append(o)
        if o.location.length or tuple(o.scale) != (1, 1, 1):
            pass
        return o

    def cut(self, name, group, keep, offset, m, thick=.004, folds=.0, fold_scale=.09, smooth=0, sub=1, push=None):
        """Grow a garment from the body: keep faces whose corners pass keep(co, bone, t)."""
        b = self.base; bm = bmesh.new(); bm.from_mesh(b.data); bm.verts.ensure_lookup_table()
        ok = [group in g and keep(v.co, d, t) for v, g, d, t in zip(b.data.vertices, self.groups, self.dom, self.t)]
        bm.normal_update(); nor = [v.normal.copy() for v in bm.verts]
        for v in bm.verts:
            if ok[v.index]: v.co += nor[v.index]*(offset(v.co, self.dom[v.index], self.t[v.index]) if callable(offset) else offset) + (push(v.co) if push else V())
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not ok[v.index]], context="VERTS")
        for _ in range(smooth): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.clear(); me.materials.append(m)
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        for g in b.vertex_groups: o.vertex_groups.new(name=g.name)
        self._shade(o); self._arm(o)
        if sub: s = o.modifiers.new("Sub", "SUBSURF"); s.levels = s.render_levels = sub
        if folds:
            tx = bpy.data.textures.new(name, "CLOUDS"); tx.noise_scale = fold_scale; tx.noise_depth = 1; d = o.modifiers.new("Folds", "DISPLACE"); d.texture, d.strength, d.mid_level, d.texture_coords = tx, folds, .5, "LOCAL"
        if thick: s = o.modifiers.new("Thick", "SOLIDIFY"); s.thickness, s.offset = thick, 1
        return o

    def skin(self, hexcol, freckles):
        m = mat("skin_"+self.name, hexcol, .52, bump=.10, scale=420, var=.05, sss=.25); t = m.node_tree; N, L = t.nodes, t.links; b = next(n for n in N if n.type == "BSDF_PRINCIPLED")
        old = b.inputs["Base Color"].links[0].from_socket; tc = N.new("ShaderNodeTexCoord"); f = self.face; c = lin(hexcol)
        def spot(at, r, col, amt, sock):  # paint a soft patch: blush, lips shadow, stubble
            d = N.new("ShaderNodeVectorMath"); d.operation = "DISTANCE"; d.inputs[1].default_value = at; L.new(tc.outputs["Object"], d.inputs[0])
            mr = N.new("ShaderNodeMapRange"); mr.interpolation_type = "SMOOTHSTEP"; mr.inputs[1].default_value, mr.inputs[2].default_value, mr.inputs[3].default_value, mr.inputs[4].default_value = 0, r, amt, 0; L.new(d.outputs["Value"], mr.inputs[0])
            x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; L.new(mr.outputs[0], x.inputs[0]); L.new(sock, x.inputs[6]); x.inputs[7].default_value = (*col, 1); return x.outputs[2]
        red = [min(1, c[0]*1.15), c[1]*.55, c[2]*.5]
        for s in (1, -1): old = spot(f+V((.036*s, -.018, -.040)), .036, red, .55, old)
        old = spot(f+V((0, -.045, -.042)), .022, red, .5, old)
        L.new(old, b.inputs["Base Color"])
        self.base.data.materials.append(m); lips = mat("lips_"+self.name, "#%02x%02x%02x" % tuple(int(int(hexcol[i:i+2], 16)*k) for i, k in ((1, .90), (3, .76), (5, .78))), .58, bump=.05, var=.05, sss=.2); self.base.data.materials.append(lips)
        for p in self.base.data.polygons:
            p.use_smooth = True
            if all("lips" in self.groups[v] for v in p.vertices): p.material_index = 1

    def show(self, keep):
        """Leave only the skin that clothes don't cover."""
        g = self.base.vertex_groups.new(name="shown"); g.add([i for i, (v, w, d, t) in enumerate(zip(self.base.data.vertices, self.groups, self.dom, self.t)) if "body" in w and keep(v.co, d, t)], 1, "REPLACE")
        for m in list(self.base.modifiers):
            if m.type == "MASK": self.base.modifiers.remove(m)
        k = self.base.modifiers.new("Shown", "MASK"); k.vertex_group = "shown"; s = self.base.modifiers.new("Sub", "SUBSURF"); s.levels = s.render_levels = 1; self.parts.append(self.base)

    def tube(self, name, pts, radii, m, bone, flat=1.0, sides=8, bm=None, up=V((0, 0, 1))):
        own = bm is None; bm = bm or bmesh.new(); prev = None
        for i, p in enumerate(pts):
            d = (V(pts[min(i+1, len(pts)-1)])-V(pts[max(i-1, 0)])).normalized(); a = d.cross(up); a = (a if a.length > .05 else d.cross(V((1, 0, 0)))).normalized(); c = d.cross(a)
            ring = [bm.verts.new(V(p)+a*math.cos(math.tau*k/sides)*radii[i]+c*math.sin(math.tau*k/sides)*radii[i]*flat) for k in range(sides)]
            if prev:
                for k in range(sides): bm.faces.new((prev[k], prev[(k+1) % sides], ring[(k+1) % sides], ring[k])).smooth = True
            else: bm.faces.new(ring[::-1])
            prev = ring
        bm.faces.new(prev)
        if own: return self.mesh(name, bm, m, bone)
    def mesh(self, name, bm, m, bone):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); self.pin(o, bone); return o

    def surface(self, p, out=.012, part="torso"):
        """Nearest point on the body, pushed outward. Used to lay straps and buttons."""
        p = V(p); own = self.arm_tree if part == "arm" else self.head_tree if part == "head" else self.torso_tree; co = None
        if abs(p.y) >= .39: co, n, i, d = own.ray_cast(V((p.x, math.copysign(1.5, p.y), p.z)), V((0, -math.copysign(1, p.y), 0)))
        if co is None: co, n, i, d = own.find_nearest(p)
        return co+n*out
    def torso_ring(self, z, out, steps=28):
        """An outline of the clothed torso at one height."""
        c = V((0, self.surface((0, .5, z), 0).y*.5+self.surface((0, -.5, z), 0).y*.5, z)); rad = []
        for i in range(steps):
            a = math.tau*i/steps; d = V((math.cos(a), math.sin(a), 0)); co, n, _, _ = self.torso_tree.ray_cast(c+d*1.2, -d); rad.append((co-c).length)
        for _ in range(2): rad = [max(rad[i], (rad[i-1]+rad[(i+1) % steps])/2) for i in range(steps)]
        return [c+V((math.cos(math.tau*i/steps), math.sin(math.tau*i/steps), 0))*(rad[i % steps]+out) for i in range(steps+1)]
    def band(self, name, z, out, h, m, bone, thick=.006, dip=0):
        pts = self.torso_ring(z, out); bm = bmesh.new(); prev = None
        for p in pts[:-1]+[pts[0]]:
            n = V((p.x, p.y-pts[0].y, 0)).normalized(); off = V((0, 0, dip*(-1 if p.y < 0 else 1)*abs(n.y))); q = [bm.verts.new(p+off+V((0, 0, k*h/2))+n*j*thick) for k, j in ((-1, 0), (1, 0), (1, 1), (-1, 1))]
            if prev:
                for k in range(4): bm.faces.new((prev[k], prev[(k+1) % 4], q[(k+1) % 4], q[k])).smooth = True
            prev = q
        return self.mesh(name, bm, m, bone)
    def box(self, name, at, size, m, bone, rot=(0, 0, 0), bevel=.003):
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.name = name; o.data.transform(Matrix.Translation(V(at)) @ Matrix.Rotation(R(rot[2]), 4, "Z") @ Matrix.Rotation(R(rot[1]), 4, "Y") @ Matrix.Rotation(R(rot[0]), 4, "X") @ Matrix.Diagonal((*size, 1))); o.data.materials.append(m)
        b = o.modifiers.new("Bevel", "BEVEL"); b.width, b.segments = bevel, 2; return self.pin(o, bone)

    def hair(self, m, length, flow, count=420, width=.011, cap=.011, keep=lambda q: True, lift=.35, curl=.0, brows=True):
        """Sculpted clumps rooted on the scalp. flow(q) gives a direction, length(q) metres; q is relative to the eyes."""
        f = self.face; scalp = [(v.co.copy(), v.normal.copy()) for v, g in zip(self.base.data.vertices, self.groups) if "scalp" in g and keep(v.co-f)]
        self.cut("cap", "scalp", lambda c, d, t: keep(c-f), cap, m, 0, .004, .03)
        bm = bmesh.new(); mid = f+V((0, .085, .035))
        for _ in range(count):
            p, n = self.dice.choice(scalp); q = p-f; d = V(flow(q)).normalized(); L = length(q)*self.dice.uniform(.75, 1.2); w = width*self.dice.uniform(.7, 1.3); a = self.dice.uniform(-1, 1); pts, cur, x = [], p-n*.003, (n*lift+d).normalized()
            for i in range(7):
                pts.append(cur.copy()); x = (x*.62+d*.38+V((a*curl, 0, abs(a)*-curl*.3))*(1 if i % 4 < 2 else -1)+V((0, 0, -.06*i*min(1, L*6)))).normalized(); cur = cur+x*L/6
                o = cur-mid; k = V((o.x/.083, o.y/.104, o.z/.112)); 
                if k.length < self.big*1.02 and k.length > 0: cur = mid+o*(self.big*1.02/k.length)
            self.tube("", pts, [w*z for z in (.12, .80, 1, .92, .72, .40, .02)], None, None, .45, 5, bm, (pts[3]-mid).normalized())
        self.mesh("hair", bm, m, "head")
        if brows:
            bm = bmesh.new()
            for s, (c, r) in zip((1, -1), self.eyes):
                for i in range(26):
                    t = i/25; x = c.x+s*(-.018+.041*t); z = c.z+r*.95+.0045+.0075*math.sin(t*2.2)
                    ok, co, n, _ = self.base.closest_point_on_mesh(V((x, c.y-.06, z)))
                    self.tube("", [co+n*.0002+V((0, 0, -.003)), co+n*.0022, co+n*.0008+V((s*.0085, 0, .003-.004*t))], [.0014, .0019*(1-.35*t), .0003], None, None, .6, 5, bm, n)
            self.mesh("brows", bm, m, "head")
        bm = bmesh.new()  # upper lash line gives the eyes a drawn edge
        for s, (c, r) in zip((1, -1), self.eyes):
            pts = []
            for i in range(9):
                u = -1+i/4; pts.append(c+V((s*u*r*.93, -r*math.sqrt(max(.05, 1-u*u*.72))*.98-.0008, r*(.44*(1-u*u)+.05*u))))
            self.tube("", pts, [.0004, .0008, .0011, .0013, .0014, .0015, .0015, .0013, .0004], None, None, 1, 5, bm)
        self.mesh("lashes", bm, mat("lash", "#120c0c", .7, bump=0), "head")

    def turn(self, bone, *xyz):
        """Rotate a bone in the character's own axes: X forward tilt, Y roll, Z turn (degrees)."""
        p = self.rig.pose.bones[bone]; p.rotation_mode = "QUATERNION"; r = p.bone.matrix_local.to_3x3(); w = Matrix.Rotation(R(xyz[2]), 3, "Z") @ Matrix.Rotation(R(xyz[1]), 3, "Y") @ Matrix.Rotation(R(xyz[0]), 3, "X")
        p.rotation_quaternion = (r.transposed() @ w @ r).to_quaternion() @ p.rotation_quaternion
    def palm(self, s):
        h, i, p = self.bones["hand_"+s][0], self.bones["index_01_"+s][0], self.bones["pinky_01_"+s][0]; along = ((i+p)/2-h).normalized(); across = (i-p); across = (across-along*across.dot(along)).normalized(); n = along.cross(across)
        curl = sum((self.bones[f"{f}_03_{s}"][1]-self.bones[f"{f}_01_{s}"][0] for f in ("index", "middle", "ring", "pinky")), V()); return along, across, n if curl.dot(n) > 0 else -n
    def fist(self, s, amount=1):
        along, across, palm = self.palm(s); ax = along.cross(palm)
        for f in ("index", "middle", "ring", "pinky"):
            for i in (1, 2, 3):
                q = self.rig.pose.bones[f"{f}_0{i}_{s}"]; q.rotation_mode = "QUATERNION"; r = q.bone.matrix_local.to_3x3(); q.rotation_quaternion = (r.transposed() @ Matrix.Rotation(R((50, 72, 42)[i-1]*amount), 3, ax) @ r).to_quaternion()
        for i, a in ((1, 22), (2, 26), (3, 34)):
            q = self.rig.pose.bones[f"thumb_0{i}_{s}"]; q.rotation_mode = "QUATERNION"; r = q.bone.matrix_local.to_3x3(); q.rotation_quaternion = (r.transposed() @ Matrix.Rotation(R(a*amount), 3, ax*.6-across*.0+along*.0) @ Matrix.Rotation(R(-a*.5*amount), 3, palm) @ r).to_quaternion()
    def grip(self, s):
        along, across, palm = self.palm(s); i, p = self.bones["index_01_"+s][0], self.bones["pinky_01_"+s][0]; return (i+p)/2+palm*.031+along*.006, across, palm
    def limb_ring(self, bone, t, out, r, m, name="cuff", flat=1.4):
        h, e = self.bones[bone]; c = h.lerp(e, t); ax = (e-h).normalized(); u = ax.orthogonal().normalized(); w = ax.cross(u); near = [v.co for v, g, d, k in zip(self.base.data.vertices, self.groups, self.dom, self.t) if "helper-tights" in g and d == bone and abs(k-t) < .05]
        c = sum(near, V())/len(near); pts = []
        for i in range(25): a = math.tau*i/24; d = u*math.cos(a)+w*math.sin(a); pts.append(c+d*(max((v-c).dot(d) for v in near)+out))
        self.tube(name, pts, [r]*25, m, bone, flat, 8, None, ax)
    def blade(self, s, length, width, steel, wrap, metal, curve=0, guard=.05, handle=.13, tip=.25, thick=.0035):
        c, d, palm = self.grip(s); bone = "hand_"+s; e = d.cross(palm).normalized()
        self.tube("handle", [c-d*handle*.5, c, c+d*handle*.5], [.0125, .0145, .0125], wrap, bone); self.tube("pommel", [c-d*(handle*.5+.018), c-d*(handle*.5+.006), c-d*handle*.5], [.009, .019, .012], metal, bone)
        g = c+d*(handle*.5+.004); self.tube("guard", [g-e*guard-d*.01, g-e*guard*.4, g, g+e*guard*.4, g+e*guard+d*.012], [.004, .008, .012, .008, .004], metal, bone, .8, 8, None, d)
        bm = bmesh.new(); prev = None; n = 12
        for i in range(n+1):
            t = i/n; w = width*(1-.1*t)*(1 if t < .8 else 1-(1-tip)*((t-.8)/.2)**1.6); p = g+d*length*t+e*curve*t*t; q = [bm.verts.new(p+x) for x in (-e*w, palm*thick*(1-.5*t), e*w, -palm*thick*(1-.5*t))]
            if prev:
                for k in range(4): bm.faces.new((prev[k], prev[(k+1) % 4], q[(k+1) % 4], q[k]))
            else: bm.faces.new(q)
            prev = q
        bm.faces.new(prev); self.mesh("blade", bm, steel, bone)

def common():
    return dict(steel=mat("steel", "#aeb9c2", .24, .95, .12, 90, .12), brass=mat("brass", "#b98a3c", .34, .95, .18, 60, .25), leather=mat("leather", "#6b3f22", .55, 0, .5, 150, .28), dark=mat("dark leather", "#2e2019", .55, 0, .5, 150, .25), rope=mat("rope", "#b8935a", .9, 0, 1, 320, .25), iron=mat("iron", "#3c4248", .5, .8, .5, 70, .3))
ARM = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"); LEG = ("thigh", "calf", "foot", "ball")

def boots(p, m, sole, top=.42, offset=.010, cuff=None):
    for s in "lr": p.limb_ring("calf_"+s, top+.03, offset+.017, .008, cuff or m, "boot cuff", 1.9)
    leg = lambda c, d, t: d.startswith(("foot", "ball")) or (d.startswith("calf") and t > top)
    p.cut("boots", "helper-tights", leg, lambda c, d, t: offset+(.004 if d.startswith(("foot", "ball")) else .012*max(0, 1-max(0, t-top)*2.2)), m, .005, .007, .05, 6)
    for s in "lr":
        a, b = p.bones["foot_"+s][0], p.bones["ball_"+s][1]; bm = bmesh.new(); prev = None; f = (b-a); f.z = 0; f.normalize(); side = V((f.y, -f.x, 0)); L = ((b-a).xy).length
        z0 = min(v.co.z for v in p.base.data.vertices if True and v.co.z > -.2) if False else 0
        for t, w in ((-.42, .026), (-.38, .040), (-.1, .046), (.3, .047), (.7, .057), (.98, .054), (1.16, .038), (1.22, .020)):
            c = V((a.x, a.y, 0))+f*L*t; q = [bm.verts.new(c+side*x*w+V((0, 0, z))) for x, z in ((-1, -.020), (1, -.020), (1, .010), (-1, .010))]
            if prev:
                for k in range(4): bm.faces.new((prev[k], prev[(k+1) % 4], q[(k+1) % 4], q[k]))
            else: bm.faces.new(q)
            prev = q
        bm.faces.new(prev); o = p.mesh("sole", bm, sole, "foot_"+s); v = o.modifiers.new("Bevel", "BEVEL"); v.width = .004

KIT = dict(gender=.42, age=.40, muscle=.60, weight=.42, height=.52, proportions=.80, race=(.45, .30, .25), cupsize=.1)
KIT_FACE = (("eyes/*eye-scale-incr", .75), ("eyes/*eye-height2-incr", .35), ("chin/chin-width-decr", .25), ("nose/nose-scale-horiz-decr", .25), ("mouth/mouth-corner-puller" if False else "mouth/mouth-scale-horiz-decr", .05), ("cheek/*cheek-bones-incr", .35))

def kit(look="runner"):
    p = Person("kit_"+look, KIT, KIT_FACE, skin="#a8704a", eye={"glint": "#e0a030"}.get(look, "#6b4423"), eye_glow=.35 if look == "glint" else 0); K = common(); hz = p.bones["pelvis"][0].z; nz = p.bones["neck_01"][0].z; B = p.bones
    tors = lambda d: d.startswith(("pelvis", "spine", "clavicle")); arm = lambda d: d.startswith(("upperarm", "lowerarm"))
    H, F = p.face, V((0, 0, 0))
    if look == "runner":
        coat, trim, cloth, red = mat("oilskin", "#cf9320", .8, 0, .55, 210, .20), mat("oilskin trim", "#7d5a1e", .8, 0, .4, 150, .2), mat("canvas trousers", "#2b3a55", .92, 0, .7, 520, .16, sheen=.2), mat("wool scarf", "#c23f2c", .97, 0, 1, 300, .2, sheen=.4)
        p.cut("shirt", "helper-tights", lambda c, d, t: tors(d) and c.z > hz, .003, mat("linen", "#d9ccb0", .95, 0, .7, 520, .1), .002, .004)
        p.cut("trousers", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .50), .010, cloth, .003, .016, .07, 2)
        boots(p, K["leather"], K["dark"])
        p.cut("coat", "helper-tights", lambda c, d, t: (tors(d) and c.z > hz-.02 and c.z < nz+.012) or d.startswith("upperarm") or (d.startswith("lowerarm") and t < .80), lambda c, d, t: .017+(.004 if d.startswith("lowerarm") else 0), coat, .005, .030, .045, 3)
        p.cut("cuffs", "helper-tights", lambda c, d, t: d.startswith("lowerarm") and .60 < t < .86, .026, trim, .005, .006, .05, 1)
        # a sailor's short cape over the shoulders, and the collar that lies on it
        p.cut("cape", "helper-tights", lambda c, d, t: (tors(d) and nz-(.19 if c.y > 0 else .13) < c.z < nz+.006) or (d.startswith("upperarm") and t < .20), .028, coat, .005, .008, .10, 6)
        p.cut("collar", "helper-tights", lambda c, d, t: tors(d) and nz-.062 < c.z < nz+.012 and abs(c.x) < .135, .040, trim, .005, 0, .1, 6)
        p.cut("coat skirt", "helper-skirt", lambda c, d, t: hz-.17 < c.z < hz+.075, lambda c, d, t: .020+max(0, hz-c.z)*.12, coat, .005, .022, .08, 2)
        p.cut("hem", "helper-skirt", lambda c, d, t: hz-.17 < c.z < hz-.125, lambda c, d, t: .027+max(0, hz-c.z)*.12, trim, .005, .022, .08, 1)
        for i in range(4): q = p.surface((.008, -.3, hz+.10+i*.075), .030); p.tube("button", [q+V((0, .004, 0)), q, q-V((0, .003, 0))], [.010, .010, .006], K["brass"], "spine_02", up=V((1, 0, 0)))
        pts = [p.surface(( .008, -.3, hz+.03+i*.05), .0265) for i in range(8)]; p.tube("placket", pts, [.004]*8, trim, "spine_02", .6)
    elif look == "diver":
        suit, pad, red = mat("diving suit", "#3d6663", .72, 0, .5, 300, .22), mat("suit patch", "#4a3524", .7, 0, .6, 160, .3), mat("wool scarf", "#c23f2c", .97, 0, 1, 300, .2, sheen=.4)
        p.cut("trousers", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .50), .013, suit, .003, .020, .07, 2); boots(p, K["leather"], K["dark"], .36, .013)
        p.cut("suit", "helper-tights", lambda c, d, t: (tors(d) and c.z > hz-.04 and c.z < nz+.012) or d.startswith("upperarm") or (d.startswith("lowerarm") and t < .9), .015, suit, .004, .022, .07, 3)
        p.cut("knees", "helper-tights", lambda c, d, t: ((d.startswith("thigh") and t > .82) or (d.startswith("calf") and t < .16)) and c.y < p.bones["calf_l"][0].y+.01, .024, pad, .004, .006, .05, 1)
        p.cut("vest", "helper-tights", lambda c, d, t: tors(d) and hz+.05 < c.z < nz-.115 and not d.startswith("clav"), .025, K["leather"], .005, .006, .06, 3)
        p.cut("gauntlets", "helper-tights", lambda c, d, t: d.startswith("lowerarm") and .45 < t < .95, .024, K["dark"], .005, .006, .05, 1)
        p.cut("collar", "helper-tights", lambda c, d, t: tors(d) and nz-.105 < c.z < nz+.03 and abs(c.x) < .17, lambda c, d, t: .036, K["brass"], .006, 0, 1, 10)
        R0 = V((0, B["neck_01"][0].y-.004, nz+.012)); ring = [R0+V((math.cos(a)*.088, math.sin(a)*.090-.01, -.018*math.sin(a)*-1)) for a in [math.tau*i/32 for i in range(33)]]; p.tube("neck ring", ring, [.013]*33, K["brass"], "spine_03", 1.3)
        for s, (c, r) in zip((1, -1), p.eyes):
            at = p.surface((s*.0335, -.4, H.z+.070), .030, "head"); n = V((s*.22, -1, .42)).normalized(); p.tube("goggle", [at-n*.012, at+n*.004, at+n*.018, at+n*.020], [.026, .028, .028, .024], K["brass"], "head", 1, 20); p.tube("lens", [at+n*.0205, at+n*.024], [.023, .020], mat("lens", "#6fb6ae", .05, .3, 0, 50, .05), "head", 1, 20)
        st = [H+V((math.cos(a)*.092*p.big, .085+math.sin(a)*.112*p.big, .055-.012*math.sin(a))) for a in [math.tau*i/32 for i in range(33)]]; p.tube("goggle strap", st, [.013]*33, K["dark"], "head", .35, 6)
        p.cut("coat skirt", "helper-skirt", lambda c, d, t: hz-.11 < c.z < hz+.07, .014, K["leather"], .005, .012, .08, 2)
        tk = p.surface((0, .4, hz+.30), .085); p.tube("air tank", [tk+V((0, 0, z)) for z in (-.17, -.155, -.12, .12, .155, .165)], [.022, .046, .055, .055, .046, .020], K["brass"], "spine_02", 1, 20)
    else:
        coat, pale = mat("long coat", "#243f70", .88, 0, .6, 480, .20, sheen=.3), mat("wrap cloth", "#cfc4ae", .95, 0, .9, 420, .12); red = mat("sash", "#bd4531", .92, 0, .8, 400, .2, sheen=.3); glint = mat("glint", "#ffc266", .4, 0, 0, 50, .05, glow=2.2)
        p.cut("trousers", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .46), .010, mat("dark trousers", "#1c2740", .92, 0, .7, 520, .16), .003, .016, .07, 2); boots(p, pale, K["dark"], .34)
        p.cut("coat", "helper-tights", lambda c, d, t: (tors(d) and c.z > hz-.02 and c.z < nz+.010) or (d.startswith("upperarm") and t < .62), .016, coat, .005, .018, .065, 3)
        p.cut("long skirt", "helper-skirt", lambda c, d, t: hz-.37 < c.z < hz+.075 and not (c.y < 0 and abs(c.x) < .035 and c.z < hz-.04), lambda c, d, t: .020+max(0, hz-c.z)*.14, coat, .005, .032, .09, 2)
        p.cut("glint hem", "helper-skirt", lambda c, d, t: hz-.37 < c.z < hz-.345 and not (c.y < 0 and abs(c.x) < .035), lambda c, d, t: .023+max(0, hz-c.z)*.14, glint, .004, .032, .09, 0)
        p.band("sash", hz+.075, .024, .085, red, "spine_01", .010, .006)
        for bone, seed in (("upperarm_l", 1), ("lowerarm_l", 2), ("lowerarm_l", 5), ("hand_l", 3), ("lowerarm_l", 8)):  # light running under the skin
            h, t = B[bone]; d = random.Random(seed); s0 = .65 if "upper" in bone else .02; pts = []
            for i in range(7): q = h.lerp(t, s0+(.98-s0)*i/6)+V((d.uniform(-.02, .02), -.2 if seed != 5 else 0, .15 if seed == 5 else d.uniform(-.02, .02))); pts.append(p.surface(q, .0008, "arm"))
            p.tube("vein", pts, [.0004, .0016, .0021, .0018, .0021, .0014, .0003], glint, bone, .7, 6)
        a = p.surface((.045, -.4, nz-.01), .0205); p.tube("chest mark", [p.surface((.02+.02*math.sin(i*2.1), -.4, nz-.05-i*.026), .0265) for i in range(6)], [.0005, .003, .0035, .003, .0025, .0004], glint, "spine_03", .6)
    p.show(lambda c, d, t: d == "head" or d.startswith("neck") or c.z > nz-.05 and abs(c.x) < .09 or d.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")) or (d.startswith("lowerarm") and (t > .7 or look == "glint")) or (look == "glint" and d.startswith("upperarm") and t > .5))
    # hair
    if look == "glint": p.hair(mat("pale hair", "#cfdadb", .60, 0, .8, 240, .14, stretch=(1, 1, .12)), lambda q: .20 if q.y > .06 else .15, lambda q: ((1 if q.x > -.018 else -1)*(.62 if q.z > .06 else .18), .55 if q.y > .02 else .22, -.55 if q.z > .08 else -1.2), 820, .0085, lift=.22, curl=.10)
    else: p.hair(mat("hair "+look, "#241b17" if look == "runner" else "#4b2c19", .62, 0, .8, 240, .25, stretch=(1, 1, .12)), lambda q: .080 if q.y > .10 else .070 if q.z > .06 else .050, lambda q: (.85+q.x*2, -.30 if q.y < .05 else .75, .16 if q.y < .05 else .02) if q.z > .06 else (q.x*3, .75, -.75), 900, .0084, lift=.26, curl=.12)
    if look != "diver":  # neck cloth, wound twice
        c0 = V((0, B["neck_01"][0].y, nz+.018))
        for k in range(3 if look == "runner" else 2):
            ring = [c0+V((math.cos(a)*(.078+.010*k), math.sin(a)*(.082+.010*k)-.006, .022-.024*k+.010*math.sin(a*2+k)+.012*math.sin(a))) for a in [math.tau*i/28 for i in range(29)]]
            p.tube("scarf", ring, [.020+.004*math.sin(i*1.7+k) for i in range(29)], red if look == "runner" else mat("dark wrap", "#17233c", .95, 0, .9, 400, .2), "spine_03", 1.15, 10)
        if look == "runner":
            for x, l in ((-.02, .34), (.035, .27)): q = [p.surface((x+.02*math.sin(i), .4, nz-.02-l*i/6), .046+.004*i) for i in range(7)]; p.tube("scarf tail", q, [.030, .034, .036, .038, .040, .040, .036], red, "spine_03", .22, 8)
    # belt, pouch, rope and hook
    p.band("belt", hz+.075 if look != "glint" else hz+.030, .021 if look == "runner" else .027, .032, K["dark"], "spine_01" if look != "glint" else "pelvis", .006, .004); f = p.surface((0, -.4, hz+.072 if look != "glint" else hz+.03), .040); p.box("buckle", f, (.044, .008, .040), K["brass"], "spine_01" if look != "glint" else "pelvis", bevel=.004)
    q = p.surface((.3, 0, hz-.005), .050); p.box("pouch", q, (.045, .085, .090), K["leather"], "pelvis", (0, -8, 0), .012); p.box("pouch flap", q+V((.003, 0, .028)), (.052, .092, .040), K["dark"], "pelvis", (0, -8, 0), .010)
    if look == "runner":  # rope over one shoulder
        for k in range(3):
            loop = []
            for i in range(37):
                a = math.tau*i/36; u, w = math.cos(a), math.sin(a); z = (nz+hz+.07)/2+w*(.235+.006*k); x = u*.10+w*-.085; y = -.4*math.copysign(1, u) if abs(u) > .05 else 0; s = p.surface((x*1.0, (-.4 if u > 0 else .4), z), .030+.010*k); loop.append(s)
            for _ in range(3): loop = [(loop[(i-1) % 36]+loop[i % 36]*2+loop[(i+1) % 36])/4 for i in range(37)]
            p.tube("rope", loop, [.0078]*37, K["rope"], "spine_02", 1, 8)
    q = p.surface((-.3, .02, hz+.03), .052)
    p.tube("hook shank", [q, q-V((0, 0, .11))], [.007, .007], K["iron"], "pelvis")
    for a in (0, 120, 240): d = V((math.cos(R(a)), math.sin(R(a)), 0)); e = q-V((0, 0, .11)); p.tube("prong", [e, e+d*.030-V((0, 0, .018)), e+d*.055+V((0, 0, .004)), e+d*.058+V((0, 0, .032))], [.007, .0065, .005, .001], K["iron"], "pelvis")
    p.blade("r", .44, .019, K["steel"], K["dark"], K["brass"], curve=.035, guard=.045); return p

def stand(p):
    """Relaxed, weapon low and out to the side so it never crosses the face."""
    p.turn("upperarm_l", 6, 24, 0); p.turn("lowerarm_l", -14, 6, 0); p.turn("upperarm_r", 4, -16, 0); p.turn("lowerarm_r", -12, 0, 0); p.turn("hand_r", 52, 0, -72); p.fist("r"); p.fist("l", .35)
    p.turn("spine_02", 1, 0, 5); p.turn("head", 0, 0, -8); p.turn("thigh_l", -4, 0, 3); p.turn("thigh_r", 5, 0, -3)
def run(p):
    p.turn("pelvis", 10, 0, 0); p.turn("spine_02", 6, 0, 10); p.turn("head", -12, 0, -6); p.turn("thigh_l", -58, 0, 0); p.turn("calf_l", 62, 0, 0); p.turn("thigh_r", 28, 0, 0); p.turn("calf_r", 58, 0, 0); p.turn("foot_r", 30, 0, 0)
    p.turn("upperarm_l", 38, 26, 0); p.turn("lowerarm_l", -70, 0, 0); p.turn("upperarm_r", -34, -20, 0); p.turn("lowerarm_r", -50, 0, 0); p.turn("hand_r", 30, 0, -20); p.fist("r"); p.fist("l", .8)
def pose_bastian(p):
    p.turn("upperarm_l", 4, 14, 0); p.turn("lowerarm_l", -14, 6, 0); p.turn("upperarm_r", -8, 2, 0); p.turn("lowerarm_r", -98, 0, -24); p.fist("r"); p.fist("l", .5); p.turn("head", 0, 0, -8); p.turn("spine_02", 0, 0, 6); p.turn("thigh_l", -4, 0, 4); p.turn("thigh_r", 5, 0, -6)

def bastian():
    p = Person("bastian", dict(gender=1, age=.62, muscle=.92, weight=.68, height=.80, proportions=.55, race=(.05, .05, .90)), (("eyes/*eye-scale-incr", .45), ("chin/chin-width-incr", .5), ("chin/chin-prominent-incr", .3)), 1.03, "#3a2414", "#5b3724"); K = common(); hz, nz = p.bones["pelvis"][0].z, p.bones["neck_01"][0].z
    tors = lambda d: d.startswith(("pelvis", "spine", "clavicle")); canvas, rust, linen = mat("slate canvas", "#3f4c57", .95, 0, .8, 460, .2), mat("rust apron", "#8a4524", .85, 0, .7, 220, .28), mat("linen", "#c9bb9c", .95, 0, .8, 460, .12)
    p.cut("trousers", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .50), .014, canvas, .003, .026, .08, 3); boots(p, K["dark"], K["dark"], .40, .013, K["leather"])
    p.cut("shirt", "helper-tights", lambda c, d, t: (tors(d) and hz-.03 < c.z < nz-.01) or (d.startswith("upperarm") and t < .80), .013, linen, .004, .034, .055, 3)
    for s in "lr": p.limb_ring("upperarm_"+s, .80, .016, .014, linen, "rolled sleeve", 1.5); p.cut("bracer", "helper-tights", lambda c, d, t, s=s: d == "lowerarm_"+s and .35 < t < .92, .010, K["leather"], .005, .004, .05, 1)
    p.cut("vest", "helper-tights", lambda c, d, t: tors(d) and hz < c.z < nz-.05 and abs(c.x) < .19, .025, rust, .006, .012, .07, 4); p.cut("apron", "helper-skirt", lambda c, d, t: hz-.30 < c.z < hz+.08 and (c.y < -.02 or c.z > hz-.10), lambda c, d, t: .024+max(0, hz-c.z)*.08, rust, .006, .030, .09, 2)
    p.band("belt", hz+.075, .036, .060, K["dark"], "spine_01", .008); p.box("buckle", p.surface((0, -.5, hz+.075), .050), (.062, .010, .055), K["brass"], "spine_01")
    p.cut("shoulder plate", "helper-tights", lambda c, d, t: (d == "upperarm_r" and t < .42) or (d == "clavicle_r" and t > .55), .034, K["iron"], .008, 0, 1, 6); p.limb_ring("upperarm_r", .42, .036, .008, K["brass"], "plate rim")
    p.show(lambda c, d, t: d == "head" or d.startswith("neck") or c.z > nz-.09 and abs(c.x) < .12 or d.startswith(ARM)); blk = mat("hair bastian", "#17110e", .8, 0, 1, 420, .2)
    p.hair(blk, lambda q: .014, lambda q: (0, .2, .2), 260, .006, .007, lift=1.2)
    bm = bmesh.new(); f = p.face  # full beard
    for i in range(620):
        a = p.dice.uniform(-1, 1); u = p.dice.random(); x = a*.060; z = f.z-.080-.040*u+abs(a)**2*.050; c = p.surface((x, -.4, z), 0, "head")
        if abs(x) < .033 and z > f.z-.090: continue
        n = V((c.x*.6, -1+abs(a), -.35)).normalized(); p.tube("", [c-n*.002, c+n*.008+V((0, 0, -.006)), c+n*.012+V((-c.x*.08, 0, -.024)), c+n*.008+V((-c.x*.16, 0, -.040))], [.003, .0062, .0052, .0004], None, None, .6, 5, bm)
    p.mesh("beard", bm, blk, "head")
    c, d, palm = p.grip("r"); e = d.cross(palm).normalized(); bone = "hand_r"  # anchor fluke bolted to a mast end
    p.tube("haft", [c-d*.42, c, c+d*.75], [.017, .018, .021], mat("mast wood", "#5a3c24", .8, 0, .9, 90, .3, stretch=(1, 1, .1)), bone); p.tube("socket", [c+d*.48, c+d*.52, c+d*.95, c+d*1.0], [.026, .034, .034, .022], K["iron"], bone)
    for k in (.54, .64, .74): p.tube("binding", [c+d*(k-.025), c+d*k, c+d*(k+.025)], [.036, .040, .036], K["rope"], bone)
    for s in (1, -1): p.tube("fluke", [c+d*.93, c+d*.95+e*s*.13, c+d*.86+e*s*.27, c+d*.70+e*s*.36, c+d*.62+e*s*.37], [.034, .038, .034, .045, .001], K["iron"], bone, .5, 6, None, palm)
    return p

def sabela():
    p = Person("sabela", dict(gender=0, age=.50, muscle=.60, weight=.40, height=.60, proportions=.85, cupsize=.4, race=(.10, .85, .05)), (("eyes/*eye-scale-incr", .65), ("cheek/*cheek-bones-incr", .6), ("chin/chin-width-decr", .4)), 1.06, "#3f6b48", "#c48a66"); K = common(); hz, nz = p.bones["pelvis"][0].z, p.bones["neck_01"][0].z
    tors = lambda d: d.startswith(("pelvis", "spine", "clavicle")); plum, black, teal = mat("plum leather", "#57253d", .60, 0, .6, 160, .25), mat("black cloth", "#23232b", .9, 0, .7, 480, .2), mat("teal shawl", "#2a6f72", .95, 0, .9, 360, .22, sheen=.3)
    p.cut("trousers", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .32), .007, black, .003, .012, .06, 2); boots(p, K["dark"], K["dark"], .20, .009, plum)
    p.cut("shirt", "helper-tights", lambda c, d, t: (tors(d) and hz < c.z < nz-.02) or (d.startswith("upperarm") and t < .42), .008, black, .003, .016, .05, 2)
    p.cut("jacket", "helper-tights", lambda c, d, t: tors(d) and hz-.01 < c.z < nz-.075 and abs(c.x) < .150, .017, plum, .005, .010, .06, 4); p.cut("tails", "helper-skirt", lambda c, d, t: hz-.20 < c.z < hz+.07 and not (c.y < -.0 and abs(c.x) < .07), lambda c, d, t: .017+max(0, hz-c.z)*.10, plum, .005, .024, .08, 2)
    for s in "lr": p.cut("glove", "helper-tights", lambda c, d, t, s=s: d == "lowerarm_"+s and .30 < t < .95, .009, K["dark"], .004, .004, .05, 1); p.limb_ring("lowerarm_"+s, .32, .012, .006, plum)
    p.band("belt", hz+.075, .026, .030, K["leather"], "spine_01", .006); p.band("hip belt", hz+.005, .036, .026, K["leather"], "pelvis", .006, .018); card = mat("card", "#1d3a72", .35, .2, .1, 60, .1, glow=.25)
    for i in range(5): p.box("card", p.surface((.02+.035*i, -.4, hz-.055), .052+.003*i), (.036, .003, .056), card, "pelvis", (0, -10+6*i, 0), .001)
    c0 = V((0, p.bones["neck_01"][0].y, nz-.005))
    for k in range(3): p.tube("shawl", [c0+V((math.cos(a)*(.085+.020*k), math.sin(a)*(.086+.012*k)-.004, .024-.030*k+.012*math.sin(a+k)-.012*max(0, -math.sin(a))*k)) for a in [math.tau*i/28 for i in range(29)]], [.021+.004*math.sin(i*1.9+k) for i in range(29)], teal, "spine_03", 1.1, 10)
    p.tube("shawl tail", [p.surface((.03+.02*i, .4, nz-.03-.055*i), .034+.007*i) for i in range(8)], [.05, .065, .075, .078, .07, .055, .035, .006], teal, "spine_03", .16, 10)
    p.show(lambda c, d, t: d == "head" or d.startswith("neck") or c.z > nz-.07 and abs(c.x) < .11 or d.startswith(ARM)); red = mat("hair sabela", "#7c2d17", .55, 0, .8, 240, .28, stretch=(1, 1, .12)); H = p.face; knot = H+V((0, .215, .075))
    p.hair(red, lambda q: .15, lambda q: (-q.x*1.5, 1, .25-q.z*2), 560, .0080, lift=.12, curl=.03); bm = bmesh.new()
    for i in range(120): a = p.dice.uniform(0, math.tau); r = p.dice.uniform(0, .030); o = V((math.cos(a)*r, 0, math.sin(a)*r)); l = p.dice.uniform(.8, 1.1); p.tube("", [knot+o*.6+V((0, -.03, 0)), knot+o+V((0, .03, .005)), knot+o*1.5+V((.01, .075*l, -.07*l)), knot+o*1.4+V((.02, .085*l, -.18*l)), knot+o*.8+V((.045, .06*l, -.29*l))], [.004, .009, .010, .007, .0004], None, None, .6, 5, bm)
    p.mesh("ponytail", bm, red, "head"); p.tube("tie", [knot+V((0, -.018, 0)), knot, knot+V((0, .018, 0))], [.022, .029, .022], K["brass"], "head", 1, 12)
    for s in "lr": p.blade(s, .36, .015, K["steel"], K["dark"], K["brass"], curve=-.035, guard=.022, handle=.11, tip=.05)
    return p
def pose_sabela(p): stand(p); p.turn("lowerarm_l", -4, 0, 0); p.turn("hand_l", 52, 0, 60); p.fist("l")

def edmund():
    p = Person("edmund", dict(gender=1, age=.60, muscle=.62, weight=.44, height=.74, proportions=.80, race=(.02, .96, .02)), (("eyes/*eye-scale-incr", .45), ("chin/chin-prominent-incr", .35), ("cheek/*cheek-bones-incr", .5), ("nose/nose-scale-vert-incr", .25)), 1.03, "#5d7f95", "#cf9c7c"); K = common(); hz, nz = p.bones["pelvis"][0].z, p.bones["neck_01"][0].z
    tors = lambda d: d.startswith(("pelvis", "spine", "clavicle")); blue, white, black, night = mat("guard wool", "#2c4f80", .95, 0, .8, 480, .16, sheen=.3), mat("pipeclay", "#d6d2c4", .9, 0, .6, 420, .08), mat("boot black", "#17171a", .32, 0, .2, 90, .15), mat("cape wool", "#1a2640", .95, 0, .8, 440, .2, sheen=.3)
    p.cut("breeches", "helper-tights", lambda c, d, t: d.startswith(("pelvis", "thigh")) or (d.startswith("calf") and t < .20), .009, white, .003, .012, .07, 2); boots(p, black, black, .08, .012)
    p.cut("coat", "helper-tights", lambda c, d, t: (tors(d) and hz-.02 < c.z < nz+.045) or d.startswith("upperarm") or (d.startswith("lowerarm") and t < .92), .016, blue, .005, .018, .055, 3); p.cut("cuffs", "helper-tights", lambda c, d, t: d.startswith("lowerarm") and .62 < t < .93, .025, night, .005, .004, .05, 1)
    for s in "lr": p.limb_ring("lowerarm_"+s, .62, .030, .004, K["brass"], "braid")
    p.cut("skirts", "helper-skirt", lambda c, d, t: hz-.42 < c.z < hz+.075 and not (c.y < 0 and abs(c.x) < .035 and c.z < hz-.13), lambda c, d, t: .020+max(0, hz-c.z)*.10, blue, .005, .030, .09, 2); p.cut("hem", "helper-skirt", lambda c, d, t: hz-.42 < c.z < hz-.385 and not (c.y < 0 and abs(c.x) < .045), lambda c, d, t: .025+max(0, hz-c.z)*.10, K["brass"], .004, .030, .09, 1)
    p.band("belt", hz+.075, .028, .042, white, "spine_01", .006); p.box("buckle", p.surface((0, -.5, hz+.075), .042), (.052, .010, .046), K["brass"], "spine_01")
    for s in (1, -1):
        for i in range(5): q = p.surface((s*(.040+.006*i), -.5, hz+.13+i*.066), .026); p.tube("button", [q+V((0, .004, 0)), q-V((0, .003, 0)), q-V((0, .006, 0))], [.009, .010, .004], K["brass"], "spine_02", up=V((1, 0, 0)))
        a = p.bones["upperarm_l" if s > 0 else "upperarm_r"][0]; p.box("epaulette", a+V((-s*.030, .0, .062)), (.115, .082, .014), K["brass"], "clavicle_l" if s > 0 else "clavicle_r", (0, s*14, 0), .006)
    p.tube("crossbelt", [p.surface((.17-.33*i/11, -.5, hz+.09+(nz-hz-.12)*i/11), .027) for i in range(12)], [.024]*12, white, "spine_02", .2, 8); g = mat("lamp glass", "#ffc774", .3, 0, 0, 50, .05, glow=3); q = p.surface((.005, -.5, (hz+nz)/2+.02), .050); p.tube("lamp", [q-V((0, 0, .024)), q-V((0, 0, .018)), q+V((0, 0, .018)), q+V((0, 0, .024))], [.012, .017, .017, .010], g, "spine_02", 1, 12)
    for z in (-.026, .026): p.tube("lamp cap", [q+V((0, 0, z-.005)), q+V((0, 0, z+.005))], [.020, .020], K["brass"], "spine_02", 1, 12)
    bm = bmesh.new(); rows = []  # short cape from the shoulders
    for i in range(9):
        u = i/8; rows.append([bm.verts.new(V((x*(.165+.09*u), .070+.115*u**.7+.012*math.sin(x*9+u*2)*u-.05*abs(x)**3*(1-u), nz-.015-.50*u-.03*abs(x)*(1-u)))) for x in [k/10-1 for k in range(21)]])
    for a, b in zip(rows, rows[1:]):
        for k in range(20): bm.faces.new((a[k], a[k+1], b[k+1], b[k])).smooth = True
    c = p.mesh("cape", bm, night, "spine_03"); t = c.modifiers.new("T", "SOLIDIFY"); t.thickness = .006
    p.show(lambda c, d, t: d == "head" or d.startswith("neck") and c.z > nz+.01 or (d.startswith("lowerarm") and t > .75) or d.startswith(("hand", "index", "middle", "ring", "pinky", "thumb"))); p.base.data.materials.append(white)
    for f in p.base.data.polygons:
        if all(p.dom[v].startswith(("lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")) for v in f.vertices): f.material_index = 2
    fair = mat("hair edmund", "#8a6a3a", .55, 0, .8, 240, .25, stretch=(1, 1, .12)); p.hair(fair, lambda q: .070 if q.z > .05 else .035, lambda q: (.9, .55, .10) if q.z > .05 else (0, .6, -1), 520, .0075, lift=.25, curl=.05); bm = bmesh.new(); f = p.face
    for s in (1, -1):
        for i in range(34): x = s*(.002+.030*i/34); c = p.surface((x, -.4, f.z-.0590-.005*(i/34)), .001, "head"); p.tube("", [c, c+V((s*.004, -.0045, -.002)), c+V((s*.013, -.002, -.0045))], [.003, .0050, .0006], None, None, .7, 5, bm)
    p.mesh("moustache", bm, fair, "head"); p.blade("r", .82, .015, K["steel"], K["dark"], K["brass"], guard=.075, handle=.17, tip=.04); return p
