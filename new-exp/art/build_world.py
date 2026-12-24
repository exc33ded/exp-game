"""Scenery and enemies for the game.   blender -b -P build_world.py -- props | oilskin | doorman | urchin | kiteray   (one per run, so they can run side by side)"""
import sys, os, re, math, random
HERE = r"E:\Projects\Exp-Game\new-exp\art"; OUT = os.path.join(HERE, "..", "game", "models"); what = sys.argv[sys.argv.index("--")+1]
import bpy, bmesh
from mathutils import Matrix, Vector, Euler, noise
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
os.makedirs(OUT, exist_ok=True); bpy.context.scene.render.fps = 60
def save(fn, **k): bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fn), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, **k); print("EXPORTED", fn, os.path.getsize(os.path.join(OUT, fn))//1024, "KB")
if what in ("props", "urchin", "kiteray"):
    V = Vector; R = math.radians; S = bpy.context.scene; C = S.collection; D = random.Random(5)
    def lin(h): return [((c/12.92) if c <= .04045 else ((c+.055)/1.055)**2.4) for c in (int(h[i:i+2], 16)/255 for i in (1, 3, 5))]
    src = open(os.path.join(HERE, "mock_places.py"), encoding="utf-8").read()
    for f in ("ob", "pipe", "cube", "rock", "kelp", "coral"): exec(re.search(rf"^def {f}\(.*?(?=^\S)", src, re.M | re.S).group(0), globals())  # the approved mock's own builders
    def paint(o, a, b, scale=1.2, top=None, tip=None):
        me = o.data; ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a, b = lin(a), lin(b); hi = max(v.co.z for v in me.vertices) or 1
        for v in me.vertices:
            n = noise.noise(v.co*scale)*.6+noise.noise(v.co*scale*3.7)*.4; k = max(0, min(1, .5+n*1.3)); c = [x*(1-k)+y*k for x, y in zip(a, b)]
            if top: w = max(0, min(1, (v.normal.z-.45)/.4)); c = [x*(1-w)+y*w for x, y in zip(c, lin(top))]
            if tip: w = max(0, min(1, v.co.z/hi))**2*.7; c = [x*(1-w)+y*w for x, y in zip(c, lin(tip))]
            ca.data[v.index].color = (*c, 1)
        me.color_attributes.active_color = ca; me.color_attributes.render_color_index = 0
    m = bpy.data.materials.new("P"); m.use_nodes = True; m.use_backface_culling = False
    def keep(o, name): o.name = o.data.name = name; return o
if what == "props":
    for i, h in enumerate((10, 16, 23)):
        s, l = kelp(i, h, m, m); paint(s, "#5c5a24", "#83772f"); l.parent = None; paint(l, "#22563a", "#7a8c31", 1.6); keep(s, f"stalk{i}"); keep(l, f"blades{i}")
    for i in range(3):
        a = keep(rock(i, m, .5, 14, 3), f"brain{i}"); paint(a, "#7e4a35", "#c97d52", 2.4); b = keep(rock(i+9, m, .9, 0, 3), f"stone{i}"); paint(b, "#3c4a48", "#6c7a70", .9, top="#5f7d4c")
    for i, (a, b, t) in enumerate((("#c2542b", "#ee8a4a", "#ffd9a8"), ("#a93a4c", "#dc7d7c", "#ffd0c8"), ("#b8a071", "#e2d2a4", "#fff6dc"))): paint(keep(coral(i, m), f"coral{i}"), a, b, 3, tip=t)
    bm = bmesh.new(); n = 26  # hook ring: iron hoop on a short chain, wrapped in Dorrit's yellow rope
    pipe(bm, [V((.24*math.cos(math.tau*i/n), 0, .24*math.sin(math.tau*i/n))) for i in range(n+1)], [.035]*(n+1), 7); paint(keep(ob("ring", bm, m), "ring"), "#d8a21c", "#f0c040", 3)
    bm = bmesh.new(); pipe(bm, [(0, 0, 0), (0, 0, 2.3), (.05, 0, 2.5)], [.075, .065, .06], 8); pipe(bm, [(0, 0, 2.38), (.5, 0, 2.42), (.62, 0, 2.30)], [.05, .045, .04], 7); paint(keep(ob("post", bm, m), "post"), "#3a2a20", "#6b4d36", 3)
    prof = [(.0, .40), (.09, .385), (.15, .30), (.165, .16), (.21, .03), (.25, .0), (.235, .0), (.19, .04), (.0, .1)]; bm = bmesh.new(); rows = [[bm.verts.new((r*math.cos(math.tau*k/18), r*math.sin(math.tau*k/18), z)) for k in range(18)] for r, z in prof[1:-1]]
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[k], a[(k+1) % 18], b[(k+1) % 18], b[k])) for k in range(18)]
    bm.faces.new(rows[0]); pipe(bm, [(0, 0, .15), (0, 0, -.03)], [.012, .035], 8); paint(keep(ob("bell", bm, m), "bell"), "#8a5a1c", "#d49a3c", 5)
    save("props.glb")
