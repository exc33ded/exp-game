"""What grows, lies and stands around on the sea floor.   blender -b --factory-startup -P build_nature.py [-- sheet out.png [name ...]]
Writes game/models/nature.glb. With "sheet" it draws the models next to Kit instead. Shapes and colours: reference.md.
Blender is z up; in the game +y is up and Blender's +y becomes -z."""
import bpy, bmesh, os, re, sys, math, random
from mathutils import Matrix, Vector, noise
V, R, S = Vector, math.radians, bpy.context.scene
C = S.collection
HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, "..", "game", "models")
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
src = open(os.path.join(HERE, "mock_places.py"), encoding="utf-8").read()
for f in ("ob", "pipe", "cube"): exec(re.search(rf"^def {f}\(.*?(?=^\S)", src, re.M | re.S).group(0), globals())  # the builders of the other props
sin, cos, tau, pi = math.sin, math.cos, math.tau, math.pi
m = bpy.data.materials.new("P"); m.use_nodes = True; m.use_backface_culling = False
made = {}

def lin(h): return [((c/12.92) if c <= .04045 else ((c+.055)/1.055)**2.4) for c in (int(h[i:i+2], 16)/255 for i in (1, 3, 5))]
def mix(a, b, k): return [x*(1-k)+y*k for x, y in zip(a, b)]
def step(a, b, x): x = max(0, min(1, (x-a)/(b-a))); return x*x*(3-2*x)
def ring(t, r, z=0): return V((r*cos(t), r*sin(t), z))

def keep(name, *parts):
    """Joins painted parts into one model of this name."""
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects: o.select_set(o in parts)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = parts[0]; o.name = o.data.name = name; o.data.color_attributes.active_color = o.data.color_attributes["Col"]; o.data.color_attributes.render_color_index = 0; made[name] = o

def done(bm, colour, smooth=True):
    """colour(position, normal) gives each corner its colour."""
    o = ob("part", bm, m, smooth); me = o.data; ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in me.vertices: ca.data[v.index].color = (*colour(v.co, v.normal), 1)
    return o

def two(a, b, scale=1.2, tip=None, hi=1.0, root=None):
    """Two mixed tones, a darker root and a brighter tip."""
    a, b = lin(a), lin(b); t = lin(tip) if tip else None; r = lin(root) if root else None
    def f(p, n):
        k = .5+(noise.noise(p*scale)*.6+noise.noise(p*scale*3.7)*.4)*1.3; c = mix(a, b, max(0, min(1, k)))
        if r: c = mix(r, c, step(0, .45, p.z/hi))
        return mix(c, t, step(.45, 1, p.z/hi)*.75) if t else c
    return f

# ---------- rock: layers of old reef, sand and weed on what faces up (the same three tones as shaders/sand.gdshader) ----------
TEAL, RUST, OCHRE = (.085, .20, .19), (.30, .17, .155), (.36, .33, .21); SAND, WEED = (.62, .52, .34), lin("#5f7d4c")
LAYER = 1.6
def band(z, p): return z/LAYER+noise.noise(V((p.x*.08, p.y*.08, z*.05+3)))*1.1
def ledge(z, p): f = band(z, p) % 1; return .5-abs(f-.35)*1.1 if f < .8 else -.25       # each layer bulges, with a groove under the next
def reef(top=SAND, foot=0.0, fine=1.0):
    def f(p, n):
        b = band(p.z*fine, p*fine); w = (math.sin(math.floor(b)*12.9898)*43758.5) % 1; g = b % 1
        c = mix(TEAL, RUST, step(.25, .75, w)); c = mix(c, OCHRE, .5) if w > .8 else c
        k = (.34+.52*step(0, .3, g))*(.95+.8*noise.noise(p*fine*1.1)+.4*noise.noise(p*fine*3.1)); c = [x*k for x in c]
        c = mix(c, WEED, .55*step(.15, .5, noise.noise(p*.45+V((9, 0, 0))))*step(-.1, .5, n.z))
        c = mix(c, top, step(.55, .85, n.z)*.9)
        return mix(c, SAND, .7*step(foot+1.0, foot, p.z)) if foot is not None else c
    return f
