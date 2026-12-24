"""The six places as still pictures. World forward is -Y, so the camera follows Kit from behind."""
import sys, os
HERE = r"E:\Projects\Exp-Game\new-exp\art"
for o in list(__import__("bpy").data.objects): __import__("bpy").data.objects.remove(o)
exec(compile(open(os.path.join(HERE, "people.py"), encoding="utf-8").read(), "people.py", "exec"), globals())
args = sys.argv[sys.argv.index("--")+1:]; PLACE, LOOK, DRAFT = args[0], args[1], "draft" in args
S = bpy.context.scene; D = random.Random(PLACE); C = S.collection
FOG = dict(village=("#a9cfc8", .0065), kelpstand=("#58b3a6", .0125), pans=("#e8d3d2", .0045), undertrench=("#1d1236", .040), harbour=("#4c7285", .009), glass=("#8fdcb8", .0055))[PLACE]
def fogged(m):
    t = m.node_tree; N, L = t.nodes, t.links; out = next(n for n in N if n.type == "OUTPUT_MATERIAL"); src = out.inputs[0].links[0].from_socket
    cd = N.new("ShaderNodeCameraData"); k = N.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = -FOG[1]; e = N.new("ShaderNodeMath"); e.operation = "EXPONENT"; f = N.new("ShaderNodeMath"); f.operation = "SUBTRACT"; f.inputs[0].default_value = 1
    L.new(cd.outputs["View Distance"], k.inputs[0]); L.new(k.outputs[0], e.inputs[0]); L.new(e.outputs[0], f.inputs[1]); em = N.new("ShaderNodeEmission"); em.inputs[0].default_value = (*lin(FOG[0]), 1); mx = N.new("ShaderNodeMixShader"); L.new(f.outputs[0], mx.inputs[0]); L.new(src, mx.inputs[1]); L.new(em.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], out.inputs[0]); return m
def env(name, a, b, scale=1.2, rough=.85, bump=.6, dist=.08, top=None, stretch=(1, 1, 1), glow=0, planks=0, metal=0, fine=9):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; p = next(n for n in N if n.type == "BSDF_PRINCIPLED"); p.inputs["Roughness"].default_value = rough; p.inputs["Metallic"].default_value = metal
    g = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L.new(g.outputs["Object"], mp.inputs[0]); n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = fine; n.inputs["Roughness"].default_value = .62; L.new(mp.outputs[0], n.inputs["Vector"])
    r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position, r.color_ramp.elements[1].position = .34, .66; r.color_ramp.elements[0].color, r.color_ramp.elements[1].color = (*lin(a), 1), (*lin(b), 1); L.new(n.outputs[0], r.inputs[0]); col, h = r.outputs[0], n.outputs[0]
    if planks:
        w = N.new("ShaderNodeTexWave"); w.bands_direction = "Z"; w.inputs["Scale"].default_value = planks; w.inputs["Distortion"].default_value = .25; w.wave_profile = "SAW"; L.new(g.outputs["Object"], w.inputs["Vector"]); c = N.new("ShaderNodeValToRGB"); c.color_ramp.elements[0].color = (.12, .12, .12, 1); c.color_ramp.elements[1].position = .14; L.new(w.outputs[0], c.inputs[0]); x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = .85; L.new(col, x.inputs[6]); L.new(c.outputs[0], x.inputs[7]); col = x.outputs[2]
    if top:
        ge = N.new("ShaderNodeNewGeometry"); s = N.new("ShaderNodeSeparateXYZ"); L.new(ge.outputs["Normal"], s.inputs[0]); mr = N.new("ShaderNodeMapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = .45, .85; L.new(s.outputs[2], mr.inputs[0]); x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; L.new(mr.outputs[0], x.inputs[0]); L.new(col, x.inputs[6]); x.inputs[7].default_value = (*lin(top), 1); col = x.outputs[2]
    L.new(col, p.inputs["Base Color"]); bu = N.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = bump; bu.inputs["Distance"].default_value = dist; L.new(h, bu.inputs["Height"]); L.new(bu.outputs[0], p.inputs["Normal"])
    if glow: L.new(col, p.inputs["Emission Color"]); p.inputs["Emission Strength"].default_value = glow
    return fogged(m)
def ob(name, bm, m, smooth=True, loc=(0, 0, 0), rot=(0, 0, 0), sc=(1, 1, 1)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m); o = bpy.data.objects.new(name, me); C.objects.link(o); o.location, o.rotation_euler, o.scale = loc, [R(a) for a in rot], sc
    for p in me.polygons: p.use_smooth = smooth
    return o
def inst(src, loc, rot=(0, 0, 0), sc=1): o = bpy.data.objects.new(src.name, src.data); C.objects.link(o); o.location, o.rotation_euler, o.scale = loc, [R(a) for a in rot], (sc if isinstance(sc, tuple) else (sc,)*3); return o
def pipe(bm, pts, rad, sides=7, flat=1):
    prev = None
    for i, p in enumerate(pts):
        d = (V(pts[min(i+1, len(pts)-1)])-V(pts[max(i-1, 0)])).normalized(); a = d.cross(V((0, 1, .01)) if abs(d.y) < .9 else V((1, 0, 0))).normalized(); c = d.cross(a); q = [bm.verts.new(V(p)+(a*math.cos(math.tau*k/sides)+c*math.sin(math.tau*k/sides)*flat)*rad[i]) for k in range(sides)]
        if prev: [bm.faces.new((prev[k], prev[(k+1) % sides], q[(k+1) % sides], q[k])) for k in range(sides)]
        else: bm.faces.new(q[::-1])
        prev = q
    bm.faces.new(prev)
def cube(bm, at, size, rot=0, taper=1):
    m = Matrix.Translation(V(at)) @ Matrix.Rotation(R(rot), 4, "Z"); q = [bm.verts.new(m @ V((x*size[0]/2*(taper if z > 0 else 1), y*size[1]/2*(taper if z > 0 else 1), z*size[2]/2))) for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): bm.faces.new([q[i] for i in f])
def rock(seed, m, rough=.35, ridge=0, sub=4):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); o = V((seed*7.3, seed*3.1, 0))
    for v in bm.verts:
        n = noise.noise(v.co*1.3+o)*.8+noise.noise(v.co*3.1+o)*.3
        if ridge: n = noise.noise(v.co*1.1+o)*.35+.16*math.sin(noise.noise(v.co*2.2+o)*ridge)
        v.co *= 1+n*rough
    return ob("rock", bm, m)
