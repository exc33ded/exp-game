"""Step 1 of 2: Kit as a game model -> kit_game.blend (needs the MPFB add-on; motion.py then needs only the .blend).
One skinned mesh with baked vertex colours, plus sword and hook as separate meshes that the game shows in the hand or at the hip."""
import sys, os, json, re
import bpy
HERE = os.path.dirname(os.path.abspath(__file__))
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
src = open(os.path.join(HERE, "people.py"), encoding="utf-8").read()
exec(compile(src, "people.py", "exec"), globals())
HEX = {}; _mat = mat
def mat(name, hexcol, *a, **k): HEX[name] = (hexcol, a, k); return _mat(name, hexcol, *a, **k)
_hair = Person.hair
def hair(self, m, length, flow, count=420, width=.011, **k): _hair(self, m, length, flow, 260, width*1.75, **k)  # fewer, thicker clumps
Person.hair = hair
p = kit("runner"); B = p.bones; hz = B["pelvis"][0].z; K = common()
name = lambda o: o.name.split(".")[0]
for o in [o for o in p.parts if name(o) in ("pouch", "pouch flap", "hem")]: p.parts.remove(o); bpy.data.objects.remove(o)

# the sword's own frame, taken from the hand: x towards the tip, y palm side, z the flat's third axis
c, d, palm = p.grip("r"); e = d.cross(palm).normalized(); palm = e.cross(d).normalized()
def frame(o, x, y): x = x.normalized(); y = (y-x*x.dot(y)).normalized(); z = x.cross(y); m = Matrix((x, y, z)).transposed().to_4x4(); m.translation = o; return m
S_hand = frame(c, d, palm)
# scabbard at the left hip: hilt forward, tip back and a little down; the palm comes down on top of the hilt
S_hip = frame(V((.215, -.175, hz+.075)), V((.10, .94, -.33)), V((-.55, -.10, -.80)))
move = S_hip @ S_hand.inverted()
for o in p.parts:  # toes of the sole bend with the boot; the hook hangs at the front of the belt where the left hand can take it
    if name(o) == "sole":
        g = o.vertex_groups[0].name; s_ = g[-1]; y = B["ball_"+s_][0].y; t = o.vertex_groups.new(name="ball_"+s_); t.add([v.index for v in o.data.vertices if v.co.y < y+.004], 1, "REPLACE"); o.vertex_groups[g].remove([v.index for v in o.data.vertices if v.co.y < y+.004])
    if name(o) in ("hook shank", "prong"): o.data.transform(Matrix.Translation(p.surface((.045, -.4, hz+.03), .066)-p.surface((-.3, .02, hz+.03), .052)))
sword = [o for o in p.parts if name(o) in ("handle", "pommel", "guard", "blade")]
hookparts = [o for o in p.parts if name(o) in ("hook shank", "prong")]
bm = bmesh.new(); prev = None; n = 10
for i in range(n+1):  # scabbard follows the blade's curve
    t = i/n; w = .0255*(1-.25*t); x = .078+.455*t; q = [bm.verts.new(S_hip @ V((x, a*.0115*(1-.3*t), b*w+.035*t*t))) for a, b in ((-1, -.8), (-1, .8), (0, 1.15), (1, .8), (1, -.8), (0, -1.15))]
    if prev:
        for k in range(6): bm.faces.new((prev[k], prev[(k+1) % 6], q[(k+1) % 6], q[k])).smooth = True
    prev = q
bm.faces.new(prev); p.mesh("scabbard", bm, K["leather"], "pelvis")
for x in (.082, .20, .515): t = (x-.078)/.455; p.tube("fitting", [S_hip @ V((x+k, 0, .035*t*t)) for k in (-.012, .012)], [.031*(1-.25*t)]*2, K["brass"], "pelvis", .55, 10, None, (S_hip.to_3x3() @ V((0, 0, 1))))
for x in (.09, .20): a = S_hip @ V((x, -.010, 0)); p.tube("hanger", [a, a.lerp(p.surface((.2, .02, hz+.075), .02), .55)+V((.012, 0, .01)), p.surface((.2, -.02+x*.3, hz+.075), .025)], [.007, .007, .007], K["dark"], "pelvis", .5, 6)
q = p.surface((-.10, .4, hz+.03), .050); p.box("pouch", q, (.095, .045, .085), K["leather"], "pelvis", bevel=.012); p.box("pouch flap", q+V((0, .003, .026)), (.102, .050, .038), K["dark"], "pelvis", bevel=.010)

