"""Every movement Kit has, written as goals over time for motion.py. X is outward for hands and feet. Times in seconds."""
import math
from motion import pchip, smooth
S2 = math.sin; TAU = math.tau
BASE = dict(hips=(0, 0, -.035), hiprot=(0, 0, 0), spine=(3, 0, 0), head=(2, 0, 0),
    hand_l=(.222, -.070, .785), thumb_l=(-.18, -1, .05), reach_l=(-.05, -.16, -1), elbow_l=(.12, 1, 0), grip_l=(.34,),
    hand_r=(.222, -.070, .785), thumb_r=(-.18, -1, .05), reach_r=(-.05, -.16, -1), elbow_r=(.12, 1, 0), grip_r=(.34,),
    ball_l=(.115, -.135, .010), foot_l=(0, 12), ball_r=(.115, -.115, .010), foot_r=(0, 12), knee_l=(.10, -1, 0), knee_r=(.10, -1, 0),
    sheath_r=(0,), sheath_l=(0,), pull=(0,), off=(0,), shrug_l=(0,), shrug_r=(0,), headw=(1,))
ARMED = dict(hand_r=(.25, -.30, 1.06), thumb_r=(-.30, -.62, .72), reach_r=(-.10, -.75, -.65), elbow_r=(.7, .7, -.5), grip_r=(1,))
GUARD = dict(ARMED, hips=(0, .01, -.085), hiprot=(4, 0, 14), spine=(6, 0, 10), head=(3, 0, 0), ball_r=(.11, -.30, .010), foot_r=(0, 4), ball_l=(.15, .10, .012), foot_l=(12, 38),
    hand_l=(.32, -.14, 1.10), thumb_l=(-.3, -.6, .75), reach_l=(.25, -.9, -.1), elbow_l=(.6, .6, -.6), grip_l=(.45,))
SHEATHED_HAND = dict(hand_r=BASE["hand_r"], thumb_r=BASE["thumb_r"], reach_r=BASE["reach_r"], elbow_r=BASE["elbow_r"], grip_r=BASE["grip_r"])
CLIPS = {}; both = lambda **k: {f"{a}_{s}": v for a, v in k.items() for s in "lr"}
def clip(name, T, keys, loop=False, base=None, frames=None, fn=None, src=None):
    """keys: [(time, {goal: value})]. A goal keeps its own timing, so a hand can arrive before the hips do.
    src: [(time, library clip, moment in it)]: the body of a real person; between two different clips it blends."""
    CLIPS[name] = dict(T=T, keys=keys, loop=loop, base={**BASE, **(base or {})}, frames=frames or {}, fn=fn, src=src)
def person(src, t):
    i = max((j for j in range(len(src)-1) if src[j][0] <= t), default=0); (t0, a, x), (t1, b, y) = src[i], src[i+1]; u = max(0, min(1, (t-t0)/(t1-t0)))
    return [(a, x+(y-x)*u, 1)] if a == b else [(a, x, 1-smooth(0, 1, u)), (b, y, smooth(0, 1, u))]
def sample(name, t):
    c = CLIPS[name]; g = {}
    for k, v in c["base"].items():
        ks = sorted({q: d[k] if isinstance(d[k], tuple) else (d[k],) for q, d in c["keys"] if k in d}.items()); g[k] = pchip(ks, t, c["T"] if c["loop"] else 0) if ks else v
    if c["src"]: g["src"] = person(c["src"], t)
    if c["fn"]: c["fn"](t/c["T"], g)
    g.update(c["frames"]); one = lambda k: g.__setitem__(k, g[k][0] if isinstance(g[k], tuple) else g[k])
    for k in ("sheath_r", "sheath_l", "pull", "off", "shrug_l", "shrug_r", "headw", "grip_l", "grip_r", "own_l", "own_r", "aim_l", "aim_r", "low_l", "low_r", "bob"):
        if k in g: one(k)
    return g
sub = lambda d, *k: {x: d[x] for x in k}
def cyc(ks, p): p = p % 1; return pchip(ks, p, 1)
def add(g, k, *d): g[k] = tuple(a+b for a, b in zip(g[k], d))

# ---- standing ----
def breathe(p, g):
    w = S2(TAU*p); add(g, "spine", -1.2*w, 0, 0); add(g, "hips", .006*S2(TAU*p*.5+1)*0, 0, -.004*w)
    for s in "lr": add(g, "hand_"+s, .003*w, 0, .006*w)
# ---- people: clips that take the whole body from a real person (library.py). With the sword the same movement, hand closed on the hilt ----
RELAXED = dict(grip_l=(.62,), grip_r=(.62,))
def act(name, T, src, loop=False, base=None, fn=None, frames=None, keys=(), armed=None):
    end = "-loop" if loop else ""; clip(name+end, T, list(keys), loop, {**RELAXED, **(base or {})}, frames, fn, src); clip(name+"_s"+end, T, list(keys), loop, {**RELAXED, **(base or {}), "grip_r": (1,), **(armed or {})}, frames, fn, src)
POINT = dict(own_r=(0,), aim_r=(.8,), thumb_r=(.50, -.62, .60), reach_r=(-.05, -.75, -.65))  # the arm swings freely, the hand keeps the blade off the body
def round_(name, T, n): return [(0, name, 0), (T, name, n)]  # one full round of a looping clip of n seconds
clip("idle-loop", 3.2, [], True, RELAXED, src=round_("Idle_Loop", 3.2, 2.5))
clip("idle_s-loop", 2.4, [], True, {**RELAXED, "grip_r": (1,)}, src=round_("Sword_Idle", 2.4, 1.6667))