def ground(m, size=140, amp=.5, scale=.12, path=2.2, n=150, z=0, y0=30):
    bm = bmesh.new(); g = [[bm.verts.new((x, y, z+amp*(noise.noise(V((x*scale, y*scale, 3)))+.35*noise.noise(V((x*scale*3.3, y*scale*3.3, 9))))*min(1, max(0, (abs(x)-path)/5))+.035*noise.noise(V((x*1.3, y*1.3, 1))))) for x in [(i/n*2-1)*abs(i/n*2-1)*size for i in range(n+1)]] for y in [y0-(j/n)**1.7*(size+y0) for j in range(n+1)]]
    for a, b in zip(g, g[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(n)]
    return ob("ground", bm, m)
def wave(y=-150, h=62, curl=46, width=260, glow=1.0, cols=("#04333a", "#0d7f7c", "#7fe3cf")):
    m = bpy.data.materials.new("wave"); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; p = next(q for q in N if q.type == "BSDF_PRINCIPLED"); g = N.new("ShaderNodeNewGeometry"); s = N.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Position"], s.inputs[0]); mr = N.new("ShaderNodeMapRange"); mr.inputs[2].default_value = h; L.new(s.outputs[2], mr.inputs[0])
    mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.10, .10, .018); L.new(g.outputs["Position"], mp.inputs[0]); n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1; n.inputs["Detail"].default_value = 8; n.inputs["Distortion"].default_value = .35; L.new(mp.outputs[0], n.inputs["Vector"])
    a = N.new("ShaderNodeMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = .62; L.new(n.outputs[0], a.inputs[0]); b = N.new("ShaderNodeMath"); b.operation = "ADD"; b.inputs[1].default_value = -.27; L.new(mr.outputs[0], b.inputs[0]); L.new(b.outputs[0], a.inputs[2]); r = N.new("ShaderNodeValToRGB"); e = r.color_ramp.elements; e[0].color, e[1].color = (*lin(cols[0]), 1), (.88, .97, .94, 1); q = e.new(.45); q.color = (*lin(cols[1]), 1); q = e.new(.78); q.color = (*lin(cols[2]), 1); L.new(a.outputs[0], r.inputs[0])
    L.new(r.outputs[0], p.inputs["Base Color"]); L.new(r.outputs[0], p.inputs["Emission Color"]); p.inputs["Emission Strength"].default_value = .62*glow; p.inputs["Roughness"].default_value = .18; bu = N.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = .7; bu.inputs["Distance"].default_value = 1.5; L.new(n.outputs[0], bu.inputs["Height"]); L.new(bu.outputs[0], p.inputs["Normal"])
    prof = [(0, 0), (-3, .18), (-5, .38), (-4, .58), (1, .77), (.22*curl, .91), (.5*curl, .99), (.76*curl, 1.0), (.93*curl, .955), (curl, .88)]; bm = bmesh.new(); rows = []
    for i in range(91):
        x = (i/90*2-1)*width; k = 1+.10*noise.noise(V((x*.02, 0, 5)))+.03*noise.noise(V((x*.11, 0, 2))); bend = (x/width)**2*42; rows.append([bm.verts.new((x, y+bend+py*k+1.2*noise.noise(V((x*.09, pz*3, 1))), pz*h*k)) for py, pz in prof])
    for a_, b_ in zip(rows, rows[1:]): [bm.faces.new((a_[i], a_[i+1], b_[i+1], b_[i])) for i in range(len(prof)-1)]
    o = ob("wave", bm, m); u = o.modifiers.new("s", "SUBSURF"); u.levels = u.render_levels = 2; foam = env("foam", "#e6f6f1", "#ffffff", .3, .9, .5, .5, glow=.8); bm = bmesh.new()
    for i in range(520):
        x = D.uniform(-1, 1)*width; k = 1+.10*noise.noise(V((x*.02, 0, 5)))+.03*noise.noise(V((x*.11, 0, 2))); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=D.uniform(.4, 1.5), matrix=Matrix.Translation((x, y+(x/width)**2*42+curl*k+D.uniform(-3.5, 2), h*k*D.uniform(.82, .97))))
    for i in range(260): x = D.uniform(-1, 1)*width; bmesh.ops.create_icosphere(bm, subdivisions=1, radius=D.uniform(.08, .5), matrix=Matrix.Translation((x, y+(x/width)**2*42+curl+D.uniform(-4, 11), h*D.uniform(.5, .9))))
    ob("foam", bm, foam)
def kelp(seed, h, m, stem):
    d = random.Random(seed); bm = bmesh.new(); pts = [V((.35*math.sin(i*.6+seed), .3*math.sin(i*.45+seed*2), h*i/16)) for i in range(17)]; pipe(bm, pts, [.17-.008*i for i in range(17)], 7); s = ob("stalk", bm, stem); bm = bmesh.new()
    for i in range(int(h*4.2)):
        t = d.uniform(.10, 1); k = t*16; a = pts[int(min(k, 15))].lerp(pts[int(min(k, 15))+1], k % 1 if k < 16 else 1); an = d.uniform(0, math.tau); dr = V((math.cos(an), math.sin(an), 0)); l = d.uniform(1.3, 2.7); w = d.uniform(.12, .24); up = d.uniform(.5, 1.1); side = V((-dr.y, dr.x, 0)); prev = None
        for j in range(8):
            u = j/7; c = a+dr*l*u*.75+V((0, 0, l*u*up*(1-.42*u)))+side*.10*math.sin(u*9+an); ww = w*math.sin(math.pi*min(1, u*.92+.08))**.7*(1+.14*math.sin(j*2.4)); q = [bm.verts.new(c-side*ww), bm.verts.new(c+V((0, 0, -.05))), bm.verts.new(c+side*ww)]
            if prev: bm.faces.new((prev[0], prev[1], q[1], q[0])); bm.faces.new((prev[1], prev[2], q[2], q[1]))
            prev = q
    l = ob("blades", bm, m); l.parent = s; return s, l
def kelps(spots, m, stem, hs=(9, 24)):
    v = [kelp(i, h, m, stem) for i, h in enumerate((hs[0], (hs[0]+hs[1])/2, hs[1], hs[1]*1.2))]
    for a, b in v: a.location = b.location = (0, 200, -100); b.parent = None
    for x, y in spots: a, b = D.choice(v); r = D.uniform(0, 360); s = D.uniform(.85, 1.2); inst(a, (x, y, -.3), (0, 0, r), s); inst(b, (x, y, -.3), (0, 0, r), s)