# --- bake each part: modifiers applied, paint into vertex colours ---
KEEP_SUB = ("coat", "coat skirt", "cape", "collar")
def rough(m):
    n = m.name.split(".")[0]
    if n == "eye": return "eye"
    if n.startswith(("skin", "lips")): return "skin"
    if n.startswith(("hair", "lash")): return "hair"
    if n in ("steel", "brass", "iron", "flask glass"): return "metal"
    return "leather" if n in ("leather", "dark leather") else "cloth"
def hang(o, r, me):
    """Cloth bridges the hollows of the back and chest, gathers over the belt and wrinkles at the elbows. Returns the shade of each fold."""
    from mathutils.geometry import convex_hull_2d
    names = [g.name for g in o.vertex_groups]; tw = []; dom = []; nz = B["neck_01"][0].z
    for v in me.vertices:
        g = sorted(((x.weight, names[x.group]) for x in v.groups), reverse=True) or [(1, "spine_02")]; dom.append(g[0][1]); tot = sum(w for w, _ in g) or 1
        tw.append(sum(w for w, n in g if n.startswith(("spine", "pelvis", "clavicle", "neck")))/tot)
    core = [v.co.copy() for v, w in zip(me.vertices, tw) if w > .6]; hulls = {}
    def reach(z, a):  # distance from the middle of the body to the stretched cloth at height z in direction a
        k = round(z/.01)
        if k not in hulls:
            q = [V((c.x, c.y)).to_2d() for c in core if abs(c.z-k*.01) < .016]; hulls[k] = ([q[i] for i in convex_hull_2d(q)], sum(c.y for c in q)/len(q)) if len(q) > 8 else None
        if not hulls[k]: return None
        h, my = hulls[k]; d = (math.sin(a), math.cos(a)); best = None
        for i in range(len(h)):
            p0, p1 = h[i], h[(i+1) % len(h)]; ex, ey = p1.x-p0.x, p1.y-p0.y; den = d[0]*ey-d[1]*ex
            if abs(den) < 1e-9: continue
            t = (p0.x*ey-(p0.y-my)*ex)/den; u = (p0.x*d[1]-(p0.y-my)*d[0])/den
            if t > 0 and -1e-6 <= u <= 1+1e-6: best = max(best or 0, t)
        return (best, my) if best else None
    shade = [1.0]*len(me.vertices); nor = [v.normal.copy() for v in me.vertices]
    for v in me.vertices:
        i = v.index; c = v.co; w = tw[i]; h = c.z-(hz+.075); my = hulls.get(round(c.z/.01)); my = my[1] if my else 0; a = math.atan2(c.x, c.y-my); f = 0
        if w > .5:
            q = reach(c.z, a)
            if q: rad = math.hypot(c.x, c.y-q[1]); k = .85*(w-.5)*2*(1-smooth01(nz-.05, nz, c.z)); g = max(0, q[0]-rad)*k; c.x += math.sin(a)*g; c.y += math.cos(a)*g
            f += .0075*math.sin(a*19+3*noise.noise(V((a*2, 0, c.z*6))))*math.exp(-max(0, h)/.075)              # gathered by the belt
            f += .0045*math.sin((c.z*1.0+abs(c.x)*.9)*105+2*noise.noise(c*9))*smooth01(.03, .12, abs(c.x))*math.exp(-((h-.17)/.10)**2)  # pulled towards the armpits
            f += .010*math.exp(-((h-.045)/.03)**2)                                                                    # blouses over the belt
        if dom[i].startswith(("upperarm", "lowerarm")):
            s_ = dom[i][-1]; el = B["lowerarm_"+s_][0]; ax = (B["upperarm_"+s_][1]-B["upperarm_"+s_][0]).normalized() if dom[i][0] == "u" else (B["lowerarm_"+s_][1]-el).normalized(); s1 = (c-el).dot(ax); ring = c-el-ax*s1
            f += .0065*math.sin(s1*165+1.6*math.atan2(ring.z, ring.y)+noise.noise(c*8))*(math.exp(-(s1/.085)**2)+.45)*(1-w)
        c += nor[i]*f; shade[i] = max(.62, min(1.18, 1+f*42))
    me.update(); return shade