def arm(g, s, swing, flex, out=.05, inward=.10):
    """An arm by its angles: upper arm forward of hanging (+) or behind it (-), and the bend of the elbow. Degrees."""
    a, f = math.radians(swing), math.radians(swing+flex); up = (out, -S2(a), -math.cos(a)); fore = (-inward, -S2(f), -math.cos(f))
    g["hand_"+s] = tuple(q+.220*u+.285*v for q, u, v in zip(SHOULDER, up, fore)); g["reach_"+s] = fore; g["thumb_"+s] = (-.25, -math.cos(f), S2(f))
    g["elbow_"+s] = (out+.05, up[1]-.5*(up[1]+fore[1])+.35, up[2]-.5*(up[2]+fore[2])); g["grip_"+s] = (2,)
SHOULDER = (.160, -.017, 1.201)

# ---- running: the planted foot moves back at exactly the running speed, so it never slides ----
def gait(speed, T, duty, front, arms, lift=1.0, lean=9, armed=False, back=False, side=0, bob=.030, drop=-.032):
    back_y = front+speed*T*duty; n = 6; st = [(duty*i/n, front+speed*T*duty*i/n) for i in range(n+1)]
    if back: # running backwards: same step played the other way round
        Y = [(duty*i/n, back_y-speed*T*duty*i/n) for i in range(n+1)]+[(.45, front+.02), (.62, .10), (.80, back_y+.08), (.92, back_y+.06)]; Z = [(0, .012), (duty*.5, .010), (duty, .02), (.42, .13*lift), (.62, .17*lift), (.82, .10*lift)]; A = [(0, 38), (duty*.35, 8), (duty*.7, 0), (duty, -6), (.45, 6), (.7, 28), (.9, 42)]
    else:
        Y = st+[(duty+.08, back_y+.15), (.42, back_y+.03), (.56, .04), (.70, front-.07), (.83, front-.17), (.93, front-.10)]; Z = [(0, .012), (duty*.5, .010), (duty*.8, .012), (duty, .035), (duty+.08, .17*lift), (.42, .43*lift), (.56, .41*lift), (.70, .32*lift), (.83, .17*lift), (.93, .055)]
        A = [(0, 2), (duty*.4, 4), (duty*.75, 24), (duty, 52), (duty+.08, 80), (.42, 104), (.56, 66), (.70, 18), (.83, -8), (.93, -6)]
    def fn(p, g):
        for s, o in (("l", 0), ("r", .5)):
            q = p+o; y = cyc([(a, (b,)) for a, b in Y], q)[0]; z = cyc([(a, (b,)) for a, b in Z], q)[0]; a = cyc([(a, (b,)) for a, b in A], q)[0]; g["ball_"+s] = (.075+.02*side, y, z); g["foot_"+s] = (a, 5); g["knee_"+s] = (.06, -1, .12)
            f = .5-.5*math.cos(TAU*(q-.02)); f = 1-f if back else f; sw = f*f*(3-2*f)  # opposite arm to leg
            if not (armed and s == "r"):
                arm(g, s, -44*arms+(78*arms)*sw, 84+26*sw-12*S2(math.pi*sw), .06-.02*sw, .02+.26*sw)
            else: g["hand_r"] = (.235-.02*sw, .08-.24*sw, .95+.08*sw); g["thumb_r"] = (.30, -.05-.40*sw, .75); g["reach_r"] = (-.05, -.85, -.35); g["elbow_r"] = (.08, 1, -.3); g["grip_r"] = (1,)
        b = math.cos(TAU*2*(p-duty*.5)); g["hips"] = (.012*math.cos(TAU*(p-duty*.5)), -.02, drop-bob*b); c = math.cos(TAU*(p-.02)); g["hiprot"] = (lean, 3.5*math.cos(TAU*(p-duty*.5)), -8*c); g["spine"] = (lean*.9, -3*math.cos(TAU*(p-duty*.5)), 15*c*arms); g["head"] = (4+2*b, 0, 0)
    return fn
# A person's own step length on Kit's legs gives the time of a round: 4.42 m at 6.5 m/s, 4.86 m at 9.0. Only the bounce is made smaller,
# and a standing foot is held to the ground (travel = metres per round).
act("run", .68, round_("Jog_Fwd_Loop", .68, 14/15), True, dict(bob=(.6,)), frames=dict(travel=6.5*.68), armed=POINT)
act("sprint", .54, round_("Sprint_Loop", .54, 2/3), True, dict(bob=(.7,)), frames=dict(travel=9.0*.54), armed=POINT)
def wallrun(s, armed):  # the game leans the whole body away from the wall; the near hand brushes along it
    g = {"own_"+s: (1,), "hand_"+s: (.56, -.14, 1.17), "reach_"+s: (.16, -.60, .78), "thumb_"+s: (0, -.8, -.6), "elbow_"+s: (.4, .8, -.6), "grip_"+s: (.25,)}
    def fn(p, q): add(q, "hand_"+s, 0, .05*S2(TAU*p), .03*S2(TAU*2*p+1))
    if armed: g = {**g, "grip_r": (1,)} if s == "l" else {**POINT, "grip_r": (1,)}; fn = fn if s == "l" else None
    return dict(base={**RELAXED, **(POINT if armed else {}), "bob": (.6,), **g}, fn=fn, src=round_("Jog_Fwd_Loop", .63, 14/15), frames={"travel": 7.0*.63, "frame_"+s: "w" if s == "l" or not armed else "c"})
for s in "lr":
    for armed in (False, True): clip(f"wallrun_{s}{'_s' if armed else ''}-loop", .63, [], True, **wallrun(s, armed))
