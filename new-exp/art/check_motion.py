"""Checks the clips by measurement: blender -b kit_game.blend -P check_motion.py"""
import bpy, sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); import motion, clips; from mathutils import Vector as V
rig = bpy.data.objects["rig"]; bones = {b.name: (b.parent.name if b.parent else None, b.head_local.copy(), b.tail_local.copy(), b.matrix_local.to_3x3()) for b in rig.data.bones}
B = motion.Body(bones, json.load(open(os.path.join(HERE, "kit_frames.json")))); bad = []
TR = {}; LOG = {}
def tr(n):
    if n not in TR: c = clips.CLIPS[n]; TR[n] = B.track(clips.sample, n, c["T"], 240 if n.startswith(("run", "sprint")) else max(12, round(c["T"]*60)), c["loop"]); LOG[n] = list(B.log)
    return TR[n]
def at(n, t): q = tr(n); k = min(len(q)-1, max(0, round((len(q)-1)*t/clips.CLIPS[n]["T"]))); return q[k][0], q[k][1]
goal = lambda n, t: tr(n)[min(len(tr(n))-1, round((len(tr(n))-1)*t/clips.CLIPS[n]["T"]))][2]
def ok(name, val, lim): print(("ok  " if val <= lim else "FAIL"), name, round(val, 2), "limit", lim); bad.append(name) if val > lim else None
palm = lambda D, P, s: P["hand_"+s]+D["hand_"+s] @ (B.hand[s]["c"]-B.h["hand_"+s])
hilt = lambda D, P, pull: P["pelvis"]+D["pelvis"] @ (B.hip.translation-B.hip.to_3x3().col[0]*pull-B.h["pelvis"])
ok("finger gap to handle, mm", max(abs(x[-1])*1000 for k, x in B.contact.items() if not k.startswith("thumb")), 6)
ok("thumb gap, mm", max(x[0]*1000 for k, x in B.contact.items() if k.startswith("thumb")), 8)
for n, a, b in (("draw", .25, .52), ("sheathe", .36, .64), ("draw_cut", .13, .26)):  # palm stays on the hilt from first touch until the tip is clear
    worst = max((palm(*q, "r")-hilt(*q, goal(n, t)["pull"])).length for t in [a+(b-a)*i/12 for i in range(13)] for q in [at(n, t)]); ok(n+" palm to hilt, mm", worst*1000, 12)
for n, v in (("run-loop", 6.5), ("run_s-loop", 6.5), ("sprint-loop", 9.0), ("sprint_s-loop", 9.0)):  # a standing foot travels exactly with the ground
    T = clips.CLIPS[n]["T"]; N = len(tr(n))-1; slip = 0; step = 0
    for s in "lr":
        q = [tr(n)[i % N][1]["ball_"+s] for i in range(2*N)]; k = next(i for i in range(N) if q[i].z > .05)
        while k < 2*N-1:
            if q[k].z > .035: k += 1; continue
            e = k
            while e < 2*N-1 and q[e+1].z <= .035: e += 1
            off = [q[i].y-v*T*(i-k)/N for i in range(k, e+1)]; slip = max(slip, max(off)-min(off)); step = max(step, (e-k)/N); k = e+1
    ok(n+" foot slip per step, mm", slip*1000, 50); ok(n+" share of the cycle on one foot (the rest is flight)", step, .40); ok(n+" no foot on the ground", -step, -.10)
