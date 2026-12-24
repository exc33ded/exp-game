"""The playable characters of Beneath the Held Sea, plus one Oilskin. Loaded by the mock scripts inside Blender."""
import math, os, bpy
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"E:\Projects\Exp-Game\new-exp\art"
def load(n): exec(compile(open(os.path.join(HERE, n), encoding="utf-8").read(), n, "exec"), globals())
load("rig.py")
M = material
INKY, WHITE = M("black", (0.018, 0.014, 0.03), .35), M("white", (.86, .83, .76), .4)
BROWN, WINE = M("brown", (.075, .032, .018)), M("wine", (.25, .03, .04))
sin, cos, pi = math.sin, math.cos, math.pi
def both(fn): fn(1), fn(-1)
load("parts.py")
LINE = M("line", (0, 0, 0))
SKIN_A, SKIN_B, SKIN_C, SKIN_D = M("skin a", (.62, .33, .19)), M("skin b", (.23, .10, .05)), M("skin c", (.42, .20, .10)), M("skin d", (.74, .47, .34))
MUSTARD, MUSTARD2 = M("mustard", (.86, .42, .025)), M("mustard dark", (.52, .22, .015))
NAVY, NAVY2, CORAL = M("navy", (.03, .065, .17)), M("deep navy", (.012, .026, .075)), M("coral", (.86, .13, .07))
CREAM, TEAL, TEAL2 = M("cream", (.74, .62, .43)), M("teal", (.015, .29, .31)), M("teal dark", (.008, .13, .16))
HIDE, HIDE2, BRASS = M("leather", (.24, .095, .035), .6), M("dark leather", (.07, .035, .022), .6), M("brass", (.80, .45, .11), .3, .7)
STEEL, IRON, ROPE = M("steel", (.62, .68, .74), .25, .7), M("iron", (.12, .14, .17), .5, .6), M("rope", (.63, .43, .19))
SILVER, GLINT, GREY = M("silver hair", (.72, .80, .82)), M("glint", (1, .62, .16), .4, 0, 4), M("grey cloth", (.23, .25, .29))
RUST, PLUM, PLUM2, BLACKH = M("rust", (.42, .10, .03)), M("plum", (.27, .035, .14)), M("plum dark", (.10, .014, .06)), M("black hair", (.022, .017, .03))
GUARD, PEARL, SLATE = M("guard blue", (.07, .20, .50)), M("pearl", (.80, .82, .80), .4, .15), M("slate", (.13, .19, .25))
OLIVE, CRAB, CRAB2 = M("oilskin olive", (.20, .23, .07), .45), M("crab", (.88, .17, .05), .4), M("crab dark", (.42, .05, .03), .5)

def limbs(c, sleeve, trouser, boot, glove, cuff=None, bulk=1.0, bare_from=None, skin=None, boots=True):
    def one(s):
        k = bulk
        c.leg(s, [(0, .088*k, .095*k), (.3, .086*k, .094*k), (.75, .068*k, .074*k), (1, .064*k, .070*k, -.006), (1.25, .062*k, .072*k, .006), (1.5, .058*k, .066*k, .008), (1.95, .05*k, .056*k)], trouser)
        if boots:
            c.leg(s, [(1.27, .080*k, .086*k, .004), (1.36, .086*k, .093*k, .006), (1.42, .070*k, .078*k, .006), (1.7, .063*k, .071*k, .006), (1.95, .053*k, .061*k, .004), (2.05, .050*k, .058*k)], boot)
        c.boot(s, boot, HIDE2, 1.0 + (k-1)*.5)
        up = skin if bare_from is not None else sleeve
        c.arm(s, [(-.12, .076*k, .076*k), (.05, .086*k, .086*k), (.4, .070*k, .070*k), (.85, .061*k, .059*k), (1, .058*k, .056*k), (1.4, .056*k, .054*k), (1.98, .046*k, .044*k)], up)
        if bare_from is not None: c.arm(s, [(-.14, .082*k, .082*k), (.05, .094*k, .094*k), (bare_from, .086*k, .084*k)], sleeve)
        if cuff: c.arm(s, [(1.3, .066*k, .064*k), (1.42, .070*k, .068*k), (1.9, .056*k, .054*k), (1.98, .056*k, .054*k)], cuff)
        c.hand(s, glove, 1.15*(1+(k-1)*.6), grip=True)
    both(one)