clip("back_s-loop", .52, [], True, fn=gait(4.2, .52, .26, -.22, .35, .9, 3, True, True, 1, .016, -.075))
def strafe(sign, T=.50, speed=4.6):  # crossing steps; sign +1 moves to Kit's left
    duty = .28; half = speed*T*duty/2
    def fn(p, g):
        for s, o in (("l", 0), ("r", .5)):
            q = (p+o) % 1; m = 1 if s == "l" else -1; u = (q-duty)/(1-duty); back = -2*half*(1-duty)/duty; x = half-2*half*q/duty if q < duty else half*(6*u*u-4*u**3-1)+back*(2*u**3-3*u*u+u); z = .010 if q < duty else .010+.13*S2(math.pi*u)**2; lane = -.10 if s == "l" else .06
            g["ball_"+s] = ((x*sign+m*.09)*m, lane-.08, z); g["foot_"+s] = (22*S2(math.pi*(q-duty)/(1-duty)) if q > duty else 0, 14)
        g["hips"] = (0, 0, -.085+.018*math.cos(TAU*2*(p-.02))*-1); g["hiprot"] = (4, 5*sign, 9*S2(TAU*p)); g["spine"] = (5, -3*sign, 10-9*S2(TAU*p)); add(g, "hand_r", 0, 0, .010*math.cos(TAU*2*p)); g["shift"] = (0, 0, .03-.018*math.cos(TAU*2*(p-.02))); g["bow"] = (0, 0, -6*S2(TAU*p))
    return fn
STANCE = dict(base={**RELAXED, "grip_r": (1,)}, src=round_("Sword_Idle", .50, 5/3), frames=dict(own_feet=True))  # a swordsman from the hips up
clip("strafe_l_s-loop", .50, [], True, fn=strafe(1), **STANCE); clip("strafe_r_s-loop", .50, [], True, fn=strafe(-1), **STANCE)

# ---- jumping. Feet are given relative to the hips while airborne ----
AIR = dict(frame_feet="b"); pair = lambda f: [f(""), f("_s")]
def two(name, T, keys, loop=False, base=None, frames=None, fn=None, right=None):
    """Make the clip twice: with a free right hand, and holding the sword (right: its own keys)."""
    clip(name+("-loop" if loop else ""), T, keys, loop, base, frames, fn)
    k2 = [(t, {k: v for k, v in d.items() if not k.endswith("_r") or k.startswith(("ball", "foot", "knee"))}) for t, d in keys]+(right or [(0, ARMED)]); clip(name+"_s"+("-loop" if loop else ""), T, k2, loop, {**(base or {}), **ARMED}, frames, fn)
RISE = dict(hiprot=(7, 0, -8), spine=(-2, 0, 10), head=(-6, 0, 0), ball_l=(.10, -.30, .50), foot_l=(30, 5), ball_r=(.10, .16, .02), foot_r=(66, 5), knee_l=(.1, -1, .4), hand_l=(.36, -.26, .92), reach_l=(.25, -.7, -.65), thumb_l=(-.4, -.7, .5), hand_r=(.36, .16, .82), reach_r=(.35, .1, -.9), thumb_r=(-.3, -.9, 0), elbow_l=(.6, .7, -.3), elbow_r=(.6, .7, -.1), hips=(0, 0, 0))
APEX = dict(hiprot=(16, 0, -5), spine=(14, 0, 6), head=(4, 0, 0), ball_l=(.12, -.28, .44), foot_l=(26, 6), ball_r=(.13, .04, .30), foot_r=(48, 6), hand_l=(.38, -.22, .90), reach_l=(.35, -.6, -.7), thumb_l=(-.35, -.75, .4), hand_r=(.40, -.02, .84), reach_r=(.4, -.3, -.85), thumb_r=(-.3, -.9, .2), elbow_l=(.6, .7, -.3), elbow_r=(.6, .7, -.2), hips=(0, 0, 0))
FALL = dict(hiprot=(4, 0, 4), spine=(8, 0, -4), head=(16, 0, 0), ball_l=(.14, -.17, .10), foot_l=(24, 8), ball_r=(.15, .03, .15), foot_r=(34, 8), hand_l=(.38, -.20, .86), reach_l=(.35, -.5, -.8), thumb_l=(-.35, -.8, .4), hand_r=(.42, -.06, .84), reach_r=(.45, -.3, -.8), thumb_r=(-.3, -.9, .2), elbow_l=(.6, .7, -.3), elbow_r=(.6, .7, -.2), hips=(0, 0, 0), grip_l=(.62,), grip_r=(.62,))
S_UP = dict(ARMED, hand_r=(.38, -.10, 1.10), thumb_r=(.45, .35, .70), reach_r=(.45, -.85, -.1)); S_FALL = dict(ARMED, hand_r=(.42, -.10, .96), thumb_r=(.55, -.35, .65), reach_r=(.5, -.7, -.5))
JUMP = lambda t, v: ("Jump_Start", t, v)
AIRY = dict(fly=(1,), low_l=(.62,), low_r=(.50,), bow=(6, 0, 0), step_r=(0, .04, .08))  # the person of the library holds both arms out level: lower them, fold the body a little
HOLD = dict(own_r=(0,), aim_r=(.8,), thumb_r=(.62, -.60, .40), reach_r=(.35, -.45, -.80))
act("jump_start", .12, [(0, "Jump_Start", .06), (.12, "Jump_Start", .30)], base=dict(low_l=(.75,), low_r=(.58,)))
def float_(p, g):  # arms and legs give way to the air, each in its own time
    g["low_l"] = g["low_l"][0]+.055*S2(TAU*p); g["low_r"] = g["low_r"][0]+.05*S2(TAU*p+2.1); add(g, "step_r", 0, .02*S2(TAU*p+.8), .02*S2(TAU*p)); g["bow"] = (g["bow"][0]+1.5*S2(TAU*p+1), 0, 0)
def wind(p, g):
    w = S2(TAU*p); v = S2(TAU*p*2+1)
    for s, k in (("l", 1), ("r", -1)): add(g, "hand_"+s, 0, .012*v, .022*w*k); add(g, "ball_"+s, 0, .022*w*k, .010*v)