smooth01 = lambda a, b, x: (lambda t: t*t*(3-2*t))(max(0, min(1, (x-a)/(b-a))))
def bake(o, dst=None):
    for m in list(o.modifiers):
        if m.type == "ARMATURE" or (m.type == "SUBSURF" and name(o) not in KEEP_SUB) or m.type == "SOLIDIFY": o.modifiers.remove(m)
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); r = bpy.data.objects.new(name(o), me); bpy.context.scene.collection.objects.link(r)
    assert [g.name for g in r.vertex_groups] == [g.name for g in o.vertex_groups]
    shade = None
    if name(o) in ("coat", "cape", "collar"):  # cloth hangs over muscles instead of tracing them: smooth without losing volume (Taubin)
        bm = bmesh.new(); bm.from_mesh(me); inner = [v for v in bm.verts if not v.is_boundary]
        for i in range(60):
            for k in (.5, -.52):
                mv = {v: sum((e.other_vert(v).co for e in v.link_edges), V())/len(v.link_edges)-v.co for v in inner}
                for v, d in mv.items(): v.co += d*k
        bm.normal_update()
        for v in inner: v.co += v.normal*.004
        bm.to_mesh(me); bm.free()
        if name(o) == "coat": shade = hang(o, r, me)
    if dst: me.transform(dst)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); f = p.face; mats = list(me.materials); eye = "ball" in me.attributes
    for poly in me.polygons:
        m = mats[poly.material_index]; n = m.name.split(".")[0]
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index; co = me.vertices[vi].co
            if eye:
                y = (me.attributes["ball"].data[vi].vector.y+1)/.4; col = [.004]*3 if y < .09 else [x*1.3 for x in lin("#6b4423")] if y < .27 else [x*.2 for x in lin("#6b4423")] if y < .36 else [.62, .58, .55]
            else:
                h, a, k = HEX[n]; v = k.get("var", .18); s = noise.noise(co*7)*.9+noise.noise(co*31)*.45; col = [x*(1+v*1.5*s) for x in lin(h)]
                if n.startswith("skin"):
                    red = [col[0]*1.15, col[1]*.55, col[2]*.5]
                    for at, rr, amt in ((f+V((.036, -.018, -.04)), .036, .5), (f+V((-.036, -.018, -.04)), .036, .5), (f+V((0, -.045, -.042)), .022, .45)): w = max(0, 1-(co-at).length/rr)*amt; col = [x*(1-w)+y*w for x, y in zip(col, red)]
            if name(o) == "coat skirt": w = smooth01(.128, .146, hz-co.z); col = [x*(1-w)+y*w for x, y in zip(col, lin("#7d5a1e"))]
            if shade: col = [x*shade[vi] for x in col]
            ca.data[li].color = (*[max(0, min(1, x)) for x in col], 1)
    return r
def join(objs, nm):
    mats = {}
    for o in objs:
        idx = [rough(m) for m in o.data.materials]; keep = [idx[q.material_index] for q in o.data.polygons]; o.data.materials.clear()
        for k in sorted(set(keep)): mats.setdefault(k, bpy.data.materials.get("K_"+k) or bpy.data.materials.new("K_"+k)); o.data.materials.append(mats[k])
        order = sorted(set(keep)); [setattr(q, "material_index", order.index(k)) for q, k in zip(o.data.polygons, keep)]
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = o.data.name = nm
    for g in [g for g in o.vertex_groups if g.name not in B]: o.vertex_groups.remove(g)
    return o