def belt(c, mat=None, w=1.0):
    c.upright([(1.0, .172*w, .135*w), (1.02, .180*w, .142*w), (1.07, .170*w, .134*w), (1.08, .158*w, .124*w)], mat or HIDE2, {"hips": .6, "spine": .4}, sides=10)
    c.box((0, -.142*w, 1.043), (.075, .03, .06), BRASS, {"hips": .6, "spine": .4})

def blade(c, bone, length, width, thick, mat=None, guard=.09, grip=.16, curve=0.0, tip=.18):
    """A blade held in the fist, pointing forward when the arm is straight out."""
    o = c.bones[bone][0]; s = 1 if o.x > 0 else -1
    P = lambda a, up=0: o + V((.105*s, -a, -.036 + up))
    c.path([P(-grip), P(.07)], [.021, .021], HIDE2, bone, sides=6)
    c.path([P(-grip-.03), P(-grip)], [.03, .03], BRASS, bone, sides=6)
    c.box(P(.085), (.035, .03, guard*2), BRASS, bone)
    n, rows = 7, []
    for i in range(n):
        t = i/(n-1); w = width*(1-.12*t) if i < n-1 else width*tip
        rows.append((P(.10+length*t, curve*t*t), (thick, 0, 0) if i < n-1 else (thick*.3, 0, 0), (0, 0, w), bone))
    c.loft(rows, mat or STEEL, sides=6, square=1, turn=0, flat=True)

def locks(c, P, H, mat, spikes, cap=True):
    if cap: c.loft([(P(0, y, z), (a*H, 0, 0), (0, b*H, 0), "head") for z, a, b, y in ((.12, .128, .09, .064), (.20, .141, .116, .044), (.27, .143, .150, .012), (.34, .119, .131, .012), (.385, .055, .065, .015))], mat, sides=10)
    for a, b, d, r in spikes:
        c.path([P(*a), P(*b), P(*d)], [r*H, r*.78*H, .004], mat, "head", sides=5)

FRINGE = [((x, -.07, .345), (x+k*.6, -.155, .315), (x+k*1.5, -.168, .315-l*.75), .043) for x, l, k in ((-.105, .10, -.03), (-.06, .13, -.045), (-.01, .12, -.055), (.045, .10, -.06), (.09, .09, -.035))]
TUFT = [((x*.8, .05, z), (x+dx*.55, .12, z+dz*.4), (x+dx, .17, z+dz), .056) for x, z, dx, dz in ((-.10, .31, -.10, -.02), (.10, .31, .10, 0), (0, .37, .05, .09), (-.06, .36, -.07, .07), (.07, .355, .10, .05), (-.11, .20, -.06, -.09), (.11, .20, .06, -.09), (-.05, .15, -.03, -.09), (.05, .15, .03, -.09), (0, .24, 0, -.02))]

def scarf(c, mat, tail=True):
    c.upright([(1.44, .135, .118, .008), (1.475, .150, .135, .005), (1.525, .128, .118, .003), (1.555, .098, .095, .003)], mat, "chest", sides=10)
    if tail:
        c.loft([((.07+x, y, z), (w, 0, 0), (0, .016, 0), g) for z, y, x, w, g in ((1.50, .10, 0, .055, "chest"), (1.36, .185, .02, .065, "cape1"), (1.18, .235, .03, .075, {"cape1": .4, "cape2": .6}), (.98, .27, .05, .085, "cape2"))], mat, sides=6)

def coil(c, mat=None, at=(.02, 0, 1.24), r=.215):
    for k in range(3):
        pts, ws = [], []
        for i in range(17):
            a = math.tau*i/16
            x, z = cos(a)*(r+.012*k), sin(a)*(r+.02)
            pts.append((at[0]+x*.80+z*.12, (-.150 if sin(a*1)*0+cos(a+.0) < 2 else 0)-.012*k if True else 0, at[2]+z*.95)); ws.append("chest")
        c.path([(p[0]*.9, .165+.018*k, p[2]) for p in pts], [.017]*17, mat or ROPE, ws, sides=5)
    c.path([(.17, .05, 1.03), (.10, -.140, 1.16), (-.06, -.150, 1.34), (-.15, -.05, 1.475), (-.12, .10, 1.42), (.08, .155, 1.14), (.17, .05, 1.03)], [.017]*7, mat or ROPE, ["hips", "spine", "chest", "chest", "chest", "spine", "hips"], wide=1.4, sides=5)