def rising(p, g): float_(p, g); g["src"] = [("Jump_Start", .27, .75), ("Jump_Loop", 2.5*p, .25)]
act("rise", 1.2, round_("Jump_Loop", 1.2, 2.5), True, {**AIRY, "bow": (0, 0, 0), "step_r": (0, .12, -.10)}, rising, armed=HOLD)
act("apex", .26, [(0, "Jump_Start", .27), (.10, "Jump_Start", .42), (.26, "Jump_Loop", 0)], base=AIRY, keys=[(0, dict(bow=(0, 0, 0), step_r=(0, .12, -.10))), (.26, sub(AIRY, "bow", "step_r"))], armed=HOLD)
act("fall", 1.3, round_("Jump_Loop", 1.3, 2.5), True, AIRY, float_, armed=HOLD)
TUCK = dict(hiprot=(150, 0, 0), spine=(38, 0, 0), head=(26, 0, 0), headw=(0,), ball_l=(.12, -.22, .52), ball_r=(.12, -.22, .52), foot_l=(30, 4), foot_r=(30, 4), hand_l=(.17, -.36, 1.02), reach_l=(-.7, -.5, -.5), thumb_l=(-.4, 0, .9), hand_r=(.17, -.36, 1.02), reach_r=(-.7, -.5, -.5), thumb_r=(-.4, 0, .9), grip_l=(.6,), grip_r=(.6,))
f0 = {**RISE, "headw": (0,), "head": (0, 0, 0), "hiprot": (7, 0, 0)}
two("air_jump", .46, [(0, f0), (.13, {k: v for k, v in TUCK.items() if k != "hiprot"}), (.15, dict(hiprot=(130, 0, 0))), (.30, {k: v for k, v in TUCK.items() if k != "hiprot"}), (.31, dict(hiprot=(285, 0, 0))), (.46, {**FALL, "hiprot": (364, 0, 0), "headw": (0,), "head": (0, 0, 0)})], frames=AIR, right=[(0, S_UP), (.2, dict(ARMED, hand_r=(.30, -.30, 1.02), thumb_r=(.4, .5, .6))), (.46, S_FALL)])
LAND = dict(hips=(0, .02, -.30), hiprot=(28, 0, 0), spine=(24, 0, 0), head=(4, 0, 0), ball_l=(.15, -.17, .010), ball_r=(.16, -.05, .010), foot_l=(6, 16), foot_r=(16, 18), hand_l=(.36, -.26, .98), reach_l=(.4, -.8, -.4), thumb_l=(-.8, -.4, .1), hand_r=(.36, -.22, .96), reach_r=(.4, -.8, -.4), thumb_r=(-.8, -.4, .1), elbow_l=(.8, .5, .1), elbow_r=(.8, .5, .1), grip_l=(.2,), grip_r=(.2,))
IDLE = {**BASE, **CLIPS["idle-loop"]["base"]}
def soft(p, g):  # a small drop: only half as deep as the person of the library lands
    a = smooth(0, .24, p)*(1-smooth(.24, 1, p)); g["src"] = [("Idle_Loop", 0, 1-max(a*.62, .35*(1-smooth(0, .24, p)))), ("Jump_Land", .10+.14*smooth(0, .3, p), max(a*.62, .35*(1-smooth(0, .24, p))))]
act("land_soft", .34, [(0, "Idle_Loop", 0), (.34, "Idle_Loop", 0)], fn=soft, base=dict(low_l=(.8,), low_r=(.7,)))
act("land_hard", .55, [(0, "Jump_Land", .08), (.09, "Jump_Land", .20), (.22, "Jump_Land", .28), (.42, "Jump_Land", .55), (.55, "Idle_Loop", 0)], base=dict(low_l=(.8,), low_r=(.65,)))
# Roll: the solver keeps the lowest part of the body on the ground.
act("roll", .56, [(0, "Roll", .12), (.10, "Roll", .31), (.41, "Roll", .84), (.56, "Roll", 1.16)], frames=dict(ground=True))
act("dash", .30, [(0, "Sprint_Loop", .43), (.30, "Sprint_Loop", .62)], base=dict(bow=(8, 0, 0), shift=(0, -.03, -.07)), armed=POINT)  # one long low bound

# ---- the sword: reach with an open hand, close finger by finger, then pull along the scabbard ----
STEADY = [(0, dict(sheath_l=0, grip_l=.34)), (.17, dict(sheath_l=1, grip_l=.10)), (.27, dict(grip_l=.8))]
clip("draw", .80, STEADY+[(.50, dict(sheath_l=1, grip_l=.8)), (.58, dict(grip_l=.2)), (.74, dict(sheath_l=0, grip_l=GUARD["grip_l"][0])),
    (0, {**sub(IDLE, "hips", "hiprot", "spine", "head", "ball_l", "ball_r", "foot_l", "foot_r", "hand_r", "thumb_r", "reach_r", "grip_r", "elbow_r", "hand_l", "thumb_l", "reach_l", "elbow_l")}),
    (0, dict(sheath_r=0, off=.09, pull=.05)), (.09, dict(sheath_r=.30, grip_r=.02, reach_r=(-.35, -.75, -.6))), (.20, dict(sheath_r=1, off=.045, pull=.015, spine=(9, 0, 30), hiprot=(3, 0, 6), head=(12, 0, 14), hand_r=(.02, -.34, 1.10), elbow_r=(.8, -.35, .25))), (.25, dict(off=0, pull=0, grip_r=.10, sheath_r=1)), (.33, dict(off=0, pull=0, grip_r=1, sheath_r=1, spine=(10, 0, 32), head=(12, 0, 12), hips=(0, 0, -.07))),
    (.37, dict(pull=.03)), (.52, dict(pull=.44, off=0, sheath_r=1, spine=(18, 0, 42), hiprot=(8, 0, 10), hand_r=(.06, -.50, 1.28), thumb_r=(-.75, -.1, .15), reach_r=(-.1, -.8, .3), elbow_r=(.9, 0, .1))), (.62, dict(sheath_r=0, hand_r=(.18, -.42, 1.30), thumb_r=(-.25, -.15, 1), reach_r=(.2, -.9, .1), grip_r=1)), (.80, {**{k: v for k, v in GUARD.items() if k != "grip_l"}})])