def rough(p, amp): return amp*(noise.noise(p*.32)*.9+noise.noise(p*.85)*.45+noise.noise(p*2.1)*.16)

def tower(name, high, rad, lean, seed, seg=18, per=1.7):
    """A sea stack: a pillar of layers, undercut near the foot, with a flat weedy crown."""
    bm = bmesh.new(); o = V((seed*17.0, seed*5.0, 0)); rows = []; n = int(high*per)
    for j in range(n+1):
        z = high*j/n; u = z/high; q = []
        for i in range(seg):
            a = tau*i/seg; d = ring(a, 1); p = d*rad+V((0, 0, z))
            r = rad*(1.22-.50*u+.35*max(0, .08-u)*8-.24*math.exp(-((u-.13)/.05)**2)+.30*noise.noise(V((u*4.5, seed, 0))))
            r *= .80+.34*abs(cos(a*1.5+seed+u*.7))-.20*max(0, 1-abs(((a*3/tau+seed*.37+.12*noise.noise(V((z*.25, seed, 5)))) % 1)-.5)*9)      # three faces, a cleft down each
            r += rough(p+o, rad*.42)+ledge(z, p)*rad*(.10+.42*max(0, noise.noise(p*.22+o)+.15)); r *= 1-.45*step(.95, 1, u)
            q.append(bm.verts.new(d*max(.3, r)+V((lean*u*u*high, 0, z-.8+(noise.noise(p*.7+o)*.5 if 0 < j < n else 0)))))
        rows.append(q)
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[i], a[(i+1) % seg], b[(i+1) % seg], b[i])) for i in range(seg)]
    c = bm.verts.new(sum((v.co for v in rows[-1]), V())/seg+V((0, 0, .35))); [bm.faces.new((rows[-1][i], rows[-1][(i+1) % seg], c)) for i in range(seg)]
    keep(name, done(bm, reef()))
for i, (h, r, l) in enumerate(((12, 2.3, .05), (20, 3.4, -.04), (30, 4.6, .035))): tower(f"stack{i}", h, r, l, i+2, 16+2*i, 1.9-.25*i)

def boulder(name, size, seed):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1); o = V((seed*11.0, 0, 0))
    for v in bm.verts:
        d = v.co.copy(); p = V((d.x*size.x, d.y*size.y, d.z*size.z)); big = max(size)
        q = p*(3/big); k = 1+rough(q*1.3+o, .27)+ledge(q.z*2.3, q*2)*(.05+.15*max(0, noise.noise(q*.9+o)+.2))-.16*max(0, 1-abs(noise.noise(q*.8+o*2))*9); v.co = V((p.x*k, p.y*k, p.z*(k if d.z < .5 else 1+(k-1)*.4)+size.z*.62))
    keep(name, done(bm, reef(fine=2.3)))
boulder("boulder0", V((1.75, 1.35, 1.15)), 1); boulder("boulder1", V((2.5, 1.9, 1.9)), 4)

def arch():
    bm = bmesh.new(); prev = None; n, seg = 34, 16
    for j in range(n+1):
        u = j/n; t = pi*u; side = abs(cos(t)); r = 1.35+.95*side**2.2; a = V((-cos(t), 0, sin(t))); c = V((a.x*(3.55+r), 0, a.z*(6.1+1.3)-.6*side**6))
        q = []
        for i in range(seg):
            k = tau*i/seg; w = r*(1+(.25 if cos(k) > 0 else 0)); d = a*cos(k)*w+V((0, sin(k)*r*1.15, 0)); p = c+d
            out = rough(p*1.3+V((40, 0, 0)), 1.0)+ledge(p.z*1.4, p)*.55; out *= .35 if cos(k) < -.3 else 1       # smoother inside, so that the opening stays open
            q.append(bm.verts.new(p+d.normalized()*out))
        if prev: [bm.faces.new((prev[i], prev[(i+1) % seg], q[(i+1) % seg], q[i])) for i in range(seg)]
        prev = q
    keep("arch0", done(bm, reef(fine=1.4)))