def hook(c):
    c.path([(-.20, .0, 1.04), (-.215, -.01, .93)], [.016, .016], IRON, "hips", sides=5)
    for k in (-1, 0, 1):
        c.path([(-.215, -.01, .93), (-.225, -.01+.07*k, .875), (-.23, -.01+.10*k, .945)], [.015, .013, .004], IRON, "hips", sides=5)

CAPE = {"cape1": (V((0, .12, 1.42)), V((0, .17, 1.17)), "chest"), "cape2": (V((0, .17, 1.17)), V((0, .20, .88)), "cape1")}
def finish(c, scene):
    c.build(scene, LINE); c.skin.modifiers.remove(c.skin.modifiers["Outline"]); c.skin.data.materials.pop(); return c

def kit(scene, look, name=None):
    """look: 'runner' yellow jacket and coral scarf, 'diver' patched diving gear, 'glint' wave-marked."""
    c = Char(name or "kit_"+look, human(extra=CAPE)); H = 1.06
    if look == "runner":
        torso(c, CREAM); P = head(c, SKIN_C, brow=BLACKH, size=H, smile=1); locks(c, P, H, BLACKH, FRINGE+TUFT)
        limbs(c, MUSTARD, NAVY, HIDE, SKIN_C, MUSTARD2)
        c.upright([(1.02, .184, .150), (1.12, .180, .146), (1.24, .196, .150), (1.36, .208, .146), (1.44, .175, .122), (1.485, .115, .10)], MUSTARD, {"spine": .4, "chest": .6}, sides=10)
        skirt(c, [(1.05, .186, .150), (.96, .205, .168), (.86, .226, .192), (.83, .232, .198)], MUSTARD, stiff=.1)
        skirt(c, [(.845, .236, .202), (.81, .240, .206)], MUSTARD2, stiff=.1)
        for z in (1.15, 1.25, 1.35): c.blob((0, -.158, z), .016, BRASS, "chest", sides=6, rows=4)
        belt(c, w=1.12); scarf(c, CORAL); coil(c); hook(c)
    elif look == "diver":
        torso(c, TEAL); P = head(c, SKIN_C, brow=BROWN, size=H, smile=1); locks(c, P, H, BROWN, FRINGE[:3]+TUFT)
        limbs(c, TEAL, TEAL2, HIDE, HIDE2, HIDE, bulk=1.08)
        c.upright([(1.03, .175, .138), (1.12, .172, .138), (1.24, .186, .142), (1.33, .196, .138)], HIDE, {"spine": .4, "chest": .6}, sides=10)
        c.upright([(1.36, .245, .185, .005), (1.40, .240, .180, .005), (1.46, .175, .150, .005), (1.50, .130, .125, .003), (1.545, .132, .127, .003)], BRASS, "chest", sides=14, square=.95)
        for i in range(8):
            a = math.tau*i/8+.2; c.blob((.222*cos(a), .165*sin(a)+.005, 1.415), .017, HIDE2, "chest", sides=6, rows=4)
        c.box((.215, 0, 1.44), (.16, .20, .07), BRASS, {"chest": .5, "arm_l": .5}, Ry(22), .7)
        for s in (1, -1):  # goggles pushed up on the forehead
            c.loft([(P(.057*s, y, .285), (r, 0, 0), (0, 0, r), "head") for y, r in ((-.115, .056), (-.170, .054))], BRASS, sides=10, square=1)
            c.loft([(P(.057*s, y, .285), (r, 0, 0), (0, 0, r), "head") for y, r in ((-.168, .041), (-.176, .038))], M("lens", (.10, .62, .66), .15, 0, .6), sides=10, square=1)
        c.path([P(-.13, -.06, .285), P(-.15, .05, .28), P(0, .17, .27), P(.15, .05, .28), P(.13, -.06, .285)], [.022]*5, HIDE2, "head", sides=5)
        skirt(c, [(1.04, .176, .140), (.93, .198, .166), (.84, .208, .180)], HIDE, stiff=.1)
        belt(c, w=1.1); hook(c)
        c.box((0, .19, 1.24), (.25, .13, .30), HIDE2, "chest", None, .85)
        c.loft([((.0, .19, z), (r, 0, 0), (0, r, 0), "chest") for z, r in ((1.08, .05), (1.10, .075), (1.38, .075), (1.42, .04))], BRASS, sides=10, square=1)
        for z in (.945,): c.box((.18, -.06, z), (.08, .10, .11), CORAL, "hips", Ry(-8))
    else:
        torso(c, NAVY); P = head(c, SKIN_C, eye=GLINT, brow=SILVER, size=H)
        long = [((x, .06, .30), (x*1.35, .15, .16), (x*1.25+.02, .175, -.05), .058) for x in (-.09, -.03, .03, .09)] + [((.10, -.05, .31), (.152, -.05, .18), (.135, -.045, .01), .040), ((-.10, -.05, .31), (-.152, -.05, .18), (-.135, -.045, .01), .040)]
        locks(c, P, H, SILVER, FRINGE+long)
        limbs(c, NAVY, NAVY2, CREAM, SKIN_C, None, bare_from=.55, skin=SKIN_C)
        for z in (.12, .20, .28, .36): both(lambda s: c.leg(s, [(2-(z-.1)/.4-.045, .068, .076, .005), (2-(z-.1)/.4+.045, .066, .074, .005)], HIDE))
        for q in ((.62, .75, .92, 1.08), (1.2, 1.42, 1.66, 1.9)):  # glint running under the skin of the left arm
            sh, el, wr = (c.bones[b][0] for b in ("arm_l", "fore_l", "hand_l"))
            c.path([(sh.lerp(el, p) if p < 1 else el.lerp(wr, p-1))+V((0, -.052, .022*(-1)**i)) for i, p in enumerate(q)], [.004, .013, .012, .003], GLINT, "arm_l" if q[0] < 1 else "fore_l", sides=5)
        c.path([(.03, -.128, 1.20), (.08, -.134, 1.29), (.05, -.128, 1.36), (.12, -.105, 1.42)], [.004, .012, .011, .004], GLINT, "chest", sides=5)
        skirt(c, [(1.06, .160, .126), (.92, .205, .172), (.74, .240, .218), (.60, .262, .245)], NAVY, stiff=.05)
        skirt(c, [(.625, .262, .245), (.585, .268, .251)], GLINT, stiff=.05)
        c.upright([(1.01, .178, .140), (1.05, .184, .146), (1.11, .172, .136)], CORAL, {"hips": .5, "spine": .5}, sides=10)
        c.path([(.12, -.11, 1.06), (.16, -.17, .94), (.15, -.17, .76)], [.035, .045, .006], CORAL, ["hips", "hips", "thigh_l"], wide=1.4, sides=5)
        c.upright([(1.37, .216, .155, .008), (1.44, .200, .145, .008), (1.51, .125, .112, .006), (1.545, .102, .098, .004)], NAVY2, "chest", sides=12); hook(c)
    blade(c, "hand_r", .52, .038, .010, curve=.05, tip=.35)
    return finish(c, scene)

