extends Wild
## The forest edge: from the breach of Longberth to the first line bell. The way leads towards the held sea (-z);
## `s` below is the distance along it (s = -z) and `lx` how far to the right of its middle. docs/systems.md section 9.

const START := Vector3(0, .1, 0)
const HOME_AT := -9.0        # back into the village
const ON_AT := 207.0         # and on to the next place
const DEEP := 4.8            # ditches: more than Kit can climb
const HIGH := 6.0            # what the lift is for
const LEDGE := 9.4
const BELL_S := 194.0
const POSTS := [6, 20, 33, 47, 59, 77, 88, 102, 120, 134, 146, 158, 170, 182, 194]
const MEMORY := 2            # the post with Dorrit's knot
# where along the way, who [kind, right, along, turn in degrees; 180 = looking onward]
const GROUPS := [
	[33.0, [["oilskin", 1.0, 5.0, 120.0]]],
	[135.0, [["oilskin", -5.0, 3.0, 40.0], ["oilskin", 1.0, 6.0, 190.0], ["oilskin", 6.0, 1.0, -60.0]]],
	[156.0, [["oilskin", -4.0, 2.0, 20.0], ["oilskin", 4.0, 1.0, -30.0], ["urchin", 1.0, 8.0, 0.0]]],
	[176.0, [["oilskin", -5.0, 1.0, 70.0], ["oilskin", 3.5, 3.0, 0.0], ["urchin", -2.0, 8.0, 0.0]]],
]
# what the eye goes to, one every 40 to 60 m: [model, along, right, turn, size, how deep in the ground]
const LANDMARKS := [
	["arch0", 10.0, 0.0, 0.0, 1.25, .3], ["ribs0", 30.0, -8.6, 80.0, 1.0, .2], ["stack1", 60.0, 16.0, 0.0, 1.0, 5.0], ["stack0", 52.0, -14.0, 0.0, 1.0, 5.0],
	["arch0", 74.5, 0.0, 0.0, 1.25, .3], ["stack2", 104.0, -20.0, 40.0, .9, 5.0], ["stack0", 98.0, 17.0, 90.0, 1.1, 5.0], ["log0", 129.0, 7.0, 60.0, 1.0, .1],
	["stack1", 140.0, 19.0, 120.0, 1.0, 5.0], ["ribs0", 163.0, 9.2, 100.0, 1.0, .2], ["stack2", 172.0, -19.0, 0.0, .9, 5.0], ["arch0", 202.0, 0.0, 0.0, 1.35, .3],
	["boulder1", 18.5, 8.5, 0.0, 1.0, .2], ["boulder0", 41.0, 9.0, 70.0, 1.0, .1], ["boulder1", 126.0, -7.0, 30.0, .9, .2], ["boulder0", 150.0, -9.0, 0.0, 1.1, .1], ["boulder1", 179.0, 9.5, 200.0, 1.0, .2]]
# [along, room to the left, room to the right]
const ROOM := [[-20, 8, 8], [10, 6, 6], [24, 11, 11], [40, 11, 11], [44, 5, 9], [70, 5, 9], [74, 7, 7], [82, 6, 6], [93, 6, 6], [96, 10, 7], [106, 10, 9], [125, 7, 10], [131, 12, 12], [144, 11, 11], [150, 11, 11], [164, 11, 11], [170, 11, 11], [184, 11, 11], [190, 8, 8], [215, 7, 7]]

const KNOT := [
	["Dorrit", "What's that?"], ["Kit, aged eight", "A bowline."],
	["Dorrit", "It's a cry for help. Again. Now, if you get lost out here, what do you do?"],
	["Kit", "Find my own way back."], ["Dorrit", "No. You stop where you are and I come to you. That's the arrangement."],
	["Kit", "What if you don't?"], ["Dorrit", "Then I'm dead, and you may have my hammock."]]
const DRAY := [
	["Not Kit", "The hatch of Ferry Twelve weighs as much as you do, and it wants to shut. Your shoulder says no."],
	["Not Kit", "Forty-one people have gone under your arm. The mate shouts that you're full. You shift your boot and find another inch."],
	["Anselm Dray", "One more. There's room for one more."]]