def hull(L=16, W=2.6, H=3.6, m=None, trim=None, windows=None, name="hull", masts=2):
    bm = bmesh.new(); rows = []; n = 26
    for i in range(n+1):
        u = i/n; w = W*(1-abs(2*u-1.06)**3.2)**.6 if abs(2*u-1.06) < 1 else .05; sh = H*(1+.38*(2*u-1)**2+(.16 if u < .24 else 0)); rows.append([bm.verts.new((L*(u-.5), s*w*(z**.42), sh*z-.0+(.9*max(0, u-.75)*4*(1-z)))) for s, z in [(-1, 1), (-1, .8), (-1, .55), (-1, .32), (-1, .13), (0, 0), (1, .13), (1, .32), (1, .55), (1, .8), (1, 1)]])
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[i], a[i+1], b[i+1], b[i])) for i in range(10)]; bm.faces.new((a[1], b[1], b[9], a[9]))
    bm.faces.new(rows[0]); parts = [ob(name, bm, m)]; bm = bmesh.new()
    for k in (0, 2, 3): [pipe(bm, [rows_[k if s < 0 else 10-k] for rows_ in pos], [.10]*len(pos), 5) for s in (-1, 1) for pos in [[[V((L*(i/n-.5), q*(W*(1-abs(2*i/n-1.06)**3.2)**.6 if abs(2*i/n-1.06) < 1 else .05)*(z**.42)*1.01, H*(1+.38*(2*i/n-1)**2+(.16 if i/n < .24 else 0))*z+(.9*max(0, i/n-.75)*4*(1-z)))) for q, z in [(-1, 1), (-1, .8), (-1, .55), (-1, .32), (-1, .13), (0, 0), (1, .13), (1, .32), (1, .55), (1, .8), (1, 1)]] for i in range(n+1)]]]
    for i in range(masts): x = L*(-.18+.36*i); pipe(bm, [(x, 0, .3), (x, 0, H*2.9-i)], [.17, .08], 8); pipe(bm, [(x, -W*1.05, H*2.05), (x, W*1.05, H*2.05)], [.07, .07], 6)
    pipe(bm, [(L*.46, 0, H*1.3), (L*.68, 0, H*1.75)], [.14, .05], 7); parts.append(ob(name+" trim", bm, trim))
    if windows:
        bm = bmesh.new()
        for s in (-1, 1):
            for i in range(9): x = L*(-.40+.085*i); u = x/L+.5; w = W*(1-abs(2*u-1.06)**3.2)**.6; cube(bm, (x, s*w*.90, H*(1+.38*(2*u-1)**2)*.70), (.42, .30, .42))
        parts.append(ob(name+" windows", bm, windows))
    return parts
def move(parts, loc, rot=(0, 0, 0), sc=1): [(setattr(p, "location", loc), setattr(p, "rotation_euler", [R(a) for a in rot]), setattr(p, "scale", (sc,)*3)) for p in parts]
def house(x, y, z, w, d, h, wall, roof, win, rot=0, lit=.7, frame=None):
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(rot), 4, "Z"); bm = bmesh.new(); cube(bm, (0, 0, h/2), (w, d, h)); o = ob("house", bm, wall, False); o.matrix_world = m; b = o.modifiers.new("b", "BEVEL"); b.width = .05
    bm = bmesh.new(); k = w*.62; e = .28; q = [bm.verts.new(p) for p in ((-w/2-e, -d/2-e, h-.12), (w/2+e, -d/2-e, h-.12), (0, -d/2-e, h+k), (-w/2-e, d/2+e, h-.12), (w/2+e, d/2+e, h-.12), (0, d/2+e, h+k))]; [bm.faces.new([q[i] for i in f]) for f in ((0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1))]; r = ob("roof", bm, roof, False); r.matrix_world = m
    a, f = bmesh.new(), bmesh.new()
    for face, wd in ((0, w), (1, d)):
        for s in (1, -1):
            for i in range(max(1, int(wd/1.25))):
                for j in range(max(1, int(h/1.9))):
                    if D.random() > lit: continue
                    t = (i+.5)/max(1, int(wd/1.25))*wd-wd/2; zz = 1.1+j*1.9; at, sz, fz = ((t, s*d/2, zz), (.52, .07, .80), (.70, .12, .98)) if face == 0 else ((s*w/2, t, zz), (.07, .52, .80), (.12, .70, .98)); cube(a, at, (sz[0]*1.0+(.0), sz[1]+.09 if face == 0 else sz[1], sz[2]) if face == 0 else (sz[0]+.09, sz[1], sz[2])); cube(f, at, fz)
    for q_, mm in ((a, win), (f, frame or roof)): u = ob("win", q_, mm, False); u.matrix_world = m
def coral(seed, m):
    d = random.Random(seed); bm = bmesh.new()
    def grow(p, dr, l, r, n):
        q = p+dr*l; pipe(bm, [p, p.lerp(q, .5)+V((d.uniform(-.05, .05), d.uniform(-.05, .05), 0)), q], [r, r*.85, r*.72], 6)
        if n: [grow(q, (dr+V((d.uniform(-.9, .9), d.uniform(-.9, .9), d.uniform(.1, .6)))).normalized(), l*.78, r*.70, n-1) for _ in range(d.choice((2, 2, 3)))]
    for _ in range(4): grow(V((0, 0, 0)), V((d.uniform(-.7, .7), d.uniform(-.7, .7), 1)).normalized(), .42, .11, 3)
    return ob("coral", bm, m)
def sun(rot, e, col, ang=3): l = bpy.data.lights.new("s", "SUN"); l.energy, l.color, l.angle = e, col, R(ang); o = bpy.data.objects.new("s", l); o.rotation_euler = [R(a) for a in rot]; C.objects.link(o)
def lamp(at, e, col, r=.2): l = bpy.data.lights.new("p", "POINT"); l.energy, l.color, l.shadow_soft_size = e, col, r; o = bpy.data.objects.new("p", l); o.location = at; C.objects.link(o)
def sky(low, high, e=.8, top=.55):
    w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; t = w.node_tree; N, L = t.nodes, t.links; b = next(n for n in N if n.type == "BACKGROUND"); g = N.new("ShaderNodeTexCoord"); s = N.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Generated"], s.inputs[0]); r = N.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color, r.color_ramp.elements[1].color = (*lin(low), 1), (*lin(high), 1); r.color_ramp.elements[1].position = top; L.new(s.outputs[2], r.inputs[0]); L.new(r.outputs[0], b.inputs[0]); b.inputs[1].default_value = e
CAM = ((1.0, 5.4, 2.15), (.25, -8, 1.70), 24)
who = None
def person(make, pose, at=(0, 0, 0), turn=0, hide=()):
    p = make(); pose(p); e = bpy.data.objects.new("root", None); C.objects.link(e); p.rig.parent = e
    for o in {q.name: q for q in p.parts}.values(): o.parent = e
    e.location, e.rotation_euler.z = at, R(turn); lo = p.rig; return p
lit = lambda n, c, g=5: env(n, c, c, 1, .5, 0, .01, glow=g)