arch()

def ridge(name, high, seed):
    """A far range: one sheet, seen from -y (in the game: from +z). Haze already lies in its colours towards the foot."""
    bm = bmesh.new(); nx, nz = 44, 13; g = []
    peak = lambda x: high*(.50+.34*noise.noise(V((x*.055, seed*9.0, 0)))+.30*abs(noise.noise(V((x*.13, seed*4.0, 2))))+.22*math.exp(-((x-(6 if seed == 1 else -8))/9)**2))*step(31, 17, abs(x))
    for i in range(nx+1):
        x = -30+60*i/nx; h = max(.4, peak(x)); col = []
        for j in range(nz+1):
            u = j/nz; z = h*u; p = V((x, 0, z)); f = noise.noise(V((x*.22, z*.06, seed)))*3.2+abs(noise.noise(V((x*.5, z*.1, seed+5))))*1.8
            col.append(bm.verts.new((x, -(1-u)**1.35*high*.42+f*(1-u*.6)-ledge(z*.55, p)*1.1, z-.6)))
        g.append(col)
    for a, b in zip(g, g[1:]): [bm.faces.new((a[j], b[j], b[j+1], a[j+1])) for j in range(nz)]
    base = reef(foot=None); keep(name, done(bm, lambda p, n: mix(base(p*.6, n), lin("#4f9c94"), .30+.35*step(high*.5, 0, p.z))))
ridge("ridge0", 22, 1); ridge("ridge1", 34, 2)

# ---------- what grows ----------
def blade(bm, foot, d, long, wide, bend, twist=0.0, segs=3):
    side = V((-d.y, d.x, 0)); side = (side*cos(twist)+d*sin(twist)); prev = None
    for j in range(segs+1):
        u = j/segs; c = foot+V((0, 0, long*u*(1-.25*bend*u)))+d*long*bend*u*u*.75; w = wide*(1-.35*u)
        if j == segs: bm.faces.new((prev[0], prev[1], bm.verts.new(c))); break
        q = (bm.verts.new(c-side*w), bm.verts.new(c+side*w))
        if prev: bm.faces.new((prev[0], prev[1], q[1], q[0]))
        prev = q
for i, (n, h, a, b, t) in enumerate(((11, .55, "#35783f", "#6da548", "#cfdc6a"), (11, .85, "#276654", "#4a9c70", "#b4e08a"), (11, 1.12, "#566a26", "#8f9f3a", "#e2d56e"))):
    d = random.Random(i); bm = bmesh.new()
    for k in range(n): t_ = k*2.4+d.uniform(-.3, .3); u = ring(t_, 1); blade(bm, u*d.uniform(.02, .17), u, h*d.uniform(.6, 1.0), h*.045+.016, d.uniform(.15, .75), d.uniform(-.6, .6))
    keep(f"grass{i}", done(bm, two(a, b, 2, t, h, "#17342c")))

for i, (n, h, a, b, t) in enumerate(((7, .75, "#7a3a2c", "#b5603a", "#efb06a"), (9, 1.2, "#1f5a50", "#37897a", "#a6dcae"))):
    d = random.Random(i+5); bm = bmesh.new()
    for k in range(n):
        u = ring(tau*k/n+d.uniform(-.25, .25), 1); s = V((-u.y, u.x, 0)); l = h*d.uniform(.75, 1.05); at = lambda q: V((0, 0, l*(1.75*q-.95*q*q)))+u*l*(.12*q+.66*q*q); N = 10
        for j in range(N):
            p, q = at(j/N), at((j+1)/N); w = l*.20*sin(pi*min(1, (j+1.2)/(N+1.6)))**.6
            for e in (1, -1): bm.faces.new([bm.verts.new(x) for x in (p, p.lerp(q, .72), p.lerp(q, 1.5)+s*e*w-V((0, 0, .03*l)))])      # a leaflet to each side
            bm.faces.new([bm.verts.new(x) for x in (p-s*.012, p+s*.012, q)])
    keep(f"fern{i}", done(bm, two(a, b, 2, t, h, "#1c2f2c")))