const COAT := [
	["Mister Lowe's coat", "His name is sewn into the collar. The sailor had buttoned it up properly."],
	["Mister Lowe's coat", "There is a letter in the pocket, eleven years old and never sent: 'To Miss Constance Abery.'"]]
const LETTER := [
	["Caught Letter, in a boot", "'Dear Mam, I have been made sergeant, or at any rate I have his chestplate. It is only until they find somebody.'"],
	["Caught Letter, in a boot", "'My job is to keep people in a line and they are being very good about it. One man gave me tea. I do not think it was tea.'"],
	["Caught Letter, in a boot", "'I will be on the last boat as we go after everybody else. Keep my supper. Wil.'"]]
const TEA := [["A tidy camp", "One folding stool, one cup, a label on the kettle: 'Property of the Harbour Office.' It is still warm."]]

var lift: KelpLift
var bridge: Bridge
var _coat: Node3D
var _kettle := Vector3.ZERO
var _boot := Vector3.ZERO
var _had_card := false

func _ready() -> void:
	id = "forest"
	rope = Game.story.get("hook", false)
	_sleepers()
	materials()
	mats.hull = mats.wood.duplicate()
	mats.hull.set_shader_parameter("dark", Color("#33443f"))
	mats.hull.set_shader_parameter("light", Color("#75877c"))
	_ground(Vector2(0, -98), 84, 236)
	for w: Array in [[Vector3(41, 0, -98), Vector3(1, 120, 240)], [Vector3(-41, 0, -98), Vector3(1, 120, 240)], [Vector3(0, 0, 17), Vector3(84, 120, 1)], [Vector3(0, 0, -213), Vector3(84, 120, 1)]]:
		_solid(w[0], w[1], null, 9)
	_kettle = on(186, -4.5)
	_boot = on(111, 7.6)
	_obstacles()
	for l: Array in LANDMARKS:
		landmark(l[0], on(l[1], l[2]) - Vector3.UP * l[5], l[3], l[4])
	var s := Shape.new()
	_furnish(s)
	_grow()
	if quiet:
		s.done(null).free()
	else:
		add_child(s.done(_still()))
		_sky()
		_env.fog_density = .0085
		_held_sea(PI + .30, TAU - .30, 120.0, Vector2(0, -112))
		_motes()
		dress(Rect2(-34, -212, 68, 226))
		backdrop(Rect2(-42, -216, 84, 236), 4.0)
	navigate(self)
	var bell := on(BELL_S - 1.2, 0.0) + Vector3.UP * .1
	var far := on(ON_AT - 5.0, 0.0) + Vector3.UP * .1
	populate({"bell": bell, "far": far, "home": START}.get(Game.arrive, bell if id in Game.bells else START), 0.0 if Game.arrive == "far" else PI)
	_check = hero.position
	bridge.hero = hero
	hero.acted.connect(_on_acted)
	Game.changed.connect(_on_changed)
	_had_card = Game.n("hold_door") > 0

# ---------- the lie of the land ----------

static func way(s: float) -> float:
	return 9.0 * smoothstep(12.0, 28.0, s) * smoothstep(45.0, 32.0, s) - 10.0 * smoothstep(125.0, 138.0, s) * smoothstep(154.0, 140.0, s) + 8.0 * smoothstep(148.0, 160.0, s) * smoothstep(188.0, 172.0, s)

## Height of the way itself, without its holes.
static func level(s: float) -> float:
	if s < 84.5:
		return 0.0
	if s < 91.5:
		return HIGH
	return LEDGE - 4.4 * smoothstep(126.0, 172.0, s)

static func room(s: float, right: bool) -> float:
	var i := 1
	while i < ROOM.size() - 1 and s > ROOM[i][0]:
		i += 1
	var a: Array = ROOM[i - 1]
	var b: Array = ROOM[i]
	return lerpf(a[2 if right else 1], b[2 if right else 1], clampf((s - a[0]) / float(b[0] - a[0]), 0, 1))