def kelpstand():
    sky("#9ed8c8", "#3f8f9b", .75); sun((38, 0, 205), 3.4, (1, .93, .76)); sun((58, 0, 20), .8, (.4, .9, .95)); sand = env("sand", "#a78b5e", "#cdb685", .9, .95, .55, .05); ground(sand, amp=1.6); wave()
    leaf, stem = env("kelp leaf", "#22563a", "#7a8c31", 1.6, .42, .4, .02), env("kelp stem", "#5c5a24", "#83772f", 2, .6, .5, .02, stretch=(1, 1, .2))
    kelps([(D.choice((-1, 1))*D.uniform(4.2, 26), D.uniform(-58, 0)) for _ in range(52)]+[(-3.9, -2.0), (4.8, -5), (-5.2, -9)], leaf, stem)
    br = env("brain coral", "#7e4a35", "#c97d52", 2.4, .8, .9, .06); stone = env("stone", "#3c4a48", "#6c7a70", .9, .9, .9, .12, top="#5f7d4c"); rs = [rock(i, br, .5, 14) for i in range(3)]+[rock(i+9, stone, .9) for i in range(3)]
    for r in rs: r.location = (0, 200, -90)
    for _ in range(46): s = D.uniform(.3, 1.7); inst(D.choice(rs), (D.choice((-1, 1))*D.uniform(2.7, 16), D.uniform(-40, 1), s*.15), (0, 0, D.uniform(0, 360)), (s, s, s*.72))
    cs = [coral(i, env(n, a, b, 3, .7, .5, .02)) for i, (n, a, b) in enumerate((("coral orange", "#c2542b", "#ee8a4a"), ("coral rose", "#a93a4c", "#dc7d7c"), ("coral cream", "#b8a071", "#e2d2a4")))]
    for c in cs: c.location = (0, 200, -90)
    for _ in range(60): inst(D.choice(cs), (D.choice((-1, 1))*D.uniform(1.9, 11), D.uniform(-26, 1.5), 0), (0, 0, D.uniform(0, 360)), D.uniform(.5, 1.25))
    wood, trim = env("wet wood", "#3a2a20", "#6b4d36", 1.1, .75, .7, .04, stretch=(.25, 1, 1), planks=1.05), env("wet trim", "#2a1e18", "#55402e", 2, .7, .5, .03)
    move(hull(15, 2.4, 3.2, wood, trim), (-14, -19, 8.5), (13, 10, 34)); move(hull(12, 2.0, 2.7, wood, trim), (-10, -36, 15), (-16, -14, 150)); move(hull(11, 1.9, 2.6, wood, trim), (16, -30, 13), (8, 16, 150)); bm = bmesh.new()
    for a, b in (((-14, -21, 11), (-12, -26, 24)), ((-5, -20, 11), (-6, -24, 25)), ((12, -30, 15), (10, -30, 27)), ((19, -31, 15), (21, -33, 28))): a, b = V(a), V(b); pipe(bm, [a.lerp(b, i/8)+V((0, 0, -.6*math.sin(math.pi*i/8))) for i in range(9)], [.05]*9, 5)
    ob("ropes", bm, env("rope far", "#8d7446", "#bfa468", 3, .9, .5, .01)); bm = bmesh.new(); m = env("marker rope", "#d8a21c", "#f0c040", 3, .8, .3, .01)  # Dorrit's yellow markers
    for x, y in ((-1.9, -4.5), (1.9, -10), (-1.6, -16)): pipe(bm, [(x, y, 0), (x+.05, y, 1.5)], [.045, .035], 6); pipe(bm, [(x, y, 1.42), (x+.24, y+.05, 1.28), (x+.30, y+.08, .92)], [.05, .06, .02], 6, .4)
    ob("markers", bm, m); lampback((5.5, -50, 0), 1.0); person(lambda: kit(LOOK), run)
def lampback(at, s):
    x, y, z = at; shell, crab, white, red = env("shell", "#6a4d3c", "#b08a66", .35, .7, 1, .3), env("crab", "#8f2f1c", "#d3603a", .5, .5, .8, .15), env("lighthouse white", "#b9b6a5", "#e6e1cf", .5, .8, .5, .08), env("lighthouse red", "#8e2f28", "#b9483c", .6, .7, .5, .08); r = rock(4, shell, .35); r.location, r.scale = (x, y, 6.5*s), (6.8*s, 6.4*s, 5*s); bm = bmesh.new(); tilt = V((.20, .05, 1)).normalized()
    segs = [(8, 3.0, 2.8), (12, 2.8, 2.6), (16, 2.6, 2.4), (20, 2.4, 2.2), (24, 2.2, 2.05)]; base = V((x, y, z))
    for i, (h, a, b) in enumerate(segs): bm = bmesh.new(); pipe(bm, [base+tilt*h*s, base+tilt*(h+4)*s], [a*s, b*s], 20); ob("tower", bm, red if i % 2 else white)
    bm = bmesh.new(); pipe(bm, [base+tilt*28*s, base+tilt*28.5*s], [3.0*s, 3.0*s], 20); pipe(bm, [base+tilt*31.6*s, base+tilt*32.2*s, base+tilt*34*s], [2.3*s, 2.2*s, .1*s], 16); ob("gallery", bm, env("lamp iron", "#23292c", "#3c4549", 1, .5, .4, .05)); bm = bmesh.new(); pipe(bm, [base+tilt*28.5*s, base+tilt*31.6*s], [1.7*s, 1.7*s], 16); ob("lamp", bm, lit("lamp light", "#ffd98a", 9)); lamp(base+tilt*30*s, 9000, (1, .8, .45), 1); bm = bmesh.new()
    for sd in (-1, 1):
        for k in range(3): a = V((x+sd*4.5*s, y+(k-1)*3*s, 4.5*s)); pipe(bm, [a, a+V((sd*5, (k-1)*1.8, 4.6))*s, a+V((sd*8.6, (k-1)*3.2, .5))*s, a+V((sd*9.6, (k-1)*3.8, -4.7))*s], [1.0*s, .85*s, .55*s, .08*s], 8)
        a = V((x+sd*2.6*s, y+5*s, 4*s)); pipe(bm, [a, a+V((sd*3, 3.6, .5))*s, a+V((sd*2.6, 7, -.8))*s], [.95*s, .95*s, 1.2*s], 8); c = a+V((sd*2.6, 7, -.8))*s; [pipe(bm, [c, c+V((sd*k*.9, 2.0, .2))*s, c+V((sd*k*.25, 4.2, -.4))*s], [1.15*s, .95*s, .06*s], 8) for k in (1, -1)]
        pipe(bm, [(x+sd*1.1*s, y+5*s, 5.2*s), (x+sd*1.5*s, y+6.6*s, 6.8*s)], [.25*s, .22*s], 7)
    ob("legs", bm, crab); bm = bmesh.new(); [bmesh.ops.create_icosphere(bm, subdivisions=3, radius=.48*s, matrix=Matrix.Translation((x+sd*1.5*s, y+6.7*s, 7.1*s))) for sd in (-1, 1)]; ob("eyes", bm, lit("crab eye", "#ffcf6a", 3))