clip("sheathe", .95, [(0, {**GUARD, "sheath_r": 0, "sheath_l": 0, "pull": .47, "off": 0}), (.16, dict(sheath_l=1, grip_l=.2, hand_r=(.14, -.46, 1.30), thumb_r=(-.4, .1, .9), reach_r=(.1, -.9, .2), spine=(5, 0, 14), head=(14, 0, 16), sheath_r=0)), (.26, dict(grip_l=.8)), (.36, dict(sheath_r=1, pull=.44, elbow_r=(.9, 0, .1), spine=(18, 0, 42), hiprot=(8, 0, 10))), (.60, dict(pull=0, spine=(9, 0, 30), sheath_r=1, grip_r=1, elbow_r=(.8, -.35, .25), off=0)), (.64, dict(pull=0, grip_r=1, off=0, grip_l=.8, sheath_l=1)), (.72, dict(grip_r=.05, off=.02, sheath_r=1, head=(8, 0, 6), grip_l=.2)), (.78, dict(sheath_r=.6, off=.08)),
    (.88, dict(sheath_r=0, sheath_l=0)), (.95, {**{k: v for k, v in IDLE.items() if k not in ("sheath_r", "sheath_l", "pull", "off")}})])

# ---- attacks. thumb = where the blade points, reach = where the edge travels ----
G = {k: v for k, v in GUARD.items()}
def cut(*pts): return [(t, dict(hand_r=h, thumb_r=b, reach_r=e)) for t, h, b, e in pts]
# Blows of real swordsmen. The keys bring the furthest reach of the blade to the moment kit/sword.gd strikes (times the clip's speed): .138, .138, .196, .45
SWORD = {**RELAXED, "grip_r": (1,)}
clip("light1", .46, [], base=SWORD, src=[(0, "Sword_Regular_A", .09), (.138, "Sword_Regular_A", .23), (.31, "Sword_Regular_A", .40), (.46, "Sword_Regular_A_Rec", .20)])
clip("light2", .46, [], base=SWORD, src=[(0, "Sword_Regular_B", .07), (.138, "Sword_Regular_B", .235), (.27, "Sword_Regular_B", .38), (.46, "Sword_Regular_B_Rec", .20)])
clip("light3", .60, [], base=SWORD, src=[(0, "Sword_Regular_C", .40), (.11, "Sword_Regular_C", .57), (.196, "Sword_Regular_C", .665), (.36, "Sword_Regular_C", .82), (.60, "Sword_Regular_C", 1.40)])
clip("heavy", 1.0, [], base=SWORD, src=[(0, "Sword_Heavy_Combo", 2.24), (.36, "Sword_Heavy_Combo", 2.46), (.45, "Sword_Heavy_Combo", 2.565), (.66, "Sword_Heavy_Combo", 2.80), (1.0, "Sword_Idle", 0)])
clip("air_attack", .45, [(0, {**APEX, **S_UP}), (.08, dict(spine=(-8, 0, -18), hiprot=(6, 0, -10), ball_l=(.12, -.30, .46), ball_r=(.12, .16, .24))), (.18, dict(spine=(36, 0, 18), hiprot=(30, 0, 12), ball_l=(.12, -.10, .30), ball_r=(.12, .22, .22), hand_l=(.44, .16, 1.30))), (.28, dict(spine=(36, 0, 18), hiprot=(28, 0, 12))), (.45, {**FALL, **S_FALL})]
    +cut((.08, (.18, -.02, 1.64), (.1, .85, .45), (0, -.6, .85)), (.125, (.12, -.46, 1.52), (0, -.55, .85), (0, -.9, -.45)), (.16, (.08, -.54, 1.18), (0, -.95, -.25), (0, .2, -1)), (.20, (.05, -.34, .94), (-.05, -.35, -.95), (0, .95, -.35)), (.28, (.05, -.34, .94), (-.05, -.30, -.95), (0, .95, -.35))), frames=AIR)
clip("draw_cut", .56, [(0, {**IDLE, "sheath_r": 0, "off": .05, "pull": .02}), (.10, dict(sheath_r=1, off=.03, pull=.01, grip_r=.05, spine=(12, 0, 32), hips=(0, 0, -.12), elbow_r=(.8, -.35, .25), head=(6, 0, 4))), (.13, dict(off=0, pull=0, grip_r=.2)), (.18, dict(off=0, pull=0, grip_r=1, sheath_r=1, spine=(12, 0, 36), hiprot=(6, 0, 20), hips=(0, -.02, -.16))), (.26, dict(pull=.44, sheath_r=1, spine=(18, 0, 42), hiprot=(10, 0, 20), elbow_r=(.9, .2, .0), grip_r=1, ball_r=(.11, -.40, .06), foot_r=(-8, 2))), (.29, dict(sheath_r=.0)), (.33, dict(spine=(4, 0, -30), hiprot=(8, 0, -10), hips=(0, -.14, -.16), ball_r=(.10, -.56, .010), foot_r=(0, 2), ball_l=(.15, .16, .012), foot_l=(34, 30))), (.40, dict(spine=(3, 0, -32), hips=(0, -.14, -.16))), (.56, {k: v for k, v in G.items()})]
    +[(0, dict(sheath_l=0)), (.10, dict(sheath_l=1, grip_l=.3)), (.15, dict(grip_l=.8)), (.27, dict(sheath_l=1, grip_l=.8)), (.40, dict(sheath_l=0, grip_l=.4))]+cut((.20, (-.02, -.48, 1.16), (-.85, .30, .1), (.1, -1, 0)), (.26, (-.02, -.48, 1.16), (-.95, -.15, .1), (.2, -1, .1)), (.30, (.20, -.55, 1.24), (-.50, -.85, .15), (.80, -.55, .10)), (.34, (.48, -.28, 1.34), (.55, -.75, .35), (.75, .35, .2)), (.40, (.50, -.18, 1.36), (.35, -.45, .85), (.7, .4, .3))))