func height(x: float, z: float) -> float:
	var s := -z
	var lx := x - way(s)
	var base := level(s)
	var out := maxf(-lx - room(s, false), lx - room(s, true))
	var flat := smoothstep(41.0, 45.0, s) * smoothstep(129.0, 125.0, s)
	var y := base + noise.get_noise_2d(x, z) * .9 * (1.0 - flat) * smoothstep(3.0, 8.0, absf(s))
	if s > 51.5 and s < 55.5 or s > 62.5 and s < 69.5 or s > 105.5 and s < 116.5:
		y = base - DEEP
	# slopes out of the holes, each back to where Kit came from; only the last hole has one on the far side too
	elif lx > 4.8 and s > 43.5 and s <= 51.5:
		y = -DEEP * (s - 43.5) / 8.0
	elif lx > 4.8 and s >= 55.5 and s <= 62.5:
		y = -DEEP * maxf(0.0, s - 57.0) / 6.0
	elif lx < -5.6 and s > 96.5 and s <= 105.5:
		y = LEDGE - DEEP * (s - 96.5) / 9.0
	elif lx > 5.6 and s >= 116.5 and s < 125.5:
		y = LEDGE - DEEP * (125.5 - s) / 9.0
	if out > 0.0:    # coral cliffs on both sides
		y = lerpf(y, base + 11.0 + noise.get_noise_2d(x * 2.0, z * 2.0) * 3.0, smoothstep(-.4, 4.0, out))
	return y

## A place on the ground, given by the distance along the way and to the right of it.
func on(s: float, lx: float) -> Vector3:
	var x := way(s) + lx
	return Vector3(x, height(x, -s), -s)

func _obstacles() -> void:
	# exact edges, so that the gaps are 3.0, 5.5 and 10.0 wide
	for e: Array in [[50.8, 52.0, -5.6, 4.8, 0.0], [55.0, 56.2, -5.6, 4.8, 0.0], [61.8, 63.0, -5.6, 4.8, 0.0], [68.5, 70.2, -5.6, 9.6, 0.0], [104.8, 106.0, -5.6, 9.6, LEDGE], [116.0, 117.2, -10.6, 5.6, LEDGE]]:
		_solid(Vector3((e[2] + e[3]) / 2, e[4] - 2.7, -(e[0] + e[1]) / 2), Vector3(e[3] - e[2], 5.4, e[1] - e[0]), mats.hull)
	_solid(Vector3(0, HIGH / 2 - .4, -84.7), Vector3(14.5, HIGH + .8, 1.4), mats.hull)
	_solid(Vector3(0, (HIGH + LEDGE) / 2 - .3, -91.7), Vector3(14.5, LEDGE - HIGH + .6, 1.4), mats.hull)
	lift = KelpLift.new()
	lift.position = Vector3(0, .28, -82.2)
	var c := CylinderShape3D.new()
	c.radius = 1.55
	c.height = .3
	var cs := CollisionShape3D.new()
	cs.shape = c
	cs.position.y = -.15
	lift.add_child(cs)
	bridge = Bridge.new()
	bridge.position = Vector3(0, LEDGE, -111)
	_box(bridge, Vector3(2.4, .16, 10.1), null)
	bridge.get_child(0).position.y = -.08
	if not quiet:
		_raft()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.4, .10, .52)
		for i in 17:
			var m := MeshInstance3D.new()
			m.mesh = bm
			m.material_override = mats.wood
			m.position = Vector3(sin(i * 4.1) * .07, -.06, 4.75 - i * .594)
			bridge.add_plank(m)
	add_child(lift)
	add_child(bridge)