elif what == "urchin":
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=.42)
    for v in bm.verts: v.co.z *= .82; v.co *= 1+.05*noise.noise(v.co*6)
    o = ob("body", bm, m); paint(o, "#3a1c3f", "#6b3357", 4); keep(o, "body"); bm = bmesh.new(); d = random.Random(3); g = math.pi*(3-math.sqrt(5)); n = 110
    for i in range(n):
        z = 1-2*(i+.5)/n; r = math.sqrt(1-z*z); u = V((r*math.cos(i*g), r*math.sin(i*g), z))
        if u.z < -.5 or (u.y < -.72 and abs(u.z) < .45): continue
        l = d.uniform(.26, .46); p = V((u.x, u.y, u.z*.82))*.38; pipe(bm, [p, p+u*l*.6, p+u*l], [.030, .018, .003], 5)
    o = ob("spines", bm, m); paint(o, "#22131f", "#7a4a6c", 2, tip="#e9b7c8"); keep(o, "spines"); bm = bmesh.new()
    for i in range(5): a = math.tau*i/5+.3; pipe(bm, [(.05*math.cos(a), -.36, .05*math.sin(a)+.02), (.10*math.cos(a), -.45, .10*math.sin(a)+.02), (.02*math.cos(a), -.52, .02*math.sin(a)+.02)], [.03, .028, .004], 5)
    o = ob("teeth", bm, m); paint(o, "#d9c9a0", "#fff2cf", 3); keep(o, "teeth"); bm = bmesh.new(); pipe(bm, [(0, 0, 0), (0, 0, .30), (0, 0, .62)], [.028, .020, .002], 6); o = ob("spine", bm, m); paint(o, "#7a4a6c", "#e9b7c8", 2); keep(o, "spine"); save("urchin.glb")
elif what == "kiteray":
    bm = bmesh.new(); N, M_ = 16, 18; top = []; 
    def pt(u, v, side): x = (u*2-1); a = abs(x); chord = 1.05*(1-a**1.35)+.10; y = -.45+.55*a**1.2+chord*v; th = .115*(1-a)**1.1*math.sin(math.pi*min(1, v*.9+.06))**.8+.006; return V((x*1.15, y, side*th+.10*a*a))
    for side in (1, -1):
        g = [[bm.verts.new(pt(i/M_, j/N, side)) for j in range(N+1)] for i in range(M_+1)]
        for a, b in zip(g, g[1:]): [bm.faces.new((a[j], a[j+1], b[j+1], b[j])) for j in range(N)]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.008); o = ob("body", bm, m); bpy.context.view_layer.update(); paint(o, "#35506b", "#6f93a3", 2.2)
    for v in o.data.vertices:
        if v.normal.z < -.2: o.data.color_attributes["Col"].data[v.index].color = (*lin("#e6dccb"), 1)
    keep(o, "body"); bm = bmesh.new(); pipe(bm, [(0, .5+.16*i, .02*math.sin(i)) for i in range(10)], [.045*(1-i/10.5) for i in range(10)], 6); o = ob("tail", bm, m); paint(o, "#22384c", "#c8503a", 3); keep(o, "tail"); bm = bmesh.new()
    for s in (1, -1): bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.05, matrix=Matrix.Translation((.17*s, -.36, .08)))
    o = ob("eyes", bm, m); paint(o, "#f6c84a", "#ffe28a", 3); keep(o, "eyes"); save("kiteray.glb")