UP = dict(own_r=.95, hand_r=(.06, -.46, 1.15), thumb_r=(-.80, -.25, .55), reach_r=(.25, -.9, .2), elbow_r=(.8, .4, -.5))  # the blade across, before the face
clip("parry", .45, [(0, dict(UP, own_r=.3)), (.06, UP), (.24, UP), (.45, dict(own_r=0))], base={**SWORD, "own_r": (0,)}, frames=dict(frame_r="w"), src=[(0, "Sword_Block", .04), (.06, "Sword_Block", .13), (.20, "Sword_Block", .35), (.45, "Sword_Block", .95)])
HURT = dict(hips=(0, .10, -.10), hiprot=(-8, 0, -10), spine=(-12, 6, -14), head=(-16, 0, -10), hand_l=(.42, -.22, 1.24), reach_l=(.5, -.8, .2), hand_r=(.44, -.18, 1.16), reach_r=(.5, -.8, .1), grip_l=(.1,), ball_l=(.13, .20, .012), foot_l=(10, 24), ball_r=(.12, -.20, .010))
act("hurt", .34, [(0, "Hit_Chest", 0), (.34, "Hit_Chest", 1/3)], base=dict(bow=(-10, 0, -8)))
clip("die", 1.3, [], base=RELAXED, src=[(0, "Death01", 0), (1.3, "Death01", 1.45)])

# ---- ledge and hook ----
LEDGE = (1.63, -.29); EDGE = dict(reach_l=(0, -.95, -.35), thumb_l=(-1, 0, 0), reach_r=(0, -.95, -.35), thumb_r=(-1, 0, 0), grip_l=(.42,), grip_r=(.42,))
HANG = dict(EDGE, hips=(0, .02, .02), hiprot=(-4, 0, 0), spine=(2, 0, 0), head=(-26, 0, 0), hand_l=(.21, LEDGE[1], LEDGE[0]), hand_r=(.21, LEDGE[1], LEDGE[0]), ball_l=(.10, -.20, .16), foot_l=(26, 5), ball_r=(.11, -.16, .02), foot_r=(34, 5), elbow_l=(.9, .2, -.6), elbow_r=(.9, .2, -.6))
def sway(p, g): w = S2(TAU*p); add(g, "hips", .010*w, 0, 0); add(g, "ball_l", .0, .02*w, 0); add(g, "ball_r", 0, -.02*S2(TAU*p+.7), 0)
WH = dict(frame_l="w", frame_r="w")
clip("ledge_hang-loop", 2.0, [], True, HANG, WH, sway)
def climb_root(p): return LEDGE[0]*smooth(0, .72, p), -.62*smooth(.42, 1, p)  # the same path is in body.gd
def climb(p, g):  # palms stay on the edge while the body travels past them
    z, y = climb_root(p); k = 1-smooth(.43, .62, p)
    for s in "lr":
        a = (.21, LEDGE[1]-y, LEDGE[0]-z); f = g["hand_"+s]; g["hand_"+s] = tuple(q*k+w*(1-k) for q, w in zip(a, f))