## Bladders under a mat of leaves, with the stalk beside Kit and the tether below.
func _raft() -> void:
	var s := Shape.new()
	var skin := Color("#8a7a2c")
	for i in 7:
		var a := TAU * i / 6.0
		var r := 1.02 if i < 6 else 0.0
		s.lathe(Vector3(cos(a) * r, -.42, sin(a) * r), [.0, 0, .30, .06, .48, .20, .50, .28, .34, .38, 0, .40], skin.lerp(Color("#4f7a3a"), (i % 3) * .3), 9)
	for i in 9:
		var a := TAU * i / 9.0
		s.box(Vector3(cos(a) * .75, -.02 + (i % 2) * .012, sin(a) * .75), Vector3(1.75, .035, .52), Color("#3f6b34") if i % 2 else Color("#587f3b"), Vector3(0, -rad_to_deg(a), 0))
	lift.add_child(s.done(_still()))
	for n: String in ["stalk0", "blades0"]:
		var m := _prop(n)
		m.position = Vector3(1.25, -.3, .35)
		m.scale = Vector3(.8, .75, .8)
		lift.add_child(m)
	var t := Shape.new()
	t.tube([Vector3(1.25, -.35, .35), Vector3(1.45, -.6, .5)], .15, Color("#c9b04a"), 8)
	t.box(Vector3(1.32, -.02, .55), Vector3(.5, .16, .16), Color("#e2b52c"), Vector3(0, 30, 12))
	lift._tether = t.done(_still())
	lift.add_child(lift._tether)

const TIMBER := Color("#6d6250")
const YELLOW := Color("#e2b52c")

func _furnish(s: Shape) -> void:
	for i in POSTS.size():
		var p := on(POSTS[i], -3.4)
		s.at.origin = p
		s.tube([Vector3(0, -.3, 0), Vector3(.05, 2.0, 0)], .07, TIMBER, 6)
		s.lathe(Vector3(.04, 1.35, 0), [.10, 0, .13, .05, .13, .22, .10, .27], YELLOW, 8)
		s.cloth(Vector3(.05, 1.85, 0), Vector3(.7, 1.8, .1), Vector3(.7, 1.5, .1), Vector3(.05, 1.52, 0), .03, YELLOW, YELLOW * .94, 4)
		if i == MEMORY:   # a knot that is trying its best
			for k in 5:
				s.lathe(Vector3(.12 + .05 * sin(k * 2.6), .82 + k * .07, .06 * cos(k * 2.6)), [.0, 0, .07, .03, .07, .07, 0, .10], YELLOW, 7)
	s.at = Transform3D.IDENTITY
	for i in POSTS.size() - 1:     # the rope sags from post to post near the village, and is gone farther out
		if i < 4:
			s.rope(on(POSTS[i], -3.4) + Vector3.UP * 1.45, on(POSTS[i + 1], -3.4) + Vector3.UP * 1.45, .8, .025, YELLOW)
	for k: float in [-1.0, 1.0]:   # ropes of the bridge
		for z: float in [106.1, 115.9]:
			s.box(Vector3(k * 1.3, LEDGE + .5, -z), Vector3(.16, 1.3, .16), TIMBER)
		s.rope(Vector3(k * 1.3, LEDGE + 1.0, -106.1), Vector3(k * 1.3, LEDGE + 1.0, -115.9), .35, .035, Color("#a58a55"))
	# the first steps are looked after: planks, and shells along the edge
	for i in 14:
		var p := on(-6 + i * 1.7, 0.0)
		s.box(p + Vector3.UP * .03, Vector3(2.3 - (i % 3) * .2, .06, .5), TIMBER, Vector3(0, sin(i * 3.0) * 9.0, 0))
	# the boot on its stalk
	s.tube([_boot + Vector3(0, -.2, 0), _boot + Vector3(.08, 1.1, 0)], .09, Color("#8a7a2c"), 7)
	s.box(_boot + Vector3(.1, 1.12, .10), Vector3(.14, .12, .34), Color("#4a3427"))
	s.box(_boot + Vector3(.1, 1.32, 0), Vector3(.15, .36, .16), Color("#4a3427"))
	s.box(_boot + Vector3(.1, 1.55, 0), Vector3(.10, .16, .03), Color("#efe6cc"), Vector3(0, 0, 14))
	# the camp of the Office: everything at right angles
	var c := _kettle
	s.box(c + Vector3(0, .02, 0), Vector3(2.8, .04, 2.0), Color("#8d938f"))
	s.lathe(c + Vector3(.5, .04, 0), [.26, 0, .26, .10, .2, .10, 0, .10], Color("#3a3d3f"), 8)
	s.lathe(c + Vector3(.5, .16, 0), [.10, 0, .17, .05, .17, .16, .09, .24, .04, .27, 0, .29], Color("#a9b3b0"), 12)
	s.tube([c + Vector3(.64, .28, 0), c + Vector3(.78, .38, 0)], .022, Color("#a9b3b0"), 6)
	s.box(c + Vector3(.5, .30, .17), Vector3(.12, .08, .01), Color("#efe6cc"))
	s.box(c + Vector3(-.6, .42, 0), Vector3(.42, .05, .42), Color("#6f7a76"))
	for x: float in [-.17, .17]:
		s.box(c + Vector3(-.6 + x, .21, 0), Vector3(.04, .42, .36), TIMBER)
	s.lathe(c + Vector3(-.6, .445, 0), [.03, 0, .045, .07, .038, .07, 0, .02], Color("#efe6cc"), 9)
	_solid(c + Vector3(.5, .2, 0), Vector3(.5, .4, .5), null)
	_solid(c + Vector3(-.6, .22, 0), Vector3(.42, .44, .42), null)
	# signpost onward
	s.at.origin = on(ON_AT - 3.0, 2.6)
	s.tube([Vector3(0, -.3, 0), Vector3(.05, 2.1, 0)], .07, TIMBER, 6)
	s.box(Vector3(-.2, 1.75, .08), Vector3(1.2, .3, .06), Color("#a8997c"), Vector3(0, 0, 4))
	s.at = Transform3D.IDENTITY
	_bell_mesh = _bell_post(on(BELL_S, 2.0))
	if quiet:
		return
	_wreck(Vector3(0, -3, 40), Vector3(0, 90, 0), 3.4)            # the Patient Margaret, behind Kit: home
	_wreck(Vector3(20, 25, -206), Vector3(14, 35, -12), 1.7)     # the first of the hanging wrecks: where the way leads