def bastian(scene):
    b = human(shx=.235, elx=.52, wrx=.78, lx=.125, extra=CAPE); c = Char("bastian", b, 1.13)
    torso(c, CREAM, 1.42, 1.45); P = head(c, SKIN_B, brow=BLACKH, size=1.0, wide=1.08)
    locks(c, P, 1.0, BLACKH, [])
    for x, y, z in ((-.09, -.09, .02), (-.05, -.13, -.01), (0, -.145, -.03), (.05, -.13, -.01), (.09, -.09, .02)): c.path([P(x*1.15, y+.02, .055), P(x*1.15, y, z), P(x*.7, y+.01, z-.09)], [.04, .043, .006], BLACKH, "head", sides=5)
    limbs(c, CREAM, SLATE, HIDE2, SKIN_B, HIDE, bulk=1.38, bare_from=.62, skin=SKIN_B)
    c.upright([(.99, .245, .200), (1.12, .235, .195), (1.24, .268, .200), (1.36, .280, .190), (1.43, .235, .150)], RUST, {"spine": .4, "chest": .6}, sides=10)
    skirt(c, [(1.03, .245, .200), (.88, .272, .232), (.72, .285, .255)], RUST, stiff=.1); belt(c, w=1.52)
    c.box((-.30, 0, 1.47), (.24, .27, .09), IRON, {"chest": .4, "arm_r": .6}, Ry(-18), .7); c.box((-.33, 0, 1.40), (.22, .25, .07), IRON, {"chest": .2, "arm_r": .8}, Ry(-28), .8)
    # anchor fluke on a mast end
    o = c.bones["hand_r"][0]; Q = lambda a, z=0: o + V((-.115, -a, -.04+z))
    c.path([Q(-.42), Q(1.0)], [.032, .036], HIDE, "hand_r", sides=7); c.path([Q(.45), Q(1.42)], [.05, .055], IRON, "hand_r", sides=7)
    for a in (.42, .62, .82): c.path([Q(a-.03), Q(a+.03)], [.066, .066], ROPE, "hand_r", sides=7)
    c.loft([(Q(a, z), (.030, 0, 0), (0, d*.5, d), "hand_r") for a, z, d in ((1.36, 0, .10), (1.38, .18, .12), (1.24, .36, .10), (1.02, .48, .012))], IRON, sides=6, flat=True)
    c.loft([(Q(a, z), (.030, 0, 0), (0, d*.5, -d), "hand_r") for a, z, d in ((1.36, 0, .10), (1.38, -.18, .12), (1.24, -.36, .10), (1.02, -.48, .012))], IRON, sides=6, flat=True)
    return finish(c, scene)