else:
    exec(compile(open(os.path.join(HERE, "characters.py"), encoding="utf-8").read(), "characters.py", "exec"), globals()); S = bpy.context.scene
    _fin = finish; finish = lambda c, s: c   # add the weapon before the mesh is closed
    door = what == "doorman"
    if door: CAPE = {**CAPE, "tail1": (V((0, -.42, 1.02)), V((0, -.42, 1.5)), "chest")}; OLIVE = M("door coat", (.05, .13, .17), .5); CRAB = M("door crab", (.36, .12, .40), .45); CRAB2 = M("door crab dark", (.14, .04, .17), .5)
    c = oilskin(S); c.name = what
    if door:
        wood, wood2 = M("door wood", (.23, .10, .045), .7), M("door wood light", (.36, .17, .07), .7)
        c.box((0, -.50, 1.02), (.98, .075, 1.72), wood, "tail1"); [c.box((x, -.545, z), (.36, .03, h), wood2, "tail1") for x in (-.22, .22) for z, h in ((.58, .58), (1.42, .66))]; [c.box((x, -.53, 1.02), (.05, .10, 1.76), IRON, "tail1") for x in (-.49, .49)]
        c.blob((.38, -.60, 1.0), .055, BRASS, "tail1", sides=8); c.hoop((0, -.56, 1.46), .13, .025, BRASS, "tail1", rot=Matrix.Rotation(math.pi/2, 3, "X"))
    else:
        h = c.bones["hand_r"][0]; c.path([h+V((-.16, -.02, -.32)), h+V((-.16, -.02, .10)), h+V((-.16, -.02, .16)), h+V((-.16, -.02, .62)), h+V((-.16, -.02, .70))], [.035, .035, .060, .078, .045], M("pin wood", (.42, .21, .08), .6), "hand_r", sides=8)  # belaying pin
    c.build(S, LINE); c.skin.modifiers.remove(c.skin.modifiers["Outline"]); c.skin.data.materials.pop()
    s = math.sin; T = math.tau
    base = dict(at=(0, 0, -.06), legL=(.10, 0, 0, .10), legR=(-.12, 0, 0, .10), chest=(10, 0, 0), head=(-8, 0, 0), armL=(30, 40, 60, 0), armR=(34, 34, 70, 0), cape=(4, 4))
    if door: base.update(armL=(62, 20, 26, 0), armR=(62, 20, 26, 0), chest=(6, 0, 0), tail=(0,))
    def P(**k): return {**base, **k}
    if door:  # the door may also slide in its bearer's grip: slide=(x, forward, up) in the chest's own axes
        plain = c.set_pose
        def set_pose(pose, key=None):
            plain(pose, key); b = c.rig.pose.bones["tail1"]; x, f, u = pose.get("slide", (0, 0, 0)); b.location = c.rest["tail1"].transposed() @ V((x, -f, u))
            if key is not None: b.keyframe_insert("location", frame=key)
        c.set_pose = set_pose
    def idle(p): b = s(T*p); return P(at=(.012*s(T*p), 0, -.06-.012*b), chest=(10+2*b, 1.5*s(T*p+1), 3*s(T*p)), head=(-8-3*b, 6*s(T*p), 8*s(T*p+.6)), **({} if door else dict(armL=(30+4*b, 40, 60+6*b, 0), armR=(34-4*b, 34, 70+5*b, 0))), cape=(4+3*b, 4))
    def walk(p):
        q = {}
        for t, o in (("L", 0), ("R", .5)):
            u = (p+o) % 1; st = .58; q["leg"+t] = (.27-.54*u/st, 0, 0, .09) if u < st else (-.27+.54*(u-st)/(1-st), .15*s(math.pi*(u-st)/(1-st)), 14*s(math.pi*(u-st)/(1-st)), .09)
        a = s(T*p); return P(**q, at=(.03*a, 0, -.07+.022*s(2*T*p)), hips=(6, 5*a, 9*a), chest=(12, -6*a, -12*a), head=(-10, 2*a, 4*a), **({"tail": ((2*s(2*T*p), 2*a, 0),)} if door else dict(armL=(30-16*a, 40, 58, 0), armR=(34+16*a, 34, 70, 0))), cape=(10, 8+4*a))
    c.animate("idle-loop", (120, idle)); c.animate("walk-loop", (48 if not door else 60, walk))
    if door:
        up = P(at=(0, -.14, -.04), hips=(-6, 0, 0), chest=(-24, 0, 0), head=(16, 0, 0), legL=(.30, .04, -14, .14), legR=(-.28, 0, 0, .14), armL=(112, 18, 24, 0), armR=(112, 18, 24, 0), tail=((-22, 0, 0),), slide=(0, 0, .26), cape=(14, 10))
        dn = P(at=(0, .24, -.36), hips=(20, 0, 0), chest=(34, 0, 0), head=(-30, 0, 0), legL=(.46, 0, 0, .16), legR=(-.40, .03, 24, .16), armL=(74, 14, 6, 0), armR=(74, 14, 6, 0), tail=((44, 0, 0),), slide=(0, .22, .34), cape=(-16, -10))
        coil = P(at=(0, -.18, -.24), hips=(4, 0, -16), chest=(4, 0, -22), head=(-6, 0, 34), legL=(.30, 0, 0, .14), legR=(-.34, 0, 0, .16), armL=(58, 16, 40, 0), armR=(58, 16, 40, 0), tail=((-6, 0, 10),), cape=(10, 12))
        c.animate("windup", [(0, base), (14, P(at=(0, .02, -.20), chest=(16, 0, 0), head=(-14, 0, 0), tail=((-6, 0, 0),))), (36, up), (48, P(**{**up, "at": (0, -.17, -.05), "chest": (-29, 0, 0)}))])
        c.animate("attack", [(0, up), (6, dn), (9, P(**{**dn, "at": (0, .24, -.32), "tail": ((40, 0, 0),)})), (13, dn), (28, dn), (54, base)])
        c.animate("brace", [(0, base), (5, P(at=(0, .10, -.36), hips=(8, 0, 0), chest=(20, 0, 0), head=(-4, 0, 0), legL=(.24, 0, 0, .16), legR=(-.42, .02, 20, .16), armL=(66, 14, 34, 0), armR=(66, 14, 34, 0), tail=((-22, 0, 0),), slide=(0, .04, .12))), (60, P(at=(0, .10, -.38), hips=(8, 0, 0), chest=(21, 0, 0), head=(-4, 0, 0), legL=(.24, 0, 0, .16), legR=(-.42, .02, 20, .16), armL=(66, 14, 34, 0), armR=(66, 14, 34, 0), tail=((-23, 0, 0),), slide=(0, .04, .12)))])
        c.animate("evade", [(0, base), (4, P(at=(0, -.08, .06), chest=(26, 0, 0), legL=(.42, .16, -20, .10), legR=(.20, .20, -10, .10), tail=((-20, 0, 0),), cape=(-24, -20))), (12, P(at=(0, -.10, -.02), chest=(22, 0, 0), legL=(.30, .10, -10, .12), legR=(-.20, .06, 0, .12), tail=((-16, 0, 0),), cape=(-20, -16))), (18, P(at=(0, -.10, -.26), chest=(16, 0, 0), legL=(.30, 0, 0, .14), legR=(-.34, 0, 0, .14), tail=((-10, 0, 0),))), (28, base)])
        c.animate("coil", [(0, base), (16, coil), (40, P(**{**coil, "at": (0, -.22, -.27)})), (48, P(**{**coil, "at": (0, -.24, -.30), "chest": (0, 0, -26)}))])
        c.animate("leap", [(0, coil), (5, P(at=(0, .16, -.14), hips=(12, 0, 0), chest=(26, 0, 6), head=(-22, 0, 0), legL=(.46, .08, -10, .12), legR=(-.52, .10, 40, .12), armL=(74, 14, 16, 0), armR=(74, 14, 16, 0), tail=((-30, 0, 0),), cape=(-34, -30))), (24, P(at=(0, .18, -.12), hips=(12, 0, 0), chest=(28, 0, 6), head=(-22, 0, 0), legL=(-.40, .08, 40, .12), legR=(.46, .10, -10, .12), armL=(74, 14, 16, 0), armR=(74, 14, 16, 0), tail=((-30, 0, 0),), cape=(-34, -30)))])
        c.animate("feint", [(0, up), (6, P(**{**up, "at": (0, .14, -.18), "chest": (12, 0, 0), "head": (-14, 0, 0), "tail": ((14, 0, 0),)})), (12, P(**{**up, "at": (0, .10, -.16), "chest": (8, 0, 0), "head": (-10, 6, 12), "tail": ((8, 0, 0),)})), (28, P(**{**up, "at": (0, -.17, -.02), "chest": (-29, 0, 0)})), (36, P(**{**up, "at": (0, -.18, -.02), "chest": (-31, 0, 0)}))])
        c.animate("guard_hit", [(0, base), (4, P(at=(0, -.10, -.09), chest=(-4, 0, 6), tail=((-9, 0, 3),))), (15, base)])
    else:
        up = P(at=(0, -.10, -.08), hips=(-4, 0, -14), chest=(-16, 0, -34), head=(8, 0, 30), armR=(150, 40, 60, 0), handR=(0, 0, 30), armL=(60, 30, 40, 0), legL=(.24, 0, 0, .1), legR=(-.24, 0, 0, .1), cape=(-10, -8)); dn = P(at=(0, .20, -.20), hips=(10, 0, 20), chest=(34, 0, 44), head=(-24, 0, -40), armR=(46, 6, 18, 0), armL=(-20, 40, 50, 0), legL=(-.26, .02, 30, .1), legR=(.40, 0, 0, .1), cape=(24, 20))
        coil = P(at=(0, -.16, -.30), hips=(6, 0, -30), chest=(14, 0, -44), head=(-14, 0, 66), armR=(-30, 34, 24, 0), handR=(0, 0, 0), armL=(84, 16, 14, 0), legL=(.36, 0, 0, .12), legR=(-.32, 0, 10, .14), cape=(16, 14))
        guard = P(at=(0, -.06, -.26), hips=(6, 0, 0), chest=(14, 0, 0), head=(6, 0, 0), armR=(82, 10, 78, 0), handR=(0, 40, 0), armL=(78, 6, 84, 0), legL=(.22, 0, 0, .16), legR=(-.24, 0, 0, .16), cape=(12, 8))
        c.animate("windup", [(0, base), (20, P(**{**up, "armR": (110, 60, 70, 0)})), (32, up), (36, P(**{**up, "chest": (-19, 0, -38)}))])
        c.animate("attack", [(0, up), (6, P(at=(0, .12, -.14), hips=(6, 0, 4), chest=(12, 0, 4), armR=(98, 26, 14, 0), legL=(-.1, 0, 0, .1), legR=(.2, .10, 0, .1))), (10, dn), (16, P(**{**dn, "hips": (12, 0, 28), "chest": (36, 0, 58), "armR": (30, -8, 30, 0)})), (26, P(**{**dn, "hips": (12, 0, 28), "chest": (34, 0, 56), "armR": (28, -8, 34, 0)})), (48, base)])
        c.animate("brace", [(0, base), (5, guard), (60, P(**{**guard, "at": (0, -.07, -.28)}))])
        c.animate("evade", [(0, base), (4, P(at=(0, 0, .10), chest=(-10, 0, 0), legL=(.12, .24, 10, .16), legR=(-.06, .28, 20, .16), armL=(20, 80, 30, 0), armR=(20, 80, 30, 0), cape=(30, 34))), (12, P(at=(0, 0, .06), chest=(4, 0, 0), legL=(.16, .16, 0, .20), legR=(-.12, .16, 10, .20), armL=(14, 86, 30, 0), armR=(14, 86, 30, 0), cape=(34, 30))), (18, P(at=(0, -.02, -.34), chest=(24, 0, 0), head=(-20, 0, 0), legL=(.18, 0, 0, .20), legR=(-.18, 0, 0, .20), armL=(30, 60, 40, 0), armR=(10, 50, 40, 0))), (28, base)])
        c.animate("coil", [(0, base), (14, coil), (30, P(**{**coil, "at": (0, -.19, -.33)})), (36, P(**{**coil, "at": (0, -.22, -.36), "chest": (16, 0, -50)}))])
        c.animate("leap", [(0, coil), (5, P(at=(0, .18, -.02), hips=(10, 0, -8), chest=(12, 0, -24), head=(-16, 0, 20), armR=(150, 40, 50, 0), handR=(0, 0, 30), armL=(70, 30, 20, 0), legL=(.52, .14, -14, .1), legR=(-.52, .14, 40, .1), cape=(40, 34))), (24, P(at=(0, .18, -.04), hips=(10, 0, -8), chest=(8, 0, -30), head=(-14, 0, 26), armR=(152, 40, 54, 0), handR=(0, 0, 30), armL=(70, 30, 20, 0), legL=(.46, .06, -8, .1), legR=(-.50, .10, 40, .1), cape=(40, 34)))])
        c.animate("feint", [(0, up), (6, P(at=(0, .14, -.16), hips=(6, 0, 0), chest=(12, 0, -4), head=(-12, 0, 4), armR=(112, 30, 30, 0), handR=(0, 0, 10), armL=(20, 50, 40, 0), legL=(.30, 0, 0, .1), legR=(-.26, 0, 0, .1), cape=(24, 20))), (12, P(at=(0, .12, -.16), hips=(6, 0, 0), chest=(10, 0, -6), head=(-8, 14, 4), armR=(114, 32, 34, 0), handR=(0, 0, 10), armL=(24, 50, 40, 0), legL=(.30, 0, 0, .1), legR=(-.26, 0, 0, .1), cape=(10, 8))), (28, P(**{**up, "at": (0, -.16, -.12), "chest": (-20, 0, -42), "armR": (158, 40, 66, 0)})), (36, P(**{**up, "at": (0, -.18, -.13), "chest": (-22, 0, -46), "armR": (160, 40, 70, 0)}))])
    c.animate("hurt", [(0, base), (4, P(at=(0, -.14, -.10), chest=(-24, 8, 16), head=(-20, -10, 14), armL=(10, 74, 40, 0), armR=(10, 74, 40, 0), legL=(.2, 0, 0, .1), legR=(-.3, 0, 0, .1))), (20, base)])
    c.animate("stagger-loop", (60, lambda p: P(at=(.05*s(T*p), -.05, -.20), hips=(0, 6*s(T*p), 0), chest=(26+3*s(T*p+1), 10*s(T*p+.5), 12*s(T*p)), head=(26, 16*s(T*p+1.2), 10*s(T*p)), armL=(24, 14, 12, 0), armR=(24, 14, 12, 0), **({"tail": ((24, 8*s(T*p), 14),)} if door else {}))))
    c.animate("die", [(0, base), (8, P(at=(0, -.12, -.12), chest=(-26, 10, 20), head=(-30, 0, 10), armL=(20, 100, 20, 0), armR=(20, 100, 20, 0))), (24, P(at=(0, -.1, -.52), hips=(-16, 0, 0), chest=(20, 0, 0), head=(30, 0, 0), legL=(.12, 0, 0, .16), legR=(-.10, 0, 0, .16), armL=(40, 40, 30, 0), armR=(40, 40, 30, 0))), (44, P(at=(0, .10, -.80), hips=(70, 10, 0), chest=(14, 0, 10), head=(10, 0, 30), legL=(-.5, .06, 60, .2), legR=(-.55, .06, 60, .2), armL=(100, 60, 20, 0), armR=(110, 50, 20, 0), **({"tail": ((-10, 0, 30),)} if door else {})))])
    for t in c.rig.animation_data.nla_tracks: t.mute = False
    for o in bpy.context.view_layer.objects: o.select_set(o in (c.rig, c.skin))
    print("TRIS", len(c.skin.data.polygons)); save(what+".glb", use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True)