func bare(x: float, z: float) -> float:
	return smoothstep(4.2, 1.4, absf(x - way(-z)))

func _free_spot(x: float, z: float, gap: float) -> bool:
	var s := -z
	var lx := x - way(s)
	if s < -12.0 or s > 212.0:
		return false
	if s > 42.0 and s < 126.0:      # jumps, lift and bridge stay clear, but for grass and such beside the way
		if gap < 0.0 and absf(lx) > 3.4 and absf(height(x, z) - level(s)) < .3:
			return true
		return lx < -room(s, false) - 1.0 - gap or lx > room(s, true) + 1.0 + gap
	if s > 182.0 and s < 198.0:
		return absf(lx) > 6.5 + gap
	return absf(lx) > 3.6 + gap * 1.4 and GROUPS.all(func(g): return g[1].all(func(e): return Vector2(lx - e[1], s - g[0] - e[2]).length() > 1.6 + gap))

## Thin near the village, thick farther out.
func _grow() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 23
	for i in 6:
		var area := Rect2(-30, 12 - (i + 1) * 37.5, 60, 37.5)
		_scatter([["stalk0", "blades0"], ["stalk0", "blades0"], ["stalk1", "blades1"], ["stalk1", "blades1"], ["stalk2", "blades2"]], 22 + i * 5, .45, .8, 1.25, 1.0, "stalk", r, area)
		_scatter([["stalk0", "blades0"]], 12, .3, .18, .5, 1.0, "", r, area, 60.0)     # young kelp, knee to head high
		_scatter([["brain0"], ["brain1"], ["stone0"], ["stone1"], ["stone2"]], 14, 1.0, .5, 1.7, .72, "rock", r, area)
		if not quiet:
			_scatter([["coral0"], ["coral1"], ["coral2"]], 9 + i, .1, .5, 1.3, 1.0, "", r, area, 60.0)

# ---------- the sailor in the coat ----------