def fan(name, high, seed, a, b, tip):
    """A sea fan: everything branches in one flat plane into a close lace with a round, lobed edge. Twigs are flat ribbons."""
    d = random.Random(seed); bm = bmesh.new(); pipe(bm, [(0, 0, -.12), (0, 0, high*.14)], [high*.034, high*.024], 5); full = set()
    tips = [(V((0, 0, high*.13)), k, high*.085, high*.021) for k in (-1.2, -.72, -.25, .22, .70, 1.17)]
    while tips:     # all twigs grow at the same pace, and none where another already is
        d.shuffle(tips); new = []
        for p, ang, l, w in tips:
            q = p+V((sin(ang)*l, 0, cos(ang)*l)); q.y = .10*high*sin(q.x*2.6/high)+d.uniform(-.01, .01); s = V((cos(ang), .25, -sin(ang)))*w
            cell = (round(q.x/high*21), round(q.z/high*21))
            if q.z < high*.10 or V((q.x*1.25, 0, q.z)).length > high*(.93+.07*sin(math.atan2(q.x, q.z)*7+seed)) or cell in full: continue
            full.add(cell); bm.faces.new([bm.verts.new(v) for v in (p-s, p+s, q+s*.8, q-s*.8)])
            new += [(q, ang*.93+k*d.uniform(.8, 1.2), l*.95, max(high*.009, w*.82)) for k in (d.choice((-.08, .08)), -.55, .55)]
        tips = new
    keep(name, done(bm, two(a, b, 2.5, tip, high)))
fan("fan0", 1.05, 2, "#8c2f5a", "#c95878", "#f2a8b0"); fan("fan1", 1.75, 7, "#c0641f", "#e59a3c", "#ffdf9a")

def tubes(name, spots, a, b, lip):
    parts = []
    for x, y, h, r, lx, ly in spots:
        bm = bmesh.new(); sides = 9; rows = []
        prof = [(0, .74), (.16, .82), (.33, .96), (.50, .98), (.66, 1.04), (.82, 1.04), (.95, 1.16), (1.0, 1.02), (.95, .74), (.62, .55)]
        for u, k in prof:
            q = []
            for i in range(sides): t = tau*i/sides; w = r*k*(1+.10*noise.noise(V((cos(t)*2+x*9, sin(t)*2, u*4)))+.34*noise.noise(V((cos(t)*2.6+x*7, sin(t)*2.6, u*h*5+x)))); q.append(bm.verts.new(V((x*(.55+.6*u)+lx*u*u*h, y*(.55+.6*u)+ly*u*u*h, h*u-.06))+ring(t, w)))
            rows.append(q)
        for p, q in zip(rows, rows[1:]): [bm.faces.new((p[i], p[(i+1) % sides], q[(i+1) % sides], q[i])) for i in range(sides)]
        bm.faces.new(rows[-1]); o = done(bm, two(a, b, 3, lip, h, "#2a3a3c")); dark = lin("#3a2030"); at = 0
        for v in o.data.vertices:
            if v.index >= sides*8: o.data.color_attributes["Col"].data[v.index].color = (*dark, 1)       # down inside
        parts.append(o)
    keep(name, *parts)
tubes("tube0", ((0, 0, .85, .13, .05, 0), (.22, .08, .58, .11, .3, .1), (-.2, .10, .66, .11, -.28, .12), (.04, -.2, .42, .10, .05, -.4), (-.14, -.16, .30, .08, -.3, -.3)), "#b98a1e", "#e6bd3c", "#fff0a0")
tubes("tube1", ((0, 0, 1.6, .20, -.04, .02), (.34, .06, 1.22, .18, .16, .03), (-.32, .14, 1.32, .17, -.16, .06), (.10, -.32, .86, .16, .08, -.22), (-.24, -.24, .60, .14, -.2, -.24), (.30, .36, .52, .13, .25, .28)), "#5b3f86", "#8f6bb8", "#e3c4ee")