T = clips.CLIPS["ledge_climb"]["T"]; pts = []
for i in range(9): u = round(.42*i/8*round(T*60))/round(T*60); z, y = clips.climb_root(u); D, P = at("ledge_climb", T*u); pts.append(palm(D, P, "l")+V((0, y, z)))
ok("ledge climb hand drift, mm", max((p-pts[0]).length for p in pts)*1000, 25)
arm = lambda P, s: (P["lowerarm_"+s]-P["upperarm_"+s]).normalized(); elbow = lambda P, s: math.degrees(arm(P, s).angle(P["hand_"+s]-P["lowerarm_"+s]))
for n in ("jump_start", "rise-loop", "apex", "fall-loop", "land_soft", "land_hard", "idle-loop", "run-loop", "sprint-loop"):  # nobody falls like a scarecrow
    for v in (n, n.replace("-loop", "_s-loop") if "-loop" in n else n+"_s"):
        Q = [q[1] for q in tr(v)]; air = n in ("rise-loop", "apex", "fall-loop"); up = lambda P, s: math.degrees(arm(P, s).angle(V((0, 0, -1))))
        if air:
            ok(v+" both arms away from the body, deg", max(min(up(P, "l"), up(P, "r")) for P in Q), 60); ok(v+" highest upper arm, deg from hanging", max(up(P, s) for P in Q for s in "lr"), 75)
            ok(v+" hand above the shoulder, mm", max((P["hand_"+s].z-P["upperarm_"+s].z)*1000 for P in Q for s in "lr"), 0)
        ok(v+" straightest elbow (minus deg)", -min(elbow(P, s) for P in Q for s in "lr"), -12)
tip = lambda D, P: P["pelvis"].y-(P["hand_r"]+D["hand_r"] @ (V((-.1951, -.5841, 1.1233))-B.h["hand_r"])).y  # how far the point of the blade is in front
for n, hit in (("light1", .138), ("light2", .138), ("light3", .196), ("heavy", .45), ("air_attack", .10), ("draw_cut", .275)):  # moment of the strike in kit/sword.gd times the speed of the clip
    ok(n+" blade not in front in the strike, mm", -max(tip(*at(n, hit+i/60)) for i in range(-1, 6))*1000, -850)
jump = {}; floor = {}; wrist = {}
ONLY = sys.argv[sys.argv.index('--')+1].split(',') if '--' in sys.argv else clips.CLIPS  # -- name,name checks only those for snaps
for n, c in clips.CLIPS.items():
    if n not in ONLY: continue
    N = max(12, round(c["T"]*60)); prev = None
    for i in range(N+1):
        D, P = at(n, c["T"]*i/N)
        if c["frames"].get("frame_feet") != "b" and not n.startswith(("die", "jump_start", "ledge")):
            for s in "lr": floor[n] = min(floor.get(n, 9), P["ball_"+s].z)
        if prev:
            for k in ("upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "head"): q = (D[k] @ prev[k].inverted()).to_quaternion(); a = math.degrees(min(q.angle, math.tau-q.angle)); jump[n] = max(jump.get(n, (0,)), (a, k, round(c["T"]*i/N, 2)))
        prev = {k: v.copy() for k, v in D.items()}
    tr(n)
    if c["loop"]:  # no hitch: at no point, the seam included, does a joint change its speed much more than it does on the whole
        M = N; W = [at(n, c["T"]*i/M)[1] for i in range(M)]
        for k in ("hand_l", "hand_r", "foot_l", "foot_r", "head", "pelvis"):
            acc = [((W[(i+1) % M][k]-W[i][k])-(W[i][k]-W[i-1][k])).length for i in range(M)]; mean = sum(acc)/M; top = max(range(M), key=lambda i: acc[i]); ok(f"{n} {k} jerk, mm per tick2 at {top/M:.2f}", acc[top]*1000, max(6, 7*mean*1000)) if acc[top]*1000 > max(6, 7*mean*1000) else None
    for l in LOG[n]:
        if "wrist bend" in l[1]: wrist[n] = max(wrist.get(n, 0), l[2])
    if c["loop"]:
        a, b = at(n, 0)[0], at(n, c["T"])[0]; ok(n+" loop seam, deg", max(math.degrees((a[k].inverted() @ b[k]).to_quaternion().angle) % 359.9 for k in a), 1)
for n, z in floor.items():
    if z < .004: bad.append(n); print("FAIL foot below floor", n, round(z, 3))
for n, j in sorted(jump.items(), key=lambda x: -x[1][0])[:14]: bad.append(n+" snaps") if j[0] > (100 if j[1] == "hand_r" and n in ("light1", "light2", "light3", "heavy", "air_attack", "draw_cut") else 62) else None; print("fastest turn per 1/60 s", n, *[round(x, 1) if isinstance(x, float) else x for x in j])
print("wrist over 80 deg", wrist); print("RESULT", "all passed" if not bad else f"{len(bad)} failed: {bad}")