rebone = lambda o, a, b: setattr(o.vertex_groups[a], "name", b)
cl, dl, _ = p.grip("l"); p.tube("bottle", [cl-dl*.060, cl-dl*.055, cl+dl*.035, cl+dl*.050, cl+dl*.085, cl+dl*.088], [.016, .022, .022, .011, .010, .006], mat("flask glass", "#4f8f6a", .3), "hand_l", 1, 10); flask = p.parts.pop()
S = {"flask": [bake(flask)], "sword_hand": [bake(o) for o in sword], "sword_hip": [bake(o, move) for o in sword], "hook_hip": [bake(o) for o in hookparts]}
for o in S["sword_hip"]: rebone(o, "hand_r", "pelvis")
rest = [bake(o) for o in p.parts if o not in sword and o not in hookparts]
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
part = {name(o): o for o in rest}
def over(o, below, gap):  # lift cloth off whatever lies under it
    t = BVHTree.FromPolygons([v.co.copy() for v in below.data.vertices], [tuple(q.vertices) for q in below.data.polygons])
    for v in o.data.vertices:
        c, n, _, _ = t.find_nearest(v.co); d = (v.co-c).dot(n)
        if d < gap: v.co += n*(gap-d)
    o.data.update()
def tails(o):
    """The front of the skirt goes with the legs. The back hangs from the hips and is longer, so a lifted knee does not pull it into a ball."""
    me = o.data; mid = sum(v.co.y for v in me.vertices)/len(me.vertices); names = [g.name for g in o.vertex_groups]
    for v in me.vertices:
        t = smooth01(.0, .13, hz-v.co.z); back = smooth01(.0, .11, v.co.y-mid); left = smooth01(-.06, .06, v.co.x); leg = t*.28
        old = {names[g.group]: g.weight for g in v.groups}; tot = sum(old.values()) or 1; hung = {"pelvis": 1-leg, "thigh_l": leg*left, "thigh_r": leg*(1-left)}
        for n in {*old, *hung}: o.vertex_groups[n].add([v.index], old.get(n, 0)/tot*(1-back)+hung.get(n, 0)*back, "REPLACE")
        v.co.z -= .11*back*t; v.co.y += .035*back*t
    me.update()
tails(part["coat skirt"])
over(part["cape"], part["coat"], .009); over(part["collar"], part["cape"], .008)
def seam(on, pts, r_, m):  # a stitched strip that lies on the cloth and bends with it
    t = BVHTree.FromPolygons([v.co.copy() for v in on.data.vertices], [tuple(q.vertices) for q in on.data.polygons]); q = []
    for c in pts: h, n, _, _ = t.ray_cast(V((c[0], math.copysign(1.5, c[1]), c[2])), V((0, -math.copysign(1, c[1]), 0))); h and q.append(h+n*.0015)
    o = bake(p.tube("seam", q, [r_]*len(q), m, "spine_02", .5, 6)); kd = KDTree(len(on.data.vertices)); [kd.insert(v.co, v.index) for v in on.data.vertices]; kd.balance(); o.vertex_groups.clear(); g = {}
    for v in o.data.vertices:
        for x in on.data.vertices[kd.find(v.co)[1]].groups: n = on.vertex_groups[x.group].name; g.setdefault(n, o.vertex_groups.new(name=n) if n not in g else None); g[n].add([v.index], x.weight, "REPLACE")
    rest.append(o)
trim = next(m for m in bpy.data.materials if m.name.split(".")[0] == "oilskin trim"); nz = B["neck_01"][0].z
seam(part["coat"], [(0, 1, z) for z in [hz+.10+i*.02 for i in range(20)] if z < nz-.16], .0042, trim)
edge = {}
for e in part["cape"].data.edges: edge[e.index] = 0
for q in part["cape"].data.polygons:
    for k in q.edge_keys: edge[k] = edge.get(k, 0)+1