clip("ledge_climb", .62, [(0, HANG), (.18, dict(spine=(16, 0, 0), hiprot=(6, 0, 0), head=(-10, 0, 0), ball_l=(.12, -.22, .34), ball_r=(.12, -.16, .12), elbow_l=(1, .5, .3), elbow_r=(1, .5, .3))), (.34, dict(hips=(0, .02, -.16), spine=(30, 0, 0), hiprot=(30, 0, 0), head=(0, 0, 0), ball_l=(.13, -.32, .40), foot_l=(10, 8), ball_r=(.12, .08, .10), foot_r=(50, 5), grip_l=.2, grip_r=.2, reach_l=(-.2, -.95, 0), reach_r=(-.2, -.95, 0))), (.46, dict(hips=(0, .02, -.26), spine=(28, 0, 0), hiprot=(30, 0, 0), ball_l=(.12, -.22, .02), foot_l=(0, 10), ball_r=(.12, .12, .14), foot_r=(44, 8), **both(hand=(.30, -.24, .64), reach=(0, -.7, -.7), thumb=(-.8, -.5, .2), elbow=(.8, .8, .1)))), (.62, {**IDLE})], frames=WH, fn=climb)
THROW = [(0, {**IDLE}), (.08, dict(hand_l=(-.05, -.24, .98), reach_l=(-.35, -.35, -.85), thumb_l=(-.4, -.8, .3), grip_l=.05, spine=(10, 0, -8), head=(0, 0, 0))), (.11, dict(grip_l=1, hand_l=(-.05, -.24, .97))), (.17, dict(hand_l=(.34, -.20, 1.08), reach_l=(.5, -.7, -.2), elbow_l=(.8, .4, -.6))), (.225, dict(hand_l=(.46, -.12, 1.22), reach_l=(.8, -.5, .3), thumb_l=(-.4, .1, .9), elbow_l=(.8, .4, -.6), spine=(-10, 0, 30), hips=(0, .05, -.10), grip_l=1)), (.32, dict(hand_l=(.12, -.48, 1.50), reach_l=(-.05, -1, .25), thumb_l=(-.6, 0, .8), spine=(14, 0, -28), hips=(0, -.10, -.12), ball_r=(.12, -.36, .010), ball_l=(.12, .14, .012), foot_l=(30, 14), grip_l=.0, elbow_l=(.7, .3, -.6))), (.42, dict(hand_l=(.12, -.47, 1.52), spine=(12, 0, -24), grip_l=1, hips=(0, -.09, -.12)))]
two("hook_throw", .42, THROW, right=[(0, ARMED), (.19, dict(ARMED, hand_r=(.30, -.34, 1.10))), (.42, dict(ARMED, hand_r=(.36, .06, 1.02), thumb_r=(.3, .5, .6)))])
two("hook_pull", .6, [(0, dict(hips=(0, 0, 0), hiprot=(44, 0, -10), spine=(-8, 0, -22), head=(-14, 0, 0), ball_l=(.12, .20, .06), foot_l=(66, 4), ball_r=(.12, .02, .30), foot_r=(56, 4), hand_l=(.08, -.24, 1.72), reach_l=(-.1, -.4, .9), thumb_l=(-.6, .3, .7), grip_l=1, elbow_l=(.8, .2, -.6), hand_r=(.33, .02, .84), reach_r=(.25, .1, -.95), thumb_r=(-.3, -.9, 0)))], True, frames=AIR, fn=wind, right=[(0, dict(ARMED, hand_r=(.36, .14, 1.02), thumb_r=(.3, .7, -.3), reach_r=(.6, -.2, -.6)))])
clip("drink", 1.2, [(0, IDLE), (.20, dict(hand_l=(.20, .06, .98), reach_l=(-.4, .5, -.7), thumb_l=(-.6, -.7, 0), grip_l=.1)), (.27, dict(grip_l=1, hand_l=(.20, .06, .97))), (.39, dict(hand_l=(.36, -.26, 1.10), reach_l=(-.3, -.9, .1), thumb_l=(-.5, .1, .85), elbow_l=(.7, .5, -.7), grip_l=1)), (.52, dict(hand_l=(.02, -.27, 1.30), reach_l=(-.85, -.30, .25), thumb_l=(-.15, .25, .95), grip_l=1, elbow_l=(.55, -.25, -1), head=(-6, 0, 0), spine=(-3, 0, 0))), (.66, dict(hand_l=(.00, -.255, 1.345), thumb_l=(-.30, .75, .55), head=(-26, 0, 0), spine=(-8, 0, 0))), (.92, dict(hand_l=(.00, -.255, 1.345), thumb_l=(-.30, .78, .52), head=(-28, 0, 0), spine=(-8, 0, 0), grip_l=1)), (1.2, IDLE)])
clip("use", .8, [(0, IDLE), (.25, dict(hand_r=(.10, -.40, 1.48), reach_r=(-.1, -.6, .8), thumb_r=(-.95, 0, -.1), elbow_r=(.8, .2, -.7), grip_r=.05, spine=(2, 0, 14), head=(-8, 0, 0))), (.32, dict(grip_r=1)), (.44, dict(hand_r=(.08, -.36, 1.26), reach_r=(-.1, -.9, .35), spine=(12, 0, 12), grip_r=1, hips=(0, 0, -.08))), (.54, dict(grip_r=.1)), (.8, IDLE)])
clip("ring", 1.5, [(0, IDLE), (.18, dict(hand_l=(.24, -.02, .93), grip_l=.1)), (.26, dict(grip_l=1)), (.46, dict(hand_l=(.25, -.37, 1.24), reach_l=(-.12, -1, .12), elbow_l=(.8, .3, -.8), grip_l=1, thumb_l=(-.1, .35, .95), head=(-3, 0, -6), spine=(0, 0, -6))), (0.58, dict(hand_l=(.25, -.44, 1.21), thumb_l=(-.1, -.55, .85), grip_l=1)), (0.70, dict(hand_l=(.25, -.36, 1.26), thumb_l=(-.1, .40, .85), grip_l=1)), (0.82, dict(hand_l=(.25, -.44, 1.21), thumb_l=(-.1, -.55, .85), grip_l=1)), (0.94, dict(hand_l=(.25, -.36, 1.26), thumb_l=(-.1, .40, .85), grip_l=1)), (1.12, dict(hand_l=(.25, -.36, 1.22), thumb_l=(-.1, .1, 1), grip_l=1, head=(-5, 0, -4))), (1.5, IDLE)])

# ---- swimming. The body lies along its own axis: Z is towards the head, -Y is down into the water ----
SWIM = dict(frame_feet="b"); LONG = dict(hips=(0, 0, 0), headw=(0,), foot_l=(62, -4), foot_r=(62, -4), knee_l=(.05, -1, 0), knee_r=(.05, -1, 0))
STROKE = [(.00, (.13, -.12, 1.755), (0, -.35, 1), (.5, .6, .2)), (.12, (.13, -.13, 1.785), (0, -.20, 1), (.7, .5, .1)), (.24, (.19, -.34, 1.60), (-.05, -.75, .75), (.9, .5, .2)), (.36, (.08, -.42, 1.32), (-.25, -1, -.05), (.95, .2, .1)), (.47, (.12, -.28, 1.00), (-.1, -.85, -.5), (.8, .7, .1)), (.56, (.21, -.05, .84), (0, -.2, -1), (.5, .9, .1)), (.66, (.35, .03, 1.02), (.1, -.6, -.8), (.35, 1, .1)), (.78, (.42, -.04, 1.36), (.1, -.9, .1), (.2, 1, .1)), (.90, (.24, -.04, 1.64), (0, -.55, .85), (.5, .8, .1))]
def crawl(p, g):
    for s, o in (("l", 0), ("r", .5)):
        q = (p+o) % 1
        for k, i in (("hand_", 1), ("reach_", 2), ("elbow_", 3)): g[k+s] = cyc([(e[0], e[i]) for e in STROKE], q)
        g["thumb_"+s] = (-1, -.02, 0); g["grip_"+s] = (.06+.22*smooth(.56, .66, q)*(1-smooth(.80, .92, q)),); g["shrug_"+s] = (8*max(0, math.cos(TAU*(q-.12))),)
        w = S2(TAU*(3*p)+(0 if s == "l" else math.pi)); g["ball_"+s] = (.085, .015+.15*w, -.02+.05*max(0, w)); g["foot_"+s] = (58-16*S2(TAU*3*p+(0 if s == "l" else math.pi)-1.1), -4)
    roll = -34*math.cos(TAU*(p-.12)); b = smooth(.06, .18, p)*(1-smooth(.30, .44, p)); g["hiprot"] = (84, 0, roll*.75); g["spine"] = (-6, 0, roll*.35); g["head"] = (-24, -10*b, -roll*.8+roll*0-62*b*-1*-1)