def village():
    global CAM
    sky("#f1dcb8", "#6fb3bd", .8); sun((54, 0, 128), 3.8, (1, .84, .62)); sun((50, 0, 300), .7, (.5, .85, 1)); ground(env("sand", "#b09467", "#d6be8f", .9, .95, .55, .05), amp=1.2, path=6); wave(-165, 72, 52); wood, trim, glass = env("hull wood", "#4d3423", "#87613f", .9, .8, .7, .05, stretch=(.25, 1, 1), planks=.95), env("trim wood", "#3b2a1d", "#6b4c32", 2, .8, .5, .03), lit("windows", "#ffcb76", 4)
    move(hull(38, 6, 9, wood, trim, glass, masts=3), (-4, -27, -.8), (7, 0, 10)); roofs, walls = [env("roof "+str(i), a, b, 1.5, .85, .8, .05, stretch=(1, .3, 1)) for i, (a, b) in enumerate((("#8d3f2c", "#b85c3b"), ("#2f5d62", "#4b8385"), ("#6c5a45", "#94795a")))], [env("wall "+str(i), a, b, 1.2, .9, .5, .03, planks=1.6) for i, (a, b) in enumerate((("#b7a483", "#dccaa6"), ("#7c9a93", "#a5bfb4"), ("#a98058", "#cba272")))]
    for x, y, z, w, d, h, r in ((-9.5, -11, 0, 4, 4, 4, 12), (-14, -6, 0, 4.4, 4.4, 5, 24), (9.5, -9, 0, 4.2, 4, 3.6, -14), (14.5, -12, 0, 4.6, 4.4, 5.4, -22), (-10, -27, 9.3, 3.8, 4, 3, 10), (-3, -28, 8.9, 3.6, 4, 3.8, 10), (4.5, -29, 9.0, 3.8, 4, 2.8, 10), (18, -22, 0, 5, 4.4, 4.6, -10), (-19, -17, 0, 5, 5, 4, 15)): house(x, y, z, w, d, h, D.choice(walls), D.choice(roofs), glass, r, .75, trim)
    cloths = [env("cloth "+str(i), a, b, 2, .95, .4, .02) for i, (a, b) in enumerate((("#c4452f", "#d9674c"), ("#d79b2e", "#ecbd5a"), ("#e0d6bd", "#f2ead6"), ("#2b6e78", "#3f8f97")))]
    def line(a, b, n):
        a, b = V(a), V(b); f = lambda u: a.lerp(b, u)+V((0, 0, -.9*math.sin(math.pi*u))); bm = bmesh.new(); pipe(bm, [f(i/14) for i in range(15)], [.022]*15, 5); ob("line", bm, trim); dr = (b-a).normalized()
        for i in range(n):
            c = f((i+.7)/(n+.4)); w, h = D.uniform(.6, 1.0), D.uniform(.8, 1.5); bm = bmesh.new(); g = [[bm.verts.new(c+dr*w*(k/6-.5)+V((0, .10*math.sin(k*1.4+j*.5)*j/6+.18*(j/6)**2, -h*j/6))) for k in range(7)] for j in range(7)]; [bm.faces.new((p[k], p[k+1], q[k+1], q[k])) for p, q in zip(g, g[1:]) for k in range(6)]; o = ob("wash", bm, D.choice(cloths)); o.modifiers.new("t", "SOLIDIFY").thickness = .02
    line((-8.0, -8, 5.4), (8.4, -8, 5.0), 8); line((-10, -14, 7), (3, -21, 9.6), 6); line((9, -11, 5.4), (2, -21, 10), 5)
    for sx, sy, cc, r in ((-4.3, -5.4, 0, 18), (4.6, -6.0, 1, -16), (-4.8, -11.5, 3, 10)):  # market stalls
        m = Matrix.Translation((sx, sy, 0)) @ Matrix.Rotation(R(r), 4, "Z"); bm = bmesh.new(); [cube(bm, (x, y, 1.2), (.10, .10, 2.4)) for x in (-1.2, 1.2) for y in (-.7, .7)]; cube(bm, (0, 0, .85), (2.6, 1.5, .12)); cube(bm, (0, .72, .5), (2.5, .06, .6)); ob("stall", bm, trim, False).matrix_world = m
        for k in range(8): bm = bmesh.new(); x = -1.4+k*.35; q = [bm.verts.new(p) for p in ((x, -1.0, 2.75), (x+.35, -1.0, 2.75), (x+.35, 1.05, 2.25), (x, 1.05, 2.25))]; bm.faces.new(q); ob("awning", bm, cloths[cc] if k % 2 else cloths[2]).matrix_world = m
        bm = bmesh.new(); [bmesh.ops.create_icosphere(bm, subdivisions=2, radius=D.uniform(.08, .15), matrix=Matrix.Translation((D.uniform(-1.1, 1.1), D.uniform(-.5, .6), 1.0))) for _ in range(34)]; ob("goods", bm, D.choice(cloths[:2])).matrix_world = m
    bm = bmesh.new(); [cube(bm, (2.6+.28*i, -13-.55*i, .16+.33*i), (2.0, .6, .16), 26) for i in range(22)]; ob("stairs", bm, trim, False); bm = bmesh.new()
    for i in range(16): x, y = D.choice((-1, 1))*D.uniform(3, 9), D.uniform(-13, -3); pipe(bm, [(x, y, 0), (x, y, .35), (x, y, .7)], [.26, .33, .26], 12)
    ob("barrels", bm, wood); [lamp((x, y, 3), 160, (1, .72, .38), .3) for x, y in ((-4, -5), (4.6, -6), (-9, -8.5), (9, -6.5))]; person(lambda: kit(LOOK), stand, turn=6); CAM = ((1.0, 5.4, 2.15), (-.7, -8, 2.40), 24)

