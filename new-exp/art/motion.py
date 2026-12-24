"""Movement control for Kit's skeleton. Poses are written as goals (palm here, blade that way, ball of the foot there);
the arm and leg bones are solved to reach them, and fingers curl until they touch what they hold.
Units: metres in the standing character's own space, facing -Y, Z up. For hands and feet X is measured OUTWARD on both sides."""
import json, math, os
from mathutils import Vector as V, Matrix, Quaternion
HERE = os.path.dirname(os.path.abspath(__file__)); R = math.radians
FINGERS = ("index", "middle", "ring", "pinky")
def E(x=0, y=0, z=0): return Matrix.Rotation(R(x), 3, "X") @ Matrix.Rotation(R(y), 3, "Y") @ Matrix.Rotation(R(z), 3, "Z")
def basis(a, b):  # orthonormal frame: first axis exactly a, second as close to b as possible
    a = a.normalized(); b = (b-a*a.dot(b)).normalized(); return Matrix((a, b, a.cross(b))).transposed()
def slerp(a, b, t): return a.to_quaternion().slerp(b.to_quaternion(), t).to_matrix()
def smooth(a, b, x): x = max(0, min(1, (x-a)/(b-a))); return x*x*(3-2*x)

def pchip(ks, t, loop=0):
    """Smooth curve through keys that never overshoots them, so a hand that must stop on a hilt stops on it."""
    if len(ks) == 1: return ks[0][1]
    if loop: ks = [(k-loop, v) for k, v in ks]+ks+[(k+loop, v) for k, v in ks]
    if t <= ks[0][0]: return ks[0][1]
    if t >= ks[-1][0]: return ks[-1][1]
    i = max(j for j in range(len(ks)-1) if ks[j][0] <= t); n = len(ks); h = lambda j: ks[j+1][0]-ks[j][0]; H = h(i); u = (t-ks[i][0])/H; out = []
    for c in range(len(ks[0][1])):
        d = lambda j: (ks[j+1][1][c]-ks[j][1][c])/h(j)
        def m(j):
            if j == 0 or j == n-1: return 0
            a, b = d(j-1), d(j)
            if a*b <= 0: return 0
            w1, w2 = 2*h(j)+h(j-1), h(j)+2*h(j-1); return (w1+w2)/(w1/a+w2/b)
        p, q = ks[i][1][c], ks[i+1][1][c]; out.append(p*(1+2*u)*(1-u)**2+m(i)*H*u*(1-u)**2+q*u*u*(3-2*u)+m(i+1)*H*u*u*(u-1))
    return tuple(out)