clip("crawl-loop", 1.05, [], True, LONG, SWIM, crawl)
def undulate(p, g): add(g, "hips", 0, 0, .03*S2(TAU*(p-.15)))
FL = dict(ball_l=(.07, .0, -.045), ball_r=(.07, .0, -.045), foot_l=(66, -6), foot_r=(66, -6), knee_l=(.1, -1, 0), knee_r=(.1, -1, 0)); both = lambda **k: {f"{a}_{s}": v for a, v in k.items() for s in "lr"}
clip("breast-loop", 1.35, [(0, {**both(hand=(.05, -.09, 1.785), reach=(-.05, -.05, 1), thumb=(-1, -.25, 0), elbow=(.9, .3, 0), grip=.04), **FL, "hiprot": (84, 0, 0), "spine": (0, 0, 0), "head": (-14, 0, 0)}),
    (.17, both(hand=(.36, -.16, 1.62), reach=(.45, -.30, .85), thumb=(-.6, -.75, .1), elbow=(.6, .8, .2))), (.32, both(hand=(.40, -.30, 1.44), reach=(.05, -.95, .25), thumb=(-.95, 0, .3), elbow=(.8, .6, .4))), (.44, {**both(hand=(.13, -.36, 1.24), reach=(-.75, -.60, .25), thumb=(-.3, .2, .95), elbow=(.95, .2, -.1)), "spine": (-20, 0, 0), "hiprot": (72, 0, 0), "head": (-26, 0, 0)}), (.56, both(hand=(.05, -.25, 1.38), reach=(-.15, -.35, 1), thumb=(-1, .1, .1), elbow=(.8, .2, -.6))), (.76, {**both(hand=(.05, -.12, 1.69), reach=(-.05, -.1, 1), thumb=(-1, -.1, 0)), "spine": (2, 0, 0), "hiprot": (88, 0, 0), "head": (-4, 0, 0)}), (.90, both(hand=(.05, -.09, 1.785), reach=(-.05, -.05, 1), thumb=(-1, -.25, 0))),
    (.40, FL), (.62, {**both(ball=(.13, .12, .50), foot=(18, 30), knee=(.75, -1, .1))}), (.70, both(ball=(.27, .06, .47), foot=(-18, 62), knee=(1.0, -.8, .1))), (.80, both(ball=(.40, -.03, .24), foot=(0, 60), knee=(.9, -1, 0))), (.92, both(ball=(.24, .03, .02), foot=(40, 24), knee=(.4, -1, 0))), (1.03, FL)], True, LONG, SWIM, undulate)
def eggbeater(p, g):
    for s, o in (("l", 0), ("r", .5)):
        a = TAU*(p+o); m = TAU*2*p+(0 if s == "l" else 1.2); g["hand_"+s] = (.37+.10*S2(m), -.30, 1.14+.018*S2(m*2)); g["reach_"+s] = (.55+.15*math.cos(m), -.85, -.05); g["thumb_"+s] = (-.8, -.45, .28*math.cos(m)); g["elbow_"+s] = (.8, .5, -.5)
        g["ball_"+s] = (.24+.10*math.cos(a), -.12+.13*S2(a), .20+.07*math.cos(a+.6)); g["foot_"+s] = (16+26*S2(a+.8), 34+16*math.cos(a)); g["knee_"+s] = (.7, -1, .2); g["grip_"+s] = (.10,)
    add(g, "hips", 0, 0, .012*S2(TAU*2*p)); g["spine"] = (4, 2*S2(TAU*p), 4*S2(TAU*p))
clip("tread-loop", 1.5, [], True, dict(hiprot=(9, 0, 0), head=(-6, 0, 0), hips=(0, 0, 0)), SWIM, eggbeater)
ARROW = {**both(hand=(.05, -.09, 1.785), reach=(-.05, -.05, 1), thumb=(-1, -.25, 0), elbow=(.9, .3, 0), grip=.04), **FL}
clip("dive", .60, [(0, {**RISE, "hiprot": (20, 0, 0)}), (.22, {**ARROW, "hiprot": (70, 0, 0), "spine": (34, 0, 0), "head": (30, 0, 0), "headw": (0,), "ball_l": (.09, -.24, .16), "ball_r": (.09, -.24, .16)}), (.45, dict(hiprot=(142, 0, 0), spine=(8, 0, 0), head=(4, 0, 0), headw=0, **FL)), (.60, {**ARROW, "hiprot": (146, 0, 0), "spine": (0, 0, 0), "head": (0, 0, 0)})], frames=SWIM, base=LONG)
clip("swim_dash", .5, [(0, {**ARROW, "hiprot": (84, 0, 0), "head": (-6, 0, 0)}), (.12, both(ball=(.07, .20, .16), foot=(50, -4))), (.26, both(ball=(.07, -.16, .02), foot=(72, -4))), (.40, both(ball=(.07, .10, .0), foot=(60, -4))), (.5, {**ARROW})], frames=SWIM, base=LONG)