d = random.Random(3); bm = bmesh.new(); pipe(bm, [(0, 0, -.05), (0, 0, .10), (0, 0, .17)], [.13, .10, .15], 9); foot = done(bm, two("#8a3b30", "#c0604a", 5)); bm = bmesh.new()
for k in range(26): t = k*2.4; u = ring(t, 1); r = .14*math.sqrt((k+.5)/26); h = d.uniform(.17, .25); pipe(bm, [u*r+V((0, 0, .16)), u*(r+.05+r*.5)+V((0, 0, .16+h*.65)), u*(r+.05+r*1.1)+V((0, 0, .16+h))], [.020, .017, .010], 3)
keep("anemone0", foot, done(bm, two("#d8765a", "#f0a27a", 4, "#fff0d0", .42)))

# ---------- litter ----------
d = random.Random(8); parts = []
for k in range(9):
    at = V((d.uniform(-.55, .55), d.uniform(-.55, .55), 0)); s = d.uniform(.06, .12); a0 = d.uniform(0, tau); bm = bmesh.new()
    if k % 3: # a scallop: a ribbed fan, a little domed
        hinge = bm.verts.new(at+V((0, 0, .015))); q = [bm.verts.new(at+ring(a0+R(-68+136*i/6), s*(1+.12*(i % 2)), .012+s*(.32 if i % 2 else .20))) for i in range(7)]; [bm.faces.new((hinge, q[i], q[i+1])) for i in range(6)]
        parts.append(done(bm, two(*(("#d9a27c", "#f3d9bd") if k % 2 else ("#b8687a", "#eab9b4")), 20), False))
    else: # a whelk
        u = ring(a0, 1); pipe(bm, [at+u*s*1.3*j/3+V((0, 0, s*.35*(1-j/4))) for j in range(4)], [s*.18, s*.48, s*.30, s*.04], 6); parts.append(done(bm, two("#c9a874", "#f0e2c0", 20)))
keep("shells0", *parts)
d = random.Random(4); parts = []
for k in range(15):
    s = d.uniform(.035, .13); at = V((d.gauss(0, .36), d.gauss(0, .36), s*.25)); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=s)
    for v in bm.verts: v.co = V((v.co.x*1.25, v.co.y, v.co.z*.62))*(1+.35*noise.noise(v.co*9+at*5))+at
    parts.append(done(bm, two(*d.choice((("#4a6764", "#7d958b"), ("#7c5a4c", "#a98672"), ("#8b8468", "#c2b792"))), 9)))
keep("pebbles0", *parts)

# ---------- what people left ----------
WOOD, OLD, IRON, ROPE = ("#3d3a30", "#75705a"), ("#33443f", "#6c7d72"), ("#3a3230", "#7a4d38"), ("#8a7040", "#b89a5e")
def beams(items, cols, weed=True):
    bm = bmesh.new(); [pipe(bm, p, r, 4) for p, r in items]; base = two(*cols, 1.7)
    return done(bm, lambda p, n: mix(base(p, n), WEED, .5*step(.2, .7, n.z)*step(-.1, .35, noise.noise(p*.9))) if weed else base(p, n), False)

bm = bmesh.new(); n, seg = 12, 10; prev = None
for j in range(n+1):
    u = j/n; c = V((-3+6*u, .22*sin(u*4), .36+.10*sin(u*6))); r = .46-.17*u+(.16 if j == 0 else 0); q = [bm.verts.new(c+V((.10*noise.noise(V((k*3.1, j, 0))) if j in (0, n) else 0, cos(tau*k/seg), sin(tau*k/seg)))*r*(1+.22*noise.noise(V((k*1.7, j*.6, 1)))+.05*(k % 2))) for k in range(seg)]
    if prev: [bm.faces.new((prev[k], prev[(k+1) % seg], q[(k+1) % seg], q[k])) for k in range(seg)]
    prev = q
    if j in (0, n): # a hollow end
        i_ = [bm.verts.new(c+V((.35 if j == 0 else -.25, 0, 0))+(v.co-c)*.62) for v in q]; [bm.faces.new((q[k], q[(k+1) % seg], i_[(k+1) % seg], i_[k])) for k in range(seg)]; bm.faces.new(i_)