def pans():
    global CAM
    sky("#f0d3cf", "#1f57ad", .9, .26); sun((34, 0, 232), 4.6, (1, .95, .86)); g = ground(env("salt", "#dcc3c0", "#f7f1ea", .35, .42, .35, .03, fine=12), 420, .25, .05, 8, 150); wave(-640, 95, 70, 900, .8); salt = env("salt pillar", "#c9a7a6", "#f6efe8", .8, .7, .8, .08)
    bm = bmesh.new()  # polygon cracks in the crust
    for i in range(170):
        a = V((D.uniform(-26, 26), D.uniform(-60, 2), .045)); d = D.uniform(0, math.tau); pts = [a]
        for _ in range(4): d += D.uniform(-.8, .8); pts.append(pts[-1]+V((math.cos(d), math.sin(d), 0))*D.uniform(.5, 1.5))
        pipe(bm, pts, [.012, .03, .026, .02, .004], 4, .25)
    ob("cracks", bm, env("brine", "#a3506a", "#d1859a", 1, .2, .1, .01))
    for _ in range(9): bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=1); [setattr(v, "co", v.co*(1+.3*noise.noise(v.co*1.5+V((_, 0, 0))))) for v in bm.verts]; ob("pool", bm, env("pool", "#6f9dc8", "#86b4d8", .2, .03, .02, .01, metal=.75), True, (D.choice((-1, 1))*D.uniform(4, 22), D.uniform(-50, -4), .06), sc=(D.uniform(1.6, 5), D.uniform(1, 3), 1))
    for _ in range(34):
        x, y = D.choice((-1, 1))*D.uniform(4.6, 60), D.uniform(-110, -5); n = D.randint(3, 9); k = D.uniform(.5, 1.2)*(1+max(0, -y-30)*.012); bm = bmesh.new(); z = 0
        for i in range(n): r = k*D.uniform(.75, 1.25)*(1-.05*i); h = k*D.uniform(.35, .6); o = V((D.uniform(-.12, .12), D.uniform(-.12, .12), 0))*k; pipe(bm, [V((x, y, z))+o, V((x, y, z+h*.3))+o, V((x, y, z+h*.7))+o, V((x, y, z+h))+o], [r*.82, r, r, r*.8], 12); z += h*.96
        ob("pillar", bm, salt)
    cm, pole = lit("card face", "#2a56a8", .4), env("bleached", "#9c8a74", "#cbb99e", 2, .9, .5, .02, stretch=(1, 1, .2)); gold = lit("card gold", "#ffcb6b", 1.6)
    for y0, sk in ((-6, 0), (-11, 3), (-17, -2), (-25, 1)):  # cards drying like laundry
        bm = bmesh.new(); xs = [sk-9, sk-3, sk+3, sk+9]; [pipe(bm, [(x, y0, 0), (x+.1, y0, 3.0)], [.07, .05], 7) for x in xs]
        for a, b in zip(xs, xs[1:]):
            f = lambda u: V((a+(b-a)*u, y0, 2.9-.45*math.sin(math.pi*u))); pipe(bm, [f(i/12) for i in range(13)], [.015]*13, 4)
            for i in range(9): c = f((i+.8)/9.6); t = D.uniform(-12, 12); q = Matrix.Translation(c-V((0, 0, .34))) @ Matrix.Rotation(R(t), 4, "Y") @ Matrix.Rotation(R(D.uniform(-25, 25)), 4, "Z"); e, f2 = bmesh.new(), bmesh.new(); cube(e, (0, 0, 0), (.40, .02, .58)); cube(f2, (0, 0, .02), (.26, .03, .34)); ob("card", e, cm, False).matrix_world = q; ob("gold", f2, gold, False).matrix_world = q
        ob("line", bm, pole)
    bm = bmesh.new(); fin = env("saw", "#5a6670", "#8b979d", .4, .45, .6, .1); base = V((-12, -30, -1)); d = V((.90, .1, .50)).normalized(); up = V((-.42, 0, .9)); prev = None  # the Sawyer's blade breaking the crust
    for i in range(12): u = i/11; c = base+d*17*u; w = 2.0*(1-.45*u) if i < 11 else .5; q = [bm.verts.new(c+x) for x in (up*w, V((0, .4, 0)), -up*w, V((0, -.4, 0)))]; prev and [bm.faces.new((prev[k], prev[(k+1) % 4], q[(k+1) % 4], q[k])) for k in range(4)]; prev = q
    bm.faces.new(prev); [pipe(bm, [base+d*17*(i+.5)/12+up*s*1.7*(1-.45*i/12), base+d*(17*(i+.5)/12+.5)+up*s*(3.3-1.2*i/12)], [.42, .02], 5) for i in range(12) for s in (1, -1)]; ob("saw", bm, fin)
    for _ in range(40): a = D.uniform(0, math.tau); r = D.uniform(1, 5); q = rock(_ % 5, salt, .9, sub=2); q.location = base+V((3+math.cos(a)*r*1.3, math.sin(a)*r, 1.0+D.uniform(0, 2.4))); q.scale = (D.uniform(.3, 1.1),)*3
    person(lambda: kit(LOOK), run); CAM = ((1.0, 5.4, 2.15), (-.6, -8, 1.87), 24)

def undertrench():
    global CAM
    sky("#1b1033", "#04030a", .5); sun((20, 0, 10), .5, (.5, .6, 1)); stone = env("black rock", "#0d0d14", "#2b2836", .8, .55, 1, .15); ground(stone, 90, 1.6, .2, 1.8); rs = [rock(i, stone, .9) for i in range(5)]
    for r in rs: r.location = (0, 200, -90)
    for i in range(80): s = D.uniform(3, 8); sd = D.choice((-1, 1)); y = D.uniform(-75, 6); inst(D.choice(rs), (sd*(6.5+s*.55+abs(y)*.02+D.uniform(0, 4)), y, D.uniform(-1, 26)), [D.uniform(0, 360) for _ in range(3)], (s, s, s*1.3))
    for i in range(26): s = D.uniform(.3, 1.1); inst(D.choice(rs), (D.choice((-1, 1))*D.uniform(2.4, 6), D.uniform(-30, 1), .1), (0, 0, D.uniform(0, 360)), s)
    green, violet, tube = lit("acid", "#a9ff3c", 5), lit("violet", "#a35cff", 5), env("tube worm", "#8d8794", "#d6d0d4", 3, .6, .5, .02, stretch=(1, 1, .3)); a, b, c = bmesh.new(), bmesh.new(), bmesh.new()
    for i in range(34):
        x, y = D.choice((-1, 1))*D.uniform(2.5, 6.4), D.uniform(-42, .5)
        for _ in range(D.randint(4, 9)): p = V((x+D.uniform(-.5, .5), y+D.uniform(-.5, .5), 0)); h = D.uniform(.8, 3.4); q = [p+V((.14*math.sin(k+i), .12*math.cos(k*1.3+i), h*k/5)) for k in range(6)]; pipe(a, q, [.09, .10, .09, .09, .10, .11], 7); tgt = b if i % 3 else c; [pipe(tgt, [q[-1], q[-1]+V((math.cos(t)*.14, math.sin(t)*.14, .17)), q[-1]+V((math.cos(t)*.24, math.sin(t)*.24, .10))], [.03, .028, .004], 4) for t in [math.tau*k/7 for k in range(7)]]
        if i % 3 == 0 or i % 4 == 0: lamp((x*.85, y, 2.2), 70, (.55, .30, 1) if i % 3 == 0 else (.6, 1, .25), .3)
    ob("tubes", a, tube); ob("plumes g", b, green); ob("plumes v", c, violet); bm = bmesh.new(); [bmesh.ops.create_icosphere(bm, subdivisions=1, radius=D.uniform(.012, .034), matrix=Matrix.Translation((D.uniform(-7, 7), D.uniform(-40, 1.5), D.uniform(.4, 9)))) for _ in range(420)]; ob("motes", bm, green)
    brass, port = env("suit brass", "#6b4a1f", "#b98a45", 1.5, .38, .4, .04, metal=.8), lit("porthole", "#ffb04a", 7); canvas = env("suit canvas", "#4b4233", "#7a6c50", 2, .9, .7, .04)
    for x, y, s, r in ((-3.3, -11, 1.35, 15), (3.5, -14, 1.4, -16), (-1.2, -21, 1.6, 4), (4.6, -23, 1.5, -10), (-5, -26, 1.6, 12)):  # the Salvage Crew
        A, B_, P = bmesh.new(), bmesh.new(), bmesh.new(); bmesh.ops.create_uvsphere(A, u_segments=20, v_segments=14, radius=.40, matrix=Matrix.Translation((0, 0, 1.95))); pipe(A, [(0, 0, 1.42), (0, 0, 1.52), (0, 0, 1.68)], [.56, .50, .34], 18); [cube(A, (sd*.24, .08, .10), (.30, .55, .20)) for sd in (1, -1)]; pipe(A, [(0, -.42, .95), (0, -.46, 1.5)], [.2, .2], 12)
        pipe(B_, [(0, 0, .75), (0, 0, 1.0), (0, 0, 1.3), (0, 0, 1.5)], [.40, .46, .50, .40], 12); [pipe(B_, [(sd*.20, 0, .85), (sd*.25, .04, .5), (sd*.24, 0, .15)], [.24, .22, .20], 9) for sd in (1, -1)]; [pipe(B_, [(sd*.44, 0, 1.42), (sd*.72, .12, 1.12), (sd*.60, .50, 1.0)], [.18, .16, .14], 9) for sd in (1, -1)]
        for px, pz in ((0, 1.97), (.30, 2.02), (-.30, 2.02)): bmesh.ops.create_uvsphere(P, u_segments=14, v_segments=8, radius=.155 if not px else .10, matrix=Matrix.Translation((px, .315 if not px else .22, pz)))
        q = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(R(r), 4, "Z") @ Matrix.Scale(s, 4); ob("suit", A, brass).matrix_world = q; ob("canvas", B_, canvas).matrix_world = q; ob("port", P, port).matrix_world = q; lamp(q @ V((0, .9, 2)), 110, (1, .62, .25), .15); bm = bmesh.new(); t0 = q @ V((0, -.4, 1.2)); e = V((0, -34, 7)); pipe(bm, [t0.lerp(e, i/10)+V((math.sin(i*.8+x), 0, -2.4*math.sin(math.pi*i/10)*.6)) for i in range(11)], [.12+.06*i for i in range(11)], 9); ob("arm", bm, env("octopus", "#3a1630", "#7d3458", 1.4, .35, .7, .08))
    lamp((1.4, 1.6, 3.2), 190, (.62, .85, 1), .5); lamp((-1.6, -1.5, 2.4), 70, (.7, 1, .5), .4); person(lambda: kit(LOOK), stand, turn=-6); CAM = ((1.0, 5.4, 2.15), (-.3, -8, 1.95), 24)