low = sorted((part["cape"].data.vertices[i].co.copy() for i in {i for k, n in edge.items() if n == 1 and isinstance(k, tuple) for i in k}), key=lambda c: c.x)
for side in (1, -1):  # the cut edge is a zigzag of faces: average it into one line
    q = [c for c in low if c.y*side > .02 and c.z < nz-.07 and abs(c.x) < .17]; zs = lambda x: (lambda n: sum(c.z for c in n)/len(n))([c for c in q if abs(c.x-x) < .035])
    seam(part["cape"], [(x, side, zs(x)+.012) for x in [q[0].x+(q[-1].x-q[0].x)*i/24 for i in range(25)]], .0045, trim)
# button strip and buttons sit on the finished coat instead of inside it
for o in [o for o in rest if name(o) == "placket"]: rest.remove(o); bpy.data.objects.remove(o)
seam(part["coat"], [(.022, -1, hz+.10+i*.02) for i in range(20) if hz+.10+i*.02 < nz-.12], .0045, trim)
t = BVHTree.FromPolygons([v.co.copy() for v in part["coat"].data.vertices], [tuple(q.vertices) for q in part["coat"].data.polygons])
for o in [o for o in rest if name(o) == "button"]:
    c = sum((v.co for v in o.data.vertices), V())/len(o.data.vertices); h = t.ray_cast(V((c.x, -1.5, c.z)), V((0, 1, 0)))[0]; o.data.transform(Matrix.Translation((0, h.y-.003-c.y, 0)))
out = [join(rest, "kit")]+[join(v, k) for k, v in S.items()]
# soft contact shadows in the folds, painted into the colours
from mathutils.bvhtree import BVHTree
me = out[0].data; vs = [v.co.copy() for v in me.vertices]; tree = BVHTree.FromPolygons(vs, [tuple(q.vertices) for q in me.polygons]); rnd = random.Random(1); dirs = []
while len(dirs) < 14: v = V([rnd.uniform(-1, 1) for _ in range(3)]); dirs += [v.normalized()] if .1 < v.length < 1 else []
ao = []
for v in me.vertices:
    n = v.normal; hit = 0
    for x in dirs: x = x if x.dot(n) > 0 else -x; hit += tree.ray_cast(v.co+n*.004+x*.002, x, .10)[0] is not None
    ao.append(1-.55*hit/len(dirs))
for l, cd in zip(me.loops, me.color_attributes["Col"].data): c4 = cd.color; k = ao[l.vertex_index]; cd.color = (c4[0]*k, c4[1]*k, c4[2]*k, 1)
for o in out:
    o.parent = p.rig; m = o.modifiers.new("Rig", "ARMATURE"); m.object = p.rig
    bpy.context.view_layer.objects.active = o; bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4) if len(o.vertex_groups) > 1 else None
    if len(o.vertex_groups) > 1: bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    loose = sum(sum(g.weight for g in v.groups) < .5 for v in o.data.vertices); assert loose == 0, f"{o.name}: {loose} vertices follow no bone"
    print("TRIS", o.name, sum(len(q.vertices)-2 for q in o.data.polygons), [m.name for m in o.data.materials])
for o in list(bpy.data.objects):
    if o not in out and o != p.rig: bpy.data.objects.remove(o)
p.rig.name = "rig"
for m in bpy.data.materials:
    if m.name.startswith("K_"):
        m.use_nodes = True; t = m.node_tree; b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED"); a = t.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; t.links.new(a.outputs[0], b.inputs["Base Color"]); m.use_backface_culling = False
        b.inputs["Roughness"].default_value = {"K_skin": .55, "K_eye": .1, "K_hair": .6, "K_metal": .32, "K_leather": .55, "K_cloth": .92}[m.name]; b.inputs["Metallic"].default_value = .8 if m.name == "K_metal" else 0
json.dump({"sword_in_hand": [list(r) for r in S_hand], "sword_at_hip": [list(r) for r in S_hip], "handle_radius": .0145, "blade_tip": .505}, open(os.path.join(HERE, "kit_frames.json"), "w"))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "kit_game.blend"), compress=True); assert all(n in bpy.data.objects for n in ("kit", *S)); print("SAVED")