for x, a, l in ((-1.2, .9, .8), (.6, 2.3, .95), (1.7, 1.2, .55)): u = V((.35, cos(a), sin(a))); pipe(bm, [V((x, 0, .4)), V((x, 0, .4))+u*l*.6, V((x, 0, .45))+u*l+V((.15, 0, .05))], [.17, .12, .10], 6)
base = two("#3a2f27", "#7a6550", 1.6); keep("log0", done(bm, lambda p, n: mix(base(p, n), WEED, .75*step(.25, .8, n.z)*step(-.25, .3, noise.noise(p*1.1)))))

items = [([(-4.6, 0, .05), (-2, 0, -.05), (2, 0, .0), (4.4, 0, .45), (5.0, 0, 1.6)], [.26, .28, .28, .24, .16])]; d = random.Random(6)
for i in range(8):
    x = -4.0+i*1.08; full = sin(pi*(i+1.6)/10.2)
    for s in (1, -1):
        cut = {(1, 1): .60, (2, 1): .42, (2, -1): .85, (4, -1): .55, (5, 1): .88, (6, 1): .30, (6, -1): .74, (7, -1): .5}.get((i, s), 1.0); p = []; lean = d.uniform(-.10, .42)
        for j in range(8): u = j/7*cut; p.append(V((x+lean*u*u*1.6+d.uniform(-.02, .02), s*2.15*full*sin(min(1, u*1.25)*pi/2)**.8*(1-.12*max(0, u-.6)*2.5), 5.1*u**1.55*(.72+.28*full))))
        items.append((p, [.19-.085*j/7 for j in range(8)]))
for s, z, a, b in ((1, 1.2, -3.2, -.2), (-1, .9, -3.6, 1.6), (-1, 2.2, -1.6, 2.2), (1, .55, .6, 3.4)): y = s*(1.70+.16*z); items.append(([(a, y*.97, z), ((a+b)/2, y*1.05, z+.02), (b, y*.95, z-.06)], [.12, .13, .11]))
keep("ribs0", beams(items, OLD))

items = []; H = 6
for x in (-1, 1):
    for y in (-1, 1): items.append(([(x*1.95, y*1.95, -.5), (x*1.85, y*1.85, H-.1)], [.17, .15]))
for z in (1.9, 3.9, H-.22):
    k = 1.95-.10*z/H
    for s in (-1, 1): items += [([(-k-.25, s*k, z), (k+.25, s*k, z+.03)], [.12, .12]), ([(s*k, -k-.25, z+.16), (s*k, k+.25, z+.13)], [.12, .12])]
for s in (-1, 1): items += [([(-1.9*s, s*2.0, .1), (1.85*s, s*1.95, 3.8)], [.085]*2), ([(s*2.0, 1.85*s, 1.95), (s*1.95, -1.85*s, 5.7)], [.085]*2)]
a = beams(items, WOOD); bm = bmesh.new()
for x in (-1, 1):
    for y in (-1, 1): [pipe(bm, [(x*(1.95-.1*z/H), y*(1.95-.1*z/H), z-.14), (x*(1.95-.1*z/H), y*(1.95-.1*z/H), z+.26)], [.25, .25], 7) for z in (1.9, 3.9, 5.7)]
keep("scaffold0", a, done(bm, two(*ROPE, 9)))