class Human:
    """Real movement (human.npz, made by library.py from Quaternius' CC0 library) turned for Kit's bones. The two figures rest
    differently, one in a T pose and one with hanging arms, so each bone is first laid along the other's: A is that turn."""
    def __init__(self, body):
        import numpy as np
        z = np.load(os.path.join(HERE, "human.npz")); self.i = {str(n): i for i, n in enumerate(z["bones"])}; self.clips = {k: z[k] for k in z.files if k not in ("bones", "rest")}; h = body.h
        self.steps = {}; self.rest = r = {n: V([float(x) for x in z["rest"][i]]) for n, i in self.i.items()}; leg = lambda q: (q["calf_l"]-q["thigh_l"]).length+(q["foot_l"]-q["calf_l"]).length; self.k = leg(h)/leg(r); self.A = {}
        for s, m in (("l", 1), ("r", -1)):
            u, l, a, f, b = (x+s for x in ("upperarm_", "lowerarm_", "hand_", "foot_", "ball_")); hk = (h[l]-h[u]).cross(h[a]-h[l]); hh = V((0, 0, -m))
            self.A[u] = basis(r[l]-r[u], hh) @ basis(h[l]-h[u], hk).inverted(); self.A[l] = basis(r[a]-r[l], hh) @ basis(h[a]-h[l], hk).inverted()
            self.A[a] = basis(V((m, 0, 0)), V((0, 0, -1))) @ basis(body.hand[s]["al"], body.hand[s]["palm"]).inverted(); up = V((0, 0, 1)); flat = lambda q: V((q[b].x-q[f].x, q[b].y-q[f].y, 0))
            self.A[f] = self.A[b] = basis(up, flat(r)) @ basis(up, flat(h)).inverted()
    def length(self, c): return (len(self.clips[c])-1)/30
    def at(self, c, t):
        f = self.clips[c]; n = len(f)-1; x = t*30 % n if c.endswith("_Loop") or c == "Sword_Idle" else max(0, min(n, t*30)); i = min(int(x), n-1); u = x-i; out = {}
        for b, j in self.i.items(): a, d = f[i, j].tolist(), f[i+1, j].tolist(); out[b] = (slerp(Matrix((a[0:3], a[3:6], a[6:9])), Matrix((d[0:3], d[3:6], d[6:9])), u), V(a[9:]).lerp(V(d[9:]), u))
        return out
    def mix(self, src):
        """src: [(clip, moment, share)]"""
        out, w = self.at(*src[0][:2]), src[0][2]
        for c, t, v in src[1:]:
            w += v
            if v > 0: b = self.at(c, t); out = {n: (slerp(q[0], b[n][0], v/w), q[1].lerp(b[n][1], v/w)) for n, q in out.items()}
        return {n: (q[0] @ self.A.get(n, Matrix.Identity(3)), q[1]) for n, q in out.items()}

    def slide(self, c, s, p, travel):
        """How far the foot must be moved at share p of the round, so that while it stands it goes back exactly travel per round."""
        N = 240; T = self.length(c); key = (c, s)
        if key not in self.steps:
            q = [self.at(c, T*i/N)["ball_"+s][1] for i in range(N)]; on = [v.z < .05 for v in q]; a = next(i for i in range(N) if on[i] and not on[i-1]); e = a
            while on[(e+1) % N]: e += 1
            self.steps[key] = (a, e, [q[(a+i) % N].y for i in range(e-a+1)])
        a, e, y = self.steps[key]; i = (p*N-a) % N; n = e-a; err = lambda j: y[n//2]+travel*(j-n//2)/N-(y[int(j)]+(y[min(n, int(j)+1)]-y[int(j)])*(j-int(j)))
        return err(i) if i <= n else err(n)*(1-smooth(0, .16, (i-n)/N))+err(0)*(1-smooth(0, .16, (N-i)/N))

class Body:
    def __init__(self, bones, frames):
        """bones: name -> (parent, head, tail, 3x3 rest)."""
        self.b = bones; self.order = list(bones); self.h = {k: v[1] for k, v in bones.items()}; self.t = {k: v[2] for k, v in bones.items()}
        S = Matrix(frames["sword_in_hand"]); self.S0 = S; self.hip = Matrix(frames["sword_at_hip"]); self.rad = frames["handle_radius"]; self.log = []; self.now = ""; self.turn, self.arm, self.roll = {}, {}, {}
        self.hand = {}; self.wrap = {}; self.open = {}; self.fist = {}
        for s in "lr":
            m = 1 if s == "l" else -1; mir = lambda v: V((v.x*(m*-1), v.y, v.z))
            c, d, palm = mir(S.translation), mir(S.to_3x3().col[0]), mir(S.to_3x3().col[1]); al = (self.h["index_01_"+s]+self.h["pinky_01_"+s])/2-self.h["hand_"+s]; al = (al-d*al.dot(d)).normalized(); al = (al-palm*al.dot(palm)).normalized()
            self.hand[s] = dict(c=c, d=d, palm=palm, al=al, rest=basis(d, al)); self._fingers(s)
        self.human = Human(self)
    def seg(self, a, b, o, d):  # shortest distance from segment ab to the line o,d
        return min(((q-o)-d*(q-o).dot(d)).length for q in (a.lerp(b, k/6) for k in range(7)))
    def _fingers(self, s):
        """Solve the grip: each joint closes until that part of the finger rests on the handle."""
        H = self.hand[s]; o, d, palm, al = H["c"], H["d"], H["palm"], H["al"]; ax = al.cross(palm).normalized(); W, O = {}, {}; self.contact = getattr(self, "contact", {})
        for n, f in enumerate(FINGERS):
            r = self.rad+(.0085, .009, .0085, .0075)[n]; D = Matrix.Identity(3); head = self.h[f"{f}_01_{s}"].copy(); gaps = []
            for i in (1, 2, 3):
                b = f"{f}_0{i}_{s}"; v = self.t[b]-self.h[b]; best = 0; lim = (95, 110, 80)[i-1]
                for a in range(0, lim):
                    best = a; tail = head+Matrix.Rotation(R(a), 3, ax) @ D @ v
                    if self.seg(head.lerp(tail, .35), tail, o, d) <= r and a > 4: break
                D = Matrix.Rotation(R(best), 3, ax) @ D; W[b] = D.copy(); head = head+D @ v; gaps.append(self.seg(head, head, o, d)-r)
            self.contact[f+"_"+s] = gaps
            sp = (7, 1, -5, -11)[n]*(1 if s == "r" else 1)
            for i in (1, 2, 3): O[f"{f}_0{i}_{s}"] = Matrix.Rotation(R(sp), 3, palm if s == "l" else -palm) @ Matrix.Rotation(R((-10, -16, -20)[i-1]), 3, ax)
        # thumb: pulled round the near side to close over the fingers
        T = [f"thumb_0{i}_{s}" for i in (1, 2, 3)]; goal = o+d*.030+(palm*.55-al*.80).normalized()*(self.rad+.009); D = {b: Matrix.Identity(3) for b in T}
        def chain():
            p = [self.h[T[0]].copy()]
            for b in T: p.append(p[-1]+D[b] @ (self.t[b]-self.h[b]))
            return p
        for _ in range(60):
            for i in (2, 1, 0):
                p = chain(); a, b = (p[3]-p[i]).normalized(), (goal-p[i]).normalized(); q = a.rotation_difference(b); q = Quaternion(q.axis, min(q.angle, R(4))).to_matrix() if q.angle > 1e-5 else Matrix.Identity(3)
                for j in range(i, 3): D[T[j]] = q @ D[T[j]]
                lim = R((55, 62, 75)[i]); q2 = D[T[i]].to_quaternion()
                if q2.angle > lim: fix = Quaternion(q2.axis, lim).to_matrix() @ D[T[i]].inverted(); [D.__setitem__(T[j], fix @ D[T[j]]) for j in range(i, 3)]
        self.contact["thumb_"+s] = [(chain()[3]-goal).length]
        for i, b in enumerate(T): W[b] = D[b]; O[b] = Matrix.Rotation(R((-10, -14, -16)[i]), 3, palm.cross(al))
        self.wrap[s], self.open[s] = W, O
        self.fist[s] = dict(W, **{f"{f}_0{i}_{s}": Matrix.Rotation(R((66, 150, 205)[i-1]+(0, 2, 4, 6)[n]), 3, ax) for n, f in enumerate(FINGERS) for i in (1, 2, 3)})

    def pose(self, g):
        """Goals in, world rotation change of every bone out."""
        D, P = {}, {}; b = self.b; h = self.h
        def put(n, rot): par = b[n][0]; D[n] = rot; P[n] = P[par]+D[par] @ (h[n]-h[par]) if par else h[n].copy()
        put("Root", Matrix.Identity(3)); P["pelvis"] = h["pelvis"]+V(g["hips"]); D["pelvis"] = E(*g["hiprot"])
        sp = g["spine"]; prev = "pelvis"
        for n, k in (("spine_01", .25), ("spine_02", .35), ("spine_03", .40)): put(n, D[prev] @ E(sp[0]*k, sp[1]*k, sp[2]*k)); prev = n
        head = E(*g["head"]) if g.get("headw", 1) else D["spine_03"] @ E(*g["head"])
        put("neck_01", slerp(D["spine_03"], head, .45)); put("head", head); man = None
        if "src" in g:  # the body of a real person; goals only for the arms and legs that are asked for
            man = self.human.mix(g["src"]); k = self.human.k; rest = self.human.rest; hip = man["pelvis"][1]; sink = (1-g.get("bob", 1))*(.86-hip.z); add = E(*g.get("bow", (0, 0, 0)))
            P["pelvis"] = h["pelvis"]+(hip-rest["pelvis"]+V((0, 0, sink)))*k+V(g.get("shift", (0, 0, 0))); D["pelvis"] = man["pelvis"][0]
            for n, x in (("spine_01", .25), ("spine_02", .6), ("spine_03", 1), ("neck_01", .6), ("head", .2)): put(n, slerp(Matrix.Identity(3), add, x) @ man[n][0])
        C = lambda q: P["spine_03"]+D["spine_03"] @ (q-h["spine_03"]); B = lambda q: P["pelvis"]+D["pelvis"] @ (q-h["pelvis"])
        for s in "lr":
            if man: free = self.free(man, D, P, put, s, g.get("low_"+s, 1), add)
            if man and "own_"+s not in g: self.fingers(D, put, s, g["grip_"+s]); continue
            m = 1 if s == "l" else -1; flip = lambda v: V((v[0]*m, v[1], v[2])); a = "hand_"+s; H = self.hand[s]; fr = g.get("frame_"+s, "c")
            to = {"c": (C, D["spine_03"]), "b": (B, D["pelvis"]), "w": (lambda q: q, Matrix.Identity(3))}[fr]
            pos = to[0](flip(g[a])); rot = to[1] @ basis(flip(g["thumb_"+s]), flip(g["reach_"+s])) @ H["rest"].inverted(); pole = to[1] @ flip(g["elbow_"+s]); w = g.get("sheath_"+s, 0)
            if w > 0:  # the hand belongs to the hilt (right) or the mouth of the scabbard (left)
                F = self.hip.to_3x3(); d, palm = F.col[0], F.col[1]; al = -F.col[2]
                if s == "r": p2 = self.hip.translation-d*g.get("pull", 0)-palm*g.get("off", 0); r2 = D["pelvis"] @ basis(d, al) @ H["rest"].inverted()
                else: p2 = self.hip.translation+d*.115+V((.0, -.004, -.004)); r2 = D["pelvis"] @ basis(V((-.35, -.75, .45)), V((-.25, .15, -.9))) @ H["rest"].inverted()
                pos = pos.lerp(B(p2), w); rot = slerp(rot, r2, w)
            if man: own = max(g["own_"+s], w); pos = free[0].lerp(pos, own); rot = slerp(free[1], rot, max(own, g.get("aim_"+s, 0))); pole = free[2].lerp(pole.normalized(), own)
            need = rot
            for _ in range(5):  # a wrist bends about 65 degrees; past that the arm has to move instead
                wrist = pos-rot @ (H["c"]-h[a]); sh = P["spine_03"]+D["spine_03"] @ (h["upperarm_"+s]-h["spine_03"]); fore = self.forearm(sh, wrist, pole); al = rot @ H["al"]; over = al.angle(fore)-R(62)
                if w > .9 or over <= 0: break
                rot = Matrix.Rotation(over*1.02, 3, al.cross(fore)) @ rot
            if "turn_"+s in g and w == 0: rot = g["turn_"+s]
            wrist = pos-rot @ (H["c"]-h[a])
            if "swivel_"+s in g: pole = g["swivel_"+s]
            want_pole = pole if man else to[1] @ flip(g["elbow_"+s])
            self.turn[s] = (rot.copy(), w); u, l, cl = "upperarm_"+s, "lowerarm_"+s, "clavicle_"+s
            put(cl, D["spine_03"].copy()); want = D["spine_03"].inverted() @ (wrist-P["spine_03"]-D["spine_03"] @ (h[u]-h["spine_03"])); far = want.length/.48; up = math.degrees(math.asin(max(-1, min(1, want.normalized().z)))); fwd = -want.normalized().y
            lift = max(0, up+30)*.22*min(1, far)+g.get("shrug_"+s, 0); D[cl] = D["spine_03"] @ Matrix.Rotation(R(-lift*m), 3, "Y") @ Matrix.Rotation(R(-m*max(-8, 16*fwd*far)), 3, "Z")
            put(u, D[cl]); self.arm[s] = (P[u].copy(), wrist.copy(), rot.copy(), want_pole.normalized()); self.limb(D, P, u, l, a, wrist, pole, rest_bend=(self.h[l]-self.h[u]).cross(self.h[a]-self.h[l]))
            ax = (P[a]-P[l]).normalized(); tw = self.twist(rot, D[l], ax); near = self.roll.get(s, 0); tw = near+(tw-near+math.pi) % math.tau-math.pi; self.roll[s] = tw  # share the wrist's roll with the forearm
            if abs(tw) > R(190): self.log.append((self.now, "wrist roll "+s, round(math.degrees(tw))))
            D[l] = Matrix.Rotation(tw*.55, 3, ax) @ D[l]; bend = (rot @ (H["al"])).angle(ax); D[a] = rot
            if bend > R(80): self.log.append((self.now, "wrist bend "+s, round(math.degrees(bend))))
            self.fingers(D, put, s, g["grip_"+s])
        for s in "lr":
            if man and not g.get("own_feet"):  # the ball of the foot goes where the person's went, on Kit's scale; the leg follows
                f, toe, t = "foot_"+s, "ball_"+s, "thigh_"+s; q = man[toe][1]; low = max(0, h[toe].z-k*rest[toe].z); lift = smooth(.02, .15, q.z); ball = k*(q+V((0, 0, sink*lift)))+V((h[t].x-k*rest[t].x, 0, low))+V(g.get("shift", (0, 0, 0)))*lift+V(g.get("step_"+s, (0, 0, 0)))
                if "travel" in g: c, x, _ = g["src"][0]; ball.y += k*self.human.slide(c, s, x/self.human.length(c), g["travel"]/k)
                if not g.get("fly"): ball.z = max(ball.z, .006)
                rot = man[f][0]; put(t, D["pelvis"]); self.limb(D, P, t, "calf_"+s, f, ball-rot @ (h[toe]-h[f]), man[t][0] @ V((0, -1, 0)), rest_bend=V((1, 0, 0))); D[f] = rot; put(toe, man[toe][0]); continue
            m = 1 if s == "l" else -1; f = "foot_"+s; fr = g.get("frame_feet", "w"); toR = D["pelvis"] if fr == "b" else Matrix.Identity(3); q = g["ball_"+s]; ball = V((q[0]*m, q[1], q[2])); ball = B(ball) if fr == "b" else ball
            pit, yaw = g["foot_"+s]; rot = toR @ Matrix.Rotation(R(yaw*m-(7*m)), 3, "Z") @ Matrix.Rotation(R(pit), 3, "X"); ank = ball-rot @ (h["ball_"+s]-h[f])
            k = g.get("knee_"+s, (.12, -1, 0)); pole = (toR if fr == "b" else slerp(Matrix.Identity(3), D["pelvis"], .5)) @ Matrix.Rotation(R(yaw*m*.7), 3, "Z") @ V((k[0]*m, k[1], k[2]))
            put("thigh_"+s, D["pelvis"]); self.limb(D, P, "thigh_"+s, "calf_"+s, f, ank, pole, rest_bend=V((1, 0, 0))); D[f] = rot
            flat = max(0, pit)*(1-smooth(.02, .10, ball.z)) if fr == "w" else 0; put("ball_"+s, rot @ Matrix.Rotation(R(-flat), 3, "X"))
        if g.get("ground"):  # rolling: whatever part of the body is lowest rests on the ground
            pts = [(P["head"]+D["head"] @ V((0, 0, .07)), .105), (P["spine_03"]+D["spine_03"] @ V((0, .03, .10)), .125), (P["spine_02"]+D["spine_02"] @ V((0, .04, 0)), .10), (P["pelvis"]+D["pelvis"] @ V((0, .03, .02)), .125)]
            for s in "lr": pts += [(P["calf_"+s], .062), (P["foot_"+s], .055), (P["ball_"+s], .014), (P["hand_"+s]+D["hand_"+s] @ (self.hand[s]["c"]-h["hand_"+s]), .030), (P["upperarm_"+s], .075)]
            dz = min(p.z-q for p, q in pts); P = {k: v-V((0, 0, dz)) for k, v in P.items()}
        self.P = P; self.D = D; return D
    def fingers(self, D, put, s, v):  # grip 0 open, 1 round a handle, 2 an empty fist
        shut = self.fist[s] if v > 1 else self.wrap[s]
        for n, f in enumerate(FINGERS+("thumb",)):
            x = max(0, min(1, v*1.45-(.0, .12, .24, .36, .45)[n])) if v < .999 else 1; x = x if v > 0 else 0
            for i in (1, 2, 3): k = f"{f}_0{i}_{s}"; put(k, D["hand_"+s] @ slerp(self.open[s][k], shut[k], x))
    def free(self, m, D, P, put, s, low, add):
        """The person's arm on Kit: palm, turn of the hand, side of the elbow. low < 1 brings it closer to the body."""
        c, u, l, a = ("clavicle_"+s, "upperarm_"+s, "lowerarm_"+s, "hand_"+s); h = self.h; put(c, add @ m[c][0]); down = V((0, 0, -1)); d = add @ m[u][0] @ (h[l]-h[u]).normalized(); x = Matrix.Rotation(d.angle(down)*(1-low), 3, d.cross(down)) @ add
        put(u, x @ m[u][0]); put(l, x @ m[l][0]); put(a, x @ m[a][0]); ax = (P[a]-P[l]).normalized(); D[l] = Matrix.Rotation(self.twist(D[a], D[l], ax)*.55, 3, ax) @ D[l]
        v = P[a]-P[u]; e = P[l]-P[u]; return P[a]+D[a] @ (self.hand[s]["c"]-h[a]), D[a].copy(), (e-v*(e.dot(v)/v.length_squared)).normalized()
    def track(self, sample, name, T, n, loop):
        """The whole clip at n+1 moments: [(rotations, positions, goals)]."""
        ts = [T*i/n for i in range(n+1)]; gs = [sample(name, t) for t in ts]; dt = T/n
        def solve():
            self.roll = {}; self.log.clear(); out = []
            for t, g in zip(ts, gs): self.now = f"{name}@{t:.2f}"; D = self.pose(g); out.append((D, self.P, g, dict(self.turn), dict(self.arm)))
            return out
        first = solve(); solved = [s for s in "lr" if "src" not in gs[0] or "own_"+s in gs[0]]  # a real person's arm needs no smoothing
        def around(i, sig): k = int(3*sig/dt)+1; return [((i+j) % n if loop else max(0, min(n, i+j)), math.exp(-.5*(j*dt/sig)**2)) for j in range(-k, k+1)]
        for s in solved:
            q = [f[3][s][0].to_quaternion() for f in first]; held = [f[3][s][1] > 0 for f in first]
            for i, g in enumerate(gs):
                a = Quaternion((0, 0, 0, 0))
                for j, w in around(i, .012 if g["grip_"+s] > .99 else .028): b = q[j]; a = a+(b if b.dot(q[i]) >= 0 else -b)*w
                if not held[i] and a.magnitude > 1e-6: g["turn_"+s] = a.normalized().to_matrix()
        mid = solve()
        for s in solved:
            sw = self.elbows([f[4][s] for f in mid], s, dt, loop)
            for i, g in enumerate(gs): g["swivel_"+s] = sum((sw[j]*w for j, w in around(i, .015)), V()).normalized()
        return solve()
    def twist(self, rot, low, ax): q = (rot @ low.inverted()).to_quaternion(); return (2*math.atan2(V((q.x, q.y, q.z)).dot(ax), q.w)+math.pi) % math.tau-math.pi
    def elbows(self, arm, s, dt, loop):
        """Choose the elbow's path over the whole clip: near the wanted side, wrist and forearm within comfort, no jumps."""
        import numpy as np
        u, l, a = "upperarm_"+s, "lowerarm_"+s, "hand_"+s; bend0 = (self.h[l]-self.h[u]).cross(self.h[a]-self.h[l]); K = 30; al = self.hand[s]["al"]; C, Y, T = [], [], []
        for o, wrist, rot, pole in arm:
            x = (wrist-o).normalized(); y0 = (pole-x*pole.dot(x)).normalized(); c, ys, ts = [], [], []
            for k in range(K):
                y = Matrix.Rotation(math.tau*k/K, 3, x) @ y0; D, P = {}, {u: o}; self.limb(D, P, u, l, a, wrist, y, rest_bend=bend0); ax = (P[a]-P[l]).normalized(); tw = math.degrees(self.twist(rot, D[l], ax)); bd = math.degrees((rot @ al).angle(ax)); dev = min(k, K-k)*360/K
                c.append((dev/55)**2+(max(0, abs(tw)-60)/35)**2+(max(0, bd-58)/12)**2); ys.append(y); ts.append(tw)
            C.append(c); Y.append(ys); T.append(ts)
        n = len(arm); C, Y, T = np.array(C), np.array(Y), np.array(T); seq = list(range(n-1))*3+[0] if loop else list(range(n)); f = 60*dt; best = C[seq[0]]; back = []
        for i, j in zip(seq, seq[1:]):
            turn = np.degrees(np.arccos(np.clip(Y[i] @ Y[j].T, -1, 1))); step = (turn/(14*f))**2+((T[j][None]-T[i][:, None])/(18*f))**2; tot = best[:, None]+.35*step; back.append(tot.argmin(0)); best = tot.min(0)+C[j]
        k = int(best.argmin()); path = [k]
        for b in back[::-1]: k = int(b[k]); path.append(k)
        path = path[::-1]
        if loop: path = path[n-1:2*(n-1)]; path.append(path[0])
        return [V(Y[i][k]) for i, k in enumerate(path)]
    def forearm(self, o, goal, pole):
        a, c = .2415, .239; v = goal-o; d = max(.05, min(v.length, .478)); x = v.normalized(); y = (pole-x*pole.dot(x)).normalized(); ca = max(-1, min(1, (a*a+d*d-c*c)/(2*a*d))); mid = o+x*a*ca+y*a*math.sqrt(1-ca*ca); return (o+x*d-mid).normalized()
    def limb(self, D, P, u, l, e, goal, pole, rest_bend):
        h = self.h; a, c = (h[l]-h[u]).length, (h[e]-h[l]).length; o = P[u]; v = goal-o; d = v.length
        if d > (a+c)*1.004: self.log.append((self.now, "short "+e, round((d-a-c)*1000)))
        d = max(abs(a-c)+.02, min(d, (a+c)*(.992 if u.startswith("upper") else .9995))); x = v.normalized(); y = (pole-x*pole.dot(x)).normalized(); ca = (a*a+d*d-c*c)/(2*a*d); mid = o+x*a*ca+y*a*math.sqrt(max(0, 1-ca*ca)); end = o+x*d
        nn = y.cross(x); nr = rest_bend.normalized(); fr = basis  # nn: hinge axis, on the same side of the joint at rest and now
        D[u] = fr(mid-o, nn) @ fr(h[l]-h[u], nr).inverted(); P[l] = mid.copy(); D[l] = fr(end-mid, nn) @ fr(h[e]-h[l], nr).inverted(); P[e] = end.copy()
    def local(self, D):
        out = {}
        for n, (par, _, _, r) in self.b.items():
            dp = D[par] if par else Matrix.Identity(3); out[n] = (r.inverted() @ dp.inverted() @ D[n] @ r).to_quaternion()
        return out