def harbour():
    global CAM
    sky("#8fb1b8", "#27445c", .7); sun((48, 0, 142), 2.6, (1, .84, .62)); sun((40, 0, 320), .8, (.45, .7, 1)); pave = env("wet paving", "#27333c", "#4c5b63", 1.4, .22, .7, .04); ground(pave, 120, .05, .1, 60); wave(-110, 66, 62, 200, .95, ("#052a38", "#11697a", "#83d6d2")); walls = [env("town "+str(i), a, b, .8, .85, .7, .05) for i, (a, b) in enumerate((("#4a5f6d", "#6d8591"), ("#5d6570", "#8a9098"), ("#3c4f5c", "#5b7280"), ("#6f6a62", "#968f82")))]; roofs = [env("slate roof", "#1d2830", "#374650", 1.6, .35, .9, .05, stretch=(1, .3, 1)), env("copper roof", "#2c5a55", "#4f857b", 1.4, .5, .8, .05)]; glow, frame = lit("warm window", "#ffb95a", 5), env("frame", "#1b1f22", "#32393d", 2, .6, .4, .02)
    for sd in (-1, 1):
        for i in range(11): w, h = D.uniform(4, 5.4), D.uniform(6, 11)+i*.6; house(sd*(7.6+D.uniform(-.4, .5)+i*.12), 1-i*5.1, 0, w, 4.8, h, D.choice(walls), D.choice(roofs), glow, D.uniform(-4, 4), .5, frame)
        for i in range(9): house(sd*(15+D.uniform(0, 3)), -3-i*6.5, 3+i*.5, 5, 5, D.uniform(9, 15)+i*.7, D.choice(walls), D.choice(roofs), glow, D.uniform(-6, 6), .45, frame)
    bm = bmesh.new(); [cube(bm, (0, -40-i*.0, 0), (.1, .1, .1)) for i in range(1)]; ob("x", bm, frame); lean = Matrix.Translation((2.5, -44, 0)) @ Matrix.Rotation(R(15), 4, "Y")  # the clock tower that keeps falling
    for z, w, h, m in ((0, 7, 15, walls[1]), (15.2, 7.6, .8, frame), (16, 6.4, 7, walls[3])): bm = bmesh.new(); cube(bm, (0, 0, z+h/2), (w, w, h)); ob("clock tower", bm, m, False).matrix_world = lean
    bm = bmesh.new(); q = [bm.verts.new(p) for p in ((-3.7, -3.7, 23), (3.7, -3.7, 23), (3.7, 3.7, 23), (-3.7, 3.7, 23), (0, 0, 31))]; [bm.faces.new((q[i], q[(i+1) % 4], q[4])) for i in range(4)]; bm.faces.new(q[:4][::-1]); ob("spire", bm, roofs[1], False).matrix_world = lean; bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=2.5, matrix=Matrix.Translation((0, 3.26, 19.6)) @ Matrix.Rotation(R(90), 4, "X")); ob("face", bm, lit("clock", "#ffe2a8", 2.6)).matrix_world = lean; bm = bmesh.new(); cube(bm, (0, 3.34, 20.4), (.18, .06, 1.7)); cube(bm, (.55, 3.34, 19.6), (1.2, .06, .18)); ob("hands", bm, frame, False).matrix_world = lean
    for i in range(46): t = i/45; s = D.uniform(.35, 1.5)*(1.25-.6*t); bm = bmesh.new(); cube(bm, (0, 0, 0), (s*1.4, s, s*.8)); ob("masonry", bm, D.choice(walls), False, (D.uniform(-3.4, 3.4)*(1-.3*t)-2*t, -14-24*t+D.uniform(-2, 2), 1.6+13*t+D.uniform(-1.4, 1.4)), (D.uniform(-30, 30), D.uniform(-30, 30), D.uniform(0, 90)))
    eel, bel = env("eel", "#26352b", "#5e6d3a", .7, .3, .6, .06), env("eel mouth", "#7d2c35", "#a9474a", 1, .4, .4, .04); bm = bmesh.new(); pts = [V(p) for p in ((8, -16, 5.4), (5.2, -15.4, 6.0), (3.2, -14, 5.7), (1.9, -12.4, 4.7), (1.3, -10.9, 3.9))]; pipe(bm, pts, [.75, .85, .82, .80, .62], 14); pipe(bm, [pts[-1]+V((0, -.1, .22)), pts[-1]+V((-.2, 1.0, .35)), pts[-1]+V((-.3, 1.9, .22))], [.58, .46, .10], 12, .6); pipe(bm, [pts[-1]+V((0, -.1, -.2)), pts[-1]+V((-.15, .9, -.62)), pts[-1]+V((-.25, 1.6, -.78))], [.50, .38, .08], 12, .55); pipe(bm, [(-9, -24, 8), (-5.5, -25, 9.4), (-5.6, -28, 8.6), (-9, -29, 7)], [.9, .95, .95, .9], 14); ob("eel", bm, eel); bm = bmesh.new()
    for s in (1, -1): [pipe(bm, [pts[-1]+V((s*(.36-.05*k)-.12*k*.3, .35+k*.32, .10)), pts[-1]+V((s*(.34-.05*k)-.12*k*.3, .40+k*.32, -.20))], [.055, .004], 5) for k in range(5)]
    ob("teeth", bm, env("tooth", "#d8ceb0", "#f0ead6", 2, .4, .1, .01)); bm = bmesh.new(); [bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.11, matrix=Matrix.Translation(pts[-1]+V((s*.40-.05, .42, .50)))) for s in (1, -1)]; ob("eel eye", bm, lit("eel eye", "#e8ff7a", 5))
    bm = bmesh.new(); [(cube(bm, (sd*4.1, -y, 1.5), (.12, .12, 3)), cube(bm, (sd*4.1, -y, 3.1), (.34, .34, .06))) for y in (3, 10, 18, 27) for sd in (-1, 1)]; ob("posts", bm, frame, False); bm = bmesh.new(); [bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.16, matrix=Matrix.Translation((sd*4.1, -y, 2.88))) for y in (3, 10, 18, 27) for sd in (-1, 1)]; ob("bulbs", bm, glow); [lamp((sd*4.0, -y, 2.7), 170, (1, .70, .36), .2) for y in (3, 10, 18) for sd in (-1, 1)]
    person(lambda: kit(LOOK), stand, turn=8); CAM = ((1.0, 5.4, 2.15), (-.3, -8, 2.40), 24)