## Mister Lowe's coat: good blue wool with brass buttons, over bones it was not made for.
func _dress(e: Enemy) -> void:
	e.add_to_group("coat")
	if quiet:
		return
	var blue := Color("#2c5f8f")
	var dark := Color("#1f4468")
	var parts := {"Torso": Shape.new(), "Body": Shape.new(), "UpperArm.L": Shape.new(), "UpperArm.R": Shape.new(), "LowerArm.L": Shape.new(), "LowerArm.R": Shape.new()}
	var t: Shape = parts.Torso
	t.at = Transform3D(Basis.from_scale(Vector3(1.06, 1, 1.12)), Vector3(0, .62, -.15))
	t.lathe(Vector3.ZERO, [.30, -.06, .31, .10, .335, .26, .31, .40, .20, .50, .15, .53], blue, 14)
	t.lathe(Vector3(0, .47, 0), [.20, 0, .24, .09, .20, .12, .16, .04], dark, 12)
	for y: float in [-.02, .10, .22]:
		for x: float in [-.07, .07]:
			t.box(Vector3(x, y, .33), Vector3(.035, .035, .03), Color("#e0b040"))
	t.box(Vector3(.16, .30, .285), Vector3(.10, .07, .03), Color("#efe6cc"), Vector3(0, 20, 8))    # the letter shows
	var b: Shape = parts.Body
	b.at = Transform3D(Basis.from_scale(Vector3(1, 1, .82)), Vector3(0, .36, -.12))
	b.lathe(Vector3.ZERO, [.40, -.08, .37, .06, .325, .24, .30, .30], blue, 14, dark)
	for side: String in ["L", "R"]:
		var m := 1.0 if side == "L" else -1.0
		(parts["UpperArm." + side] as Shape).tube([Vector3(.24 * m, .92, -.16), Vector3(.37 * m, .80, -.185), Vector3(.47 * m, .70, -.205)], .095, blue, 9)
		(parts["LowerArm." + side] as Shape).tube([Vector3(.44 * m, .73, -.20), Vector3(.545 * m, .575, -.145)], .088, blue, 9)
		(parts["LowerArm." + side] as Shape).tube([Vector3(.535 * m, .59, -.15), Vector3(.57 * m, .54, -.13)], .105, dark, 9)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sk := e._sk
	var place_ := sk.transform
	var up := sk.get_parent()
	while up != e:
		place_ = (up as Node3D).transform * place_
		up = up.get_parent()
	for n: String in parts:
		var hold := BoneAttachment3D.new()
		hold.bone_name = n
		sk.add_child(hold)
		var mesh: MeshInstance3D = parts[n].done(mat)
		mesh.transform = (place_ * sk.get_bone_global_rest(sk.find_bone(n))).affine_inverse()
		hold.add_child(mesh)

func _drop_coat(at: Vector3) -> void:
	_coat = Node3D.new()
	_coat.position = Vector3(at.x, height(at.x, at.z) + .05, at.z)
	add_child(_coat)
	if quiet:
		return
	var s := Shape.new()
	s.box(Vector3(0, .05, 0), Vector3(.62, .12, .46), Color("#2c5f8f"), Vector3(0, 12, 0))
	s.box(Vector3(.05, .14, .03), Vector3(.50, .08, .38), Color("#1f4468"), Vector3(0, -8, 3))
	s.box(Vector3(.12, .19, .02), Vector3(.20, .02, .13), Color("#efe6cc"), Vector3(0, 25, 0))
	for i in 3:
		s.box(Vector3(-.16, .19, -.10 + i * .1), Vector3(.035, .02, .035), Color("#e0b040"))
	_coat.add_child(s.done(_still()))

# ---------- what happens ----------

func groups() -> int:
	return GROUPS.size()

func far(i: int) -> float:
	return absf(_along() - GROUPS[i][0])

func wake(i: int) -> Array:
	return GROUPS[i][1].map(func(q): return [q[0], on(GROUPS[i][0] + q[2], q[1]), q[3]])

func behind(i: int) -> Vector3:
	return on(GROUPS[i][0], 0.0) + Vector3.UP * .1

func _woke(e: Enemy, i: int) -> void:
	if i == 0 and not Game.story.get("coat", false):
		_dress(e)

func _on_died(e: Enemy) -> void:
	super(e)
	if e.is_in_group("coat"):
		_drop_coat(e.global_position)

func _on_acted(what: String, _d: Vector3) -> void:
	if (what.begins_with("light") or what in ["draw", "heavy"]) and by_lift():
		await get_tree().create_timer(.2, false).timeout
		if lift.cut():
			sound("break", lift.global_position, 1.3)
			sound("splash", lift.global_position, .7, -4.0)
			sparks(lift.global_position + Vector3(1.3, .2, .5), 12, Color("#c9d36a"))