bm = bmesh.new(); L, W, wire = .30, .13, .045
for i in range(13):
    z = -.24-i*.455; a = i*pi/2+.12*sin(i*2.3); s = V((cos(a), sin(a), 0)); p = [s*W*cos(tau*(k+.5)/8)+V((0, 0, z+(L-W*.4 if sin(tau*(k+.5)/8) > .01 else -(L-W*.4) if sin(tau*(k+.5)/8) < -.01 else 0)*1.0*.6+W*sin(tau*(k+.5)/8)))for k in range(8)]; rows = []
    for k in range(8):
        t = (p[(k+1) % 8]-p[k-1]).normalized(); b = s.cross(V((0, 0, 1))); c = t.cross(b); rows.append([bm.verts.new(p[k]+(b*cos(tau*j/4)+c*sin(tau*j/4))*wire) for j in range(4)])
    for k in range(8): [bm.faces.new((rows[k][j], rows[k][(j+1) % 4], rows[(k+1) % 8][(j+1) % 4], rows[(k+1) % 8][j])) for j in range(4)]
keep("chain0", done(bm, two(*IRON, 3)))

def turned(prof, sides=10, at=(0, 0, 0)):
    bm = bmesh.new(); rows = [[bm.verts.new(V(at)+ring(tau*k/sides, max(r, .001), z)) for k in range(sides)] for r, z in prof]
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[k], a[(k+1) % sides], b[(k+1) % sides], b[k])) for k in range(sides)]
    bm.faces.new(rows[0]); bm.faces.new(rows[-1]); return bm
iron = turned([(.05, -.22), (.17, -.32), (.19, -.36), (.13, -.36)], 8); [pipe(iron, [ring(tau*(k+.5)/4, .15, -.35), ring(tau*(k+.5)/4, .15, -.70)], [.014]*2, 4) for k in range(4)]
pipe(iron, [(0, 0, 0), (0, 0, -.23)], [.014, .014], 4); pipe(iron, [(.05*cos(tau*k/8), 0, -.03+.05*sin(tau*k/8)) for k in range(9)], [.012]*9, 4)
glass = done(turned([(.09, -.36), (.125, -.44), (.125, -.62), (.09, -.70)], 8), lambda p, n: mix(lin("#ffb838"), (1, .93, .62), step(.16, .02, abs(p.z+.53))))
keep("lantern0", done(iron, two(*IRON, 9)), done(turned([(.13, -.70), (.18, -.70), (.18, -.75), (.10, -.79)], 8), two(*IRON, 9)), glass)

parts = []
for at, s, turn, cols in (((-.55, 0, .45), .90, 8, WOOD), ((.52, .12, .38), .76, -14, OLD), ((-.10, .05, 1.18), .56, 31, WOOD)):
    bm = bmesh.new(); cube(bm, at, (s*.92,)*3, turn); parts.append(done(bm, two("#5a4a36", "#8f7a58", 2.5), False)); bm = bmesh.new(); M = Matrix.Translation(V(at)) @ Matrix.Rotation(R(turn), 4, "Z"); h = s*.47
    for a, b in ((x, y) for x in (-1, 1) for y in (-1, 1)): # battens along all twelve edges
        for p, q in (((a, b, -1), (a, b, 1)), ((a, -1, b), (a, 1, b)), ((-1, a, b), (1, a, b))): pipe(bm, [M @ (V(p)*h), M @ (V(q)*h)], [s*.075]*2, 4)
    parts.append(done(bm, two(*cols, 2.5), False))
barrel = turned([(.24, 0), (.30, .16), (.33, .42), (.30, .68), (.24, .84), (.20, .80)], 10, (.62, -.72, 0)); parts.append(done(barrel, two("#5d4630", "#94744c", 4)))
hoops = bmesh.new(); [pipe(hoops, [(.62, -.72, z), (.62, -.72, z+.06)], [r, r], 10) for z, r in ((.14, .315), (.62, .322))]; parts.append(done(hoops, two(*IRON, 5)))
keep("crates0", *parts)

bm = bmesh.new(); nx, nz = 9, 6
def knot(i, j): x = -2+4*i/nx; u = j/nz; top = 3-.55*sin(pi*i/nx); return V((x*(1-.10*u), .22*sin(i*1.3+.5)*u+.18*u*u, top*(1-u)+.05+.10*sin(i*1.7)*u))
for i in range(nx+1): pipe(bm, [knot(i, j) for j in range(nz+1)], [.020]*(nz+1), 3)
for j in range(nz+1): pipe(bm, [knot(i, j) for i in range(nx+1)], [.045 if j == 0 else .020]*(nx+1), 3)
floats = bmesh.new()
for i in (1, 3, 6, 8): bmesh.ops.create_icosphere(floats, subdivisions=2, radius=.13, matrix=Matrix.Translation(knot(i, 0)+V((0, -.10, -.05))))
keep("net0", done(bm, two(*ROPE, 3)), done(floats, two("#c2542b", "#ee8a4a", 6)))