def glass():
    global CAM
    sky("#8fd6b4", "#e8ffdf", .32); sun((22, 0, 200), 3.0, (1, .97, .80)); sun((80, 0, 60), .7, (.4, .9, .8)); w = env("water wall", "#05332f", "#3fae8c", .12, .12, .8, .8, stretch=(1, 1, .16), glow=.34); bm = bmesh.new(); n = 90; rows = []
    for j in range(40): z = -14+j*1.9; rows.append([bm.verts.new((math.cos(math.tau*i/n)*(24+3*noise.noise(V((math.cos(math.tau*i/n)*2, math.sin(math.tau*i/n)*2, j*.06)))), -26+math.sin(math.tau*i/n)*(36+4*noise.noise(V((math.sin(math.tau*i/n)*3, i*.02, j*.05)))), z)) for i in range(n)])
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i])) for i in range(n)]
    ob("walls", bm, w); f = env("water floor", "#06423b", "#46ad8c", .22, .06, .6, .3, glow=.16); ground(f, 60, .5, .12, 2.5)
    m = bpy.data.materials.new("bubble"); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; out = next(q for q in N if q.type == "OUTPUT_MATERIAL"); lw = N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .28; gl = N.new("ShaderNodeEmission"); gl.inputs[0].default_value = (.82, 1, .90, 1); gl.inputs[1].default_value = 1.1; tr = N.new("ShaderNodeBsdfTransparent"); gs = N.new("ShaderNodeBsdfGlossy"); gs.inputs["Roughness"].default_value = .03; ad = N.new("ShaderNodeMixShader"); ad.inputs[0].default_value = .45; L.new(gl.outputs[0], ad.inputs[1]); L.new(gs.outputs[0], ad.inputs[2]); mx = N.new("ShaderNodeMixShader"); L.new(lw.outputs["Facing"], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(ad.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], out.inputs[0])
    try: m.surface_render_method = "BLENDED"
    except Exception: pass
    bm = bmesh.new()
    for x, y, z, r in ((-6.5, -13, 4.6, 3.0), (6.8, -17, 7.5, 3.8), (-3, -27, 11, 4.4), (9.5, -8, 2.2, 1.7), (-10, -22, 13, 3.0), (2.6, -9.5, 7.8, 1.2), (-4.2, -5.5, 1.5, .8), (12, -30, 15, 5)): bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=r, matrix=Matrix.Translation((x, y, z)))
    for _ in range(170): bmesh.ops.create_icosphere(bm, subdivisions=2, radius=D.uniform(.03, .32)**1.0, matrix=Matrix.Translation((D.uniform(-13, 13), D.uniform(-34, 0), D.uniform(.5, 20))))
    ob("bubbles", bm, m)
    # caught people: one dressed body, reused in several held gestures
    p = person(lambda: edmund(), lambda q: (q.turn("upperarm_l", -110, 30, 0), q.turn("lowerarm_l", -30, 0, 0), q.turn("upperarm_r", -40, -30, 0), q.turn("lowerarm_r", -60, 0, 0), q.turn("thigh_l", -40, 0, 0), q.turn("calf_l", 55, 0, 0), q.turn("thigh_r", 18, 0, 0), q.turn("calf_r", 30, 0, 0), q.turn("head", -22, 0, 12), q.turn("spine_02", -8, 0, 10))); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); pearl = env("caught", "#3f8f7c", "#d8efd2", 3, .35, .4, .01, glow=.28); joined = bmesh.new()
    for o in {q.name: q for q in p.parts}.values():
        if o.name.split(".")[0] in ("blade", "guard", "handle", "pommel", "crossbelt", "lamp", "lamp cap", "epaulette", "button"): o.hide_render = True; continue
        me = o.evaluated_get(dg).to_mesh(); joined.from_mesh(me); o.hide_render = True
    bmesh.ops.triangulate(joined, faces=joined.faces); src = ob("caught", joined, pearl); src.location = (0, 200, -90); dm = src.modifiers.new("d", "DECIMATE"); dm.ratio = .12
    def caught(loc, rot, s): o = bpy.data.objects.new("caught", src.data); C.objects.link(o); o.location, o.rotation_euler, o.scale = loc, [R(a) for a in rot], s; q = o.modifiers.new("d", "DECIMATE"); q.ratio = .12
    for i in range(38): sd = D.choice((-1, 1)); y = D.uniform(-26, -3.5); caught((sd*(2.6+D.uniform(0, 8)), y, D.uniform(.9, 9)*(1-.0*y)), (D.uniform(-22, 22), D.uniform(-18, 18), D.uniform(120, 240)), (D.choice((-1, 1))*1.0, 1, D.uniform(.8, 1.05)))
    lb = bmesh.new(); [cube(lb, (sd*3.6, -7-i*2, 2), (.12, .01, .08)) for i in range(1) for sd in (1, -1)]; ob("label", lb, env("paper", "#eee6cf", "#fff8e6", 2, .9, .1, .01), False); person(lambda: kit(LOOK), stand, turn=-5); CAM = ((1.0, 5.4, 2.15), (-.3, -8, 2.40), 24)

globals()[PLACE]()
S.render.engine = "BLENDER_EEVEE"; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.render.resolution_x, S.render.resolution_y = 1600, 900; S.render.resolution_percentage = 50 if DRAFT else 100; S.eevee.taa_render_samples = 12 if DRAFT else 40
try: S.eevee.use_raytracing = not DRAFT; S.eevee.shadow_ray_count = 1
except Exception: pass
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); C.objects.link(cam); S.camera = cam; cam.data.lens = CAM[2]; cam.data.clip_end = 2000; cam.location = CAM[0]; cam.rotation_euler = (V(CAM[1])-V(CAM[0])).to_track_quat("-Z", "Y").to_euler()
S.render.image_settings.file_format = "JPEG"; S.render.image_settings.quality = 90; S.render.filepath = os.path.join(HERE, "mocks", f"place_{PLACE}" + ("" if LOOK == "runner" else "_"+LOOK) + ".jpg"); bpy.ops.render.render(write_still=True); print("DONE", PLACE)