## The first card: for one second Kit is somebody else.
func _on_changed() -> void:
	if not _had_card and Game.n("hold_door") > 0:
		_had_card = true
		_tell(DRAY, true)

func by_lift() -> bool:
	var d := hero.global_position - lift.global_position
	return lift.tied() and Vector2(d.x, d.z).length() < 2.6 and absf(d.y) < 1.0

func _along() -> float:
	return -hero.global_position.z

func near_bell() -> bool:
	return _by(on(BELL_S, 2.0), 2.3)

func use(_who: Kit) -> bool:
	if speech:
		_go_on()
		return false
	if _coat and _by(_coat.global_position):
		_coat.queue_free()
		_coat = null
		Game.story.coat = true
		Game.store()
		_tell(COAT)
		return true
	if _by(on(POSTS[MEMORY], -3.4)):
		_tell(KNOT, true)
		return true
	if _by(_boot):
		Game.story.letter1 = true
		Game.store()
		_tell(LETTER)
		return true
	if _by(_kettle) and foes.is_empty():      # the rest: tea, and those who were beaten get up again
		_rest()
		if not Game.story.get("tea", false):
			Game.story.tea = true
			_tell(TEA)
		Game.store()
		return true
	if near_bell() and _bell_t > 1.5:
		_bell_t = 0.0
		ring_bell(on(BELL_S, 2.0) + Vector3.UP * 2.0)
		_check = on(BELL_S - 1.2, 0.0) + Vector3.UP * .1
		get_tree().create_timer(1.6, false).timeout.connect(func(): sound("bell", hero.global_position + Vector3(0, 3, 14), .55, -3.0))   # Constance, far off
		return true
	return false

func place() -> String:
	return "The Forest Edge"

func goal() -> String:
	if _along() < 180.0:
		return "Follow Dorrit's yellow rope" if id not in Game.bells else "On to the hanging wreck"
	return "Ring the line bell" if id not in Game.bells else "On towards the hanging wreck"

func prompt() -> String:
	var s := _along()
	if speech:
		return "E   Go on"
	if bridge.broken() and s > 104.0 and s < 118.0 and hero.global_position.y < LEDGE - 1.0 and bridge.u < 6.0 and hero.charges >= 1.0 and Game.owns("rewind"):
		return "R   Hold: take it back, then sprint"
	if by_lift():
		return "Left mouse   Cut the stalk" + ("" if _by(lift.global_position, 1.5) else ", standing on the raft")
	if _coat and _by(_coat.global_position):
		return "E   Pick up the coat"
	if _by(on(POSTS[MEMORY], -3.4)):
		return "E   Dorrit's knot"
	if _by(_boot):
		return "E   Read the letter in the boot"
	if _by(_kettle) and foes.is_empty():
		return "E   Drink the tea"
	if s > 56.0 and s < 63.0 and absf(hero.global_position.y) < .6:
		return "Space, then Shift in the air"
	return bell_prompt()

func route() -> Array:
	return POSTS.map(func(s): return on(s, -3.4))

## Down the middle of the way, over the bridge, to the bell; and on from there once it has been rung.
func stream() -> Array:
	return range(-8, 209 if id in Game.bells else 195, 2).map(func(s): return Vector3(way(s), level(s) + .3, -s))

## The first time nobody gets over: the bridge gives way at once, and the fall shows Kit what they can do.
func _first_fall(s: float, y: float) -> void:
	if s > 106.6 and s < 116.0 and y > -1.0 and not bridge.broken():
		bridge.u = Bridge.GIVE - .001
	if y < -1.2 or s > 117.2:
		add_child(Gifts.Rewind.new())

func _physics_process(_dt: float) -> void:
	var s := _along()
	_watch()
	if _gone:
		return
	if not Game.owns("rewind") and hud.film == null and s > 105.6:
		_first_fall(s, hero.global_position.y - LEDGE)
	if s < HOME_AT:
		_gone = true
		Game.go("longberth", "breach")
	elif s > ON_AT:
		_gone = true
		Game.go("wrecks", "home")