def sabela(scene):
    c = Char("sabela", human(shx=.160, elx=.415, wrx=.645, lx=.088, extra=CAPE), .98); torso(c, PLUM2, .88, .9); H = 1.04
    P = head(c, SKIN_D, brow=M("red hair", (.50, .07, .02)), size=H, wide=.96, smile=1); RED = M("red hair", (.50, .07, .02))
    locks(c, P, H, RED, FRINGE)
    c.path([P(.02, .13, .30), P(.04, .25, .27), P(.05, .28, .08), P(.03, .22, -.14)], [.055, .072, .055, .005], RED, ["head", "head", "head", "head"], sides=6); c.path([P(.02, .125, .30), P(.03, .165, .295)], [.05, .05], BRASS, "head", sides=7)
    limbs(c, PLUM2, INKY, HIDE2, HIDE2, HIDE, bulk=.88, bare_from=.35, skin=SKIN_D)
    c.upright([(1.04, .148, .116), (1.14, .142, .112), (1.26, .168, .124), (1.37, .176, .118), (1.44, .13, .10)], PLUM, {"spine": .4, "chest": .6}, sides=10)
    skirt(c, [(1.05, .150, .118), (.94, .186, .154), (.84, .196, .170)], PLUM, stiff=.1); belt(c, w=.98)
    c.loft([((x, y, z), (w, 0, 0), (0, .013, 0), g) for z, y, x, w, g in ((1.46, .10, .0, .15, "chest"), (1.30, .16, .05, .17, "cape1"), (1.12, .19, .10, .14, {"cape1": .4, "cape2": .6}), (.92, .21, .16, .03, "cape2"))], TEAL, sides=8)
    c.upright([(1.40, .185, .135, .006), (1.46, .165, .130, .006), (1.52, .11, .105, .004)], TEAL, "chest", sides=10)
    for i in range(4): c.box((.12-.05*i, -.150-.004*i, .985-.012*i), (.045, .012, .075), M("card", (.05, .10, .36), .4, 0, .5), "hips", Ry(-12+8*i))
    for h in ("hand_r", "hand_l"): blade(c, h, .44, .030, .009, guard=.045, grip=.12, curve=-.05, tip=.1)
    return finish(c, scene)

def edmund(scene):
    c = Char("edmund", human(extra=CAPE), 1.06); torso(c, GUARD, 1.03); P = head(c, SKIN_D, brow=M("fair", (.62, .40, .16)), size=.98); FAIR = M("fair", (.62, .40, .16))
    locks(c, P, .98, FAIR, [((-.05, -.10, .33), (.03, -.158, .335), (.125, -.115, .28), .045), ((.03, -.09, .345), (.10, -.12, .32), (.145, -.03, .22), .045)])
    c.path([P(-.05, -.142, .073), P(0, -.158, .083), P(.05, -.142, .073)], [.007, .017, .007], FAIR, "head", sides=5)
    limbs(c, GUARD, PEARL, INKY, PEARL, NAVY2, bulk=1.02)
    c.upright([(1.03, .172, .136), (1.13, .170, .137), (1.25, .192, .147), (1.36, .204, .143), (1.45, .150, .112), (1.53, .098, .094)], GUARD, {"spine": .4, "chest": .6}, sides=10)
    skirt(c, [(1.05, .176, .140), (.90, .212, .180), (.70, .240, .215), (.56, .255, .235)], GUARD, stiff=.05); skirt(c, [(.59, .254, .234), (.545, .260, .240)], BRASS, stiff=.05)
    for s in (1, -1):
        for z in (1.14, 1.22, 1.30, 1.38): c.blob((.062*s, -.146, z), .015, BRASS, "chest", sides=6, rows=4)
        c.box((.205*s, 0, 1.468), (.15, .15, .035), BRASS, {"chest": .5, ("arm_l" if s > 0 else "arm_r"): .5}, Ry(14*s), .85)
    c.path([(.18, -.02, 1.05), (.05, -.155, 1.22), (-.11, -.140, 1.40), (-.15, 0, 1.49)], [.024]*4, PEARL, ["hips", "spine", "chest", "chest"], wide=1.6, sides=4); belt(c, PEARL, 1.1)
    c.loft([((0, y, z), (x, 0, 0), (0, .014, 0), g) for z, y, x, g in ((1.46, .11, .17, "chest"), (1.30, .165, .21, "cape1"), (1.12, .19, .235, {"cape1": .4, "cape2": .6}), (.80, .22, .265, "cape2"))], NAVY2, sides=10)
    # a small lamp worn on the chest strap
    c.blob((-.02, -.175, 1.285), .034, GLINT, "chest", sides=8)
    blade(c, "hand_r", 1.02, .034, .011, M("bright steel", (.80, .88, .92), .18, .6), guard=.13, grip=.22, tip=.1)
    return finish(c, scene)