bm = bmesh.new(); nose = bm.verts.new((0, .17, 0)); rows = [[bm.verts.new(V((x*w, y, z*h))) for x, z in ((1, 0), (0, 1), (-1, 0), (0, -1))] for y, w, h in ((.06, .030, .055), (-.06, .022, .042))]; end = bm.verts.new((0, -.13, 0))
for k in range(4): n_ = (k+1) % 4; bm.faces.new((nose, rows[0][k], rows[0][n_])); bm.faces.new((rows[0][k], rows[1][k], rows[1][n_], rows[0][n_])); bm.faces.new((rows[1][k], end, rows[1][n_]))
tail = bm.verts.new((0, -.12, 0)); mid = bm.verts.new((0, -.175, 0)); [bm.faces.new((tail, mid, bm.verts.new((0, -.23, s*.07)))) for s in (1, -1)]; bm.faces.new([bm.verts.new(p) for p in ((0, .05, .05), (0, -.05, .04), (0, -.05, .085))])
keep("fish0", done(bm, lambda p, n: mix(lin("#f2e3b8"), lin("#e8842c") if abs(p.y-.02) > .055 else lin("#2c6f86"), step(-.05, .02, p.z)*.9)))

# ---------- out ----------
tris = {n: sum(len(p.vertices)-2 for p in o.data.polygons) for n, o in made.items()}
for n, o in made.items():
    b = [V(c) for c in o.bound_box]; lo, hi = [min(c[i] for c in b) for i in range(3)], [max(c[i] for c in b) for i in range(3)]; print("%-10s %5d tris   x %6.2f..%5.2f   z %6.2f..%5.2f   up %6.2f..%5.2f" % (n, tris[n], lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
a = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
if not a:
    fn = os.path.join(MODELS, "nature.glb"); bpy.ops.export_scene.gltf(filepath=fn, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("EXPORTED", len(made), "models,", sum(tris.values()), "triangles,", os.path.getsize(fn)//1024, "KB")
else:
    names = a[2:] or list(made); x = 0.0
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "kit.glb")); kit = [o for o in bpy.data.objects if o not in before]
    for n, o in made.items():
        if n not in names: o.hide_render = True; continue
        w = o.dimensions.x; low = min(c[0] for c in o.bound_box); o.location.x = x-low; x += w+max(.35, w*.12)
        if n == "fish0": o.location.z = 1.2; o.rotation_euler.z = R(60)
        if n in ("chain0", "lantern0"): o.location.z = o.dimensions.z
    for o in kit:
        if o.parent is None: o.location.x = -.9
    top = max(made[n].dimensions.z for n in names); wide = x+1.6; S.render.engine = "BLENDER_WORKBENCH"; S.display.shading.light = "STUDIO"; S.display.shading.color_type = "VERTEX"; S.display.shading.show_shadows = True; S.display.shading.show_cavity = True
    S.world = S.world or bpy.data.worlds.new("w"); S.world.color = (.30, .55, .50); S.view_settings.view_transform = "Standard"
    cd = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", cd); C.objects.link(cam); S.camera = cam; cd.type = "ORTHO"; cd.ortho_scale = wide; cd.clip_end = 900
    e = R(80); cam.rotation_euler = (e, 0, 0); mid = V(((x-1.6)/2, 0, top/2)); cam.location = mid+V((0, -sin(e), cos(e)))*200
    S.render.resolution_x = 1600; S.render.resolution_y = max(260, min(1000, int(1600*(top*1.25+.3)/wide))); S.render.filepath = os.path.abspath(a[1]); bpy.ops.render.render(write_still=True)