def oilskin(scene):
    c = Char("oilskin", human(shx=.21, elx=.46, wrx=.70, lx=.11, extra=CAPE), .98)
    torso(c, OLIVE, 1.35, 1.35)
    skirt(c, [(1.10, .235, .19), (.90, .275, .24), (.62, .315, .285), (.42, .335, .305)], OLIVE, stiff=.1)
    c.upright([(1.05, .24, .19), (1.25, .265, .20), (1.40, .26, .185), (1.50, .19, .16), (1.60, .155, .15)], OLIVE, {"spine": .4, "chest": .6}, sides=10)
    o = c.bones["head"][0]
    c.blob(o+V((0, -.03, .10)), .155, CRAB, "head", (1.15, .95, .72), sides=9)
    for s in (1, -1):
        c.path([o+V((.05*s, -.12, .16)), o+V((.085*s, -.19, .23))], [.018, .016], CRAB2, "head", sides=5); c.blob(o+V((.09*s, -.20, .25)), .034, INKY, "head", sides=7); c.blob(o+V((.095*s, -.225, .262)), .011, WHITE, "head", sides=5, rows=4)
        c.path([o+V((.06*s, -.14, .06)), o+V((.05*s, -.20, .02)), o+V((.015*s, -.20, -.02))], [.022, .026, .006], CRAB2, "head", sides=5)
    c.loft([(o+V((0, y, z)), (a, 0, 0), (0, b, 0), "head") for z, y, a, b in ((.185, .05, .26, .30), (.205, .04, .255, .29), (.225, .01, .165, .165), (.33, .01, .145, .145), (.375, .01, .07, .07))], OLIVE, sides=12, square=1)
    for i, s in enumerate((1, -1)):
        t = "l" if s > 0 else "r"
        c.arm(s, [(-.12, .10, .10), (.1, .11, .11), (1, .088, .086), (1.5, .098, .096), (1.75, .11, .108)], OLIVE)
        h = c.bones["hand_"+t][0]
        for k in (1, -1): c.path([h+V((-.03*s, 0, 0)), h+V((.10*s, .075*k, 0)), h+V((.20*s, .07*k, 0)), h+V((.29*s, .012*k, 0))], [.05, .066, .045, .004], CRAB, "hand_"+t, sides=6)
        c.leg(s, [(.7, .05, .05), (1.2, .04, .04), (2.0, .03, .03)], CRAB2)
        for k in (-1, 0, 1):
            f = c.bones["foot_"+t][0]; c.path([(f.x, 0, .30), (f.x+.10*s+.02*k, .16*k, .20), (f.x+.15*s, .24*k-.03, 0)], [.03, .027, .006], CRAB2, "shin_"+t, sides=5)
    c.path([o+V((-.21, .02, .06)), (-.27, -.05, 1.38), (-.24, -.12, 1.22)], [.03, .035, .005], M("weed", (.05, .30, .12)), "chest", sides=5)
    return finish(c, scene)

STAND = dict(at=(0, 0, -.025), legL=(.07, 0, 0, .05), legR=(-.09, 0, 0, .05), hips=(0, 0, -10), chest=(2, 0, 8), head=(-3, 0, 6), armL=(4, 15, 26, 0), armR=(10, 20, 42, 0), handR=(0, 0, -30), cape=(5, 6))
