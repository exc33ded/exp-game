extends World
## Longberth: a village inside the beached ship Patient Margaret. The bow points to +x, the held sea stands at -z.
## Decks: sand (0), market (MID), top deck (TOP). Kit wakes at the bow, comes down past the market and leaves through the breach.

const LONG := 24.0          # half the length of the ship
const MID := 4.0
const TOP := 8.0
const LOFT := 11.6
const START := Vector3(13.5, TOP + .1, 0)
const BELL := Vector3(-19.4, TOP, -1.5)
const DOOR := Vector3(6.5, 0, -15)      # just outside the breach
const EXIT := -53.0
const FLOAT := Vector3(-11.4, MID + 1.32, 1.9)     # low enough to meet Kit, high enough to roll under. Marrin's net float hangs here
const HOUSES := [[Vector3(-13, 0, -25), 30.0], [Vector3(24, 0, -29), -48.0]]
const RAILS := [[8, -9.6, 8, .9, TOP], [8, 3.5, 8, 6.6, TOP], [-10, 6.6, 8, 6.6, TOP], [-10, -9.6, -10, 4.2, TOP], [-4, -9.6, -4, -6.3, MID], [-4, -3.7, -4, 0, MID], [-4, 0, 8, 0, MID]]

const PEOPLE := {
	"osk": ["Osk Tarrant", Vector3(-1.6, MID, 4.6), 120.0, "Idle_Loop", [
		"Nobody panic. It is a drip. I have written it down as a drip.",
		"The light at Dunmarrow is not dark, Kit. It is gone. The whole building.",
		"Dorrit went out there three days ago. You will need to sign out, if you are going.",
		"If you die, sign back in first, or the count is off.",
		"I have measured that wave every morning for thirty years. I would like it to be boring again."]],
	"marrin": ["Marrin Oake", Vector3(-17.2, MID, -1.2), 60.0, "Idle_Loop", [
		"Sword's done. So's the soup. Don't mix up the buckets.",
		"Eat. There. That's you full.",
		"Dorrit owes me for a hook. Tell her that. Tell her I'm furious.",
		"You're holding it wrong. You've always held it wrong. It's working, so carry on."]],
	"constance": ["Constance Abery", Vector3(-20.6, TOP, 1.3), 65.0, "Sitting_Idle_Loop", [
		"Sit. The end of the world has waited three hundred years. It can wait for tea.",
		"Nine thousand one hundred and fourteen. I ring for all of them. It takes a while, so bring a chair.",
		"Ring her yourself, if you like. She remembers who has been here."]],
	"hesper": ["Hesper Quill", Vector3(-14.2, TOP, 6.2), 180.0, "Idle_Loop", [
		"The lighthouse has legs. I want to be clear that this is the good part of my morning.",
		"Look over the wall, there. The kelp, the horizon, and then a gap. That gap is new.",
		"Bring me anything with writing on it. Or teeth marks. Ideally both."]],
	"pim": ["Pim Ferrow", Vector3(-12.0, LOFT, -7.0), 150.0, "Idle_Loop", [
		"You climbed it! Mister Tarrant says nobody can climb it.",
		"I saw a crab wearing Mister Lowe's coat. Mister Lowe said he didn't want it back.",
		"I've got eleven buttons and a tooth. I'll trade you the tooth."]],
	"man": ["Mister Lowe", Vector3(9.4, 0, -4.6), 200.0, "Fixing_Kneeling", [
		"Mind the bucket. It was dry down here yesterday.",
		"That was a good coat. The crab can keep it."]],
	"woman": ["Net-mender", Vector3(-9.2, MID, 6.0), 190.0, "Sitting_Idle_Loop", [
		"Follow the yellow rope. That's Dorrit's. She ties one wherever the ground is honest.",
		"Out through the hole in the hull, and the wave is right in front of you. You can't miss it. I have tried."]],
}

# once Kit has Mister Lowe's coat, with the letter in its pocket: whoever hears of it first gets the letter
const COAT := {
	"man": ["That's my coat. Off a sailor, you say. And buttoned.",
		"What was in the pocket, then? No. Give it here. I was going to wait for a dry day.",
		"Eleven years. Into the fire with it. Thank you, Kit. Give Pim the coat."],
	"constance": ["For me? Nobody writes to me. I am four minutes from everybody.",
		"'I am a plain man with a good coat.' Oh, the old fool. Eleven years, and he sees me every morning.",
		"I shall have to sit down. I am sitting down. Put out the second chair, would you? For the evenings."],
}
const AFTER := {
	"man": {"constance": ["There's a second chair up by the bell. I've been asked to tea.", "Whatever you did, don't do it again. Thank you."]},
	"pim": {"": ["Is that Mister Lowe's coat? Was there a crab in it?", "A sailor? That's better than a crab.", "It's got five buttons. That makes sixteen."]},
}

var people: Array[Villager] = []
var _bar: StaticBody3D       # across the breach, until Kit has the sword
var _called := false          # Marrin has called Kit back
var _float: NetFloat
var _chair: Node3D
var _with: Villager
var _bell_mesh: Node3D
var _bell_t := 9.0
var _gone := false

func _ready() -> void:
	id = "longberth"
	rope = Game.story.get("hook", false)
	materials()
	for m: Array in [["hull", "#33443f", "#75877c"], ["deck", "#4b4237", "#9a8b70"]]:
		mats[m[0]] = mats.wood.duplicate()
		mats[m[0]].set_shader_parameter("dark", Color(m[1]))
		mats[m[0]].set_shader_parameter("light", Color(m[2]))
	_ground(Vector2(0, -14), 130)
	for w: Array in [[Vector3(52, 0, -14), Vector3(1, 80, 110)], [Vector3(-52, 0, -14), Vector3(1, 80, 110)], [Vector3(0, 0, 32), Vector3(110, 80, 1)], [Vector3(0, 0, -62), Vector3(110, 80, 1)]]:
		_solid(w[0], w[1], null, 9)
	_hull()
	_decks()
	var s := Shape.new()
	_furnish(s)
	if not quiet:
		add_child(s.done(_still()))
		_look()
	populate({"bell": BELL + Vector3(1.6, .1, 0), "breach": DOOR}.get(Game.arrive, START), 0.0 if Game.arrive == "breach" else PI / 2 if Game.arrive == "bell" else -PI / 2)
	for n: String in PEOPLE:
		var v := Villager.new()
		var p: Array = PEOPLE[n]
		v.id = n
		v.called = p[0]
		v.position = p[1]
		v.rotation.y = deg_to_rad(p[2])
		v.clip = p[3]
		v.lines = p[4]
		v.hero = hero
		if n == "pim":
			v.scale = Vector3.ONE * .72
		add_child(v)
		people.append(v)
	_coat_news()
	if not Game.owns("sword"):
		_shut_breach()
	_float = NetFloat.new()
	_float.world = self
	_float.hero = hero
	_float.position = FLOAT
	add_child(_float)
	if lesson.on and not Game.story.get("opening", false) and hero.position.distance_to(START) < 1.0:
		film()

## The film before the game; also from the pause menu.
func film() -> Opening:
	var f := Opening.new()
	add_child(f)
	return f

## Until Kit has the sword two of Dorrit's ropes hang across the breach, and Marrin says why.
func _shut_breach() -> void:
	_bar = _solid(Vector3(6.5, 3, -9.2), Vector3(11, 6, .3), null)
	if quiet:
		return
	var s := Shape.new()
	for y: float in [.55, 1.15]:
		s.rope(Vector3(-5.5, y, 0) + Vector3.DOWN * 3, Vector3(5.5, y, 0) + Vector3.DOWN * 3, .16, .035, YELLOW)
	_bar.add_child(s.done(_still()))

func open_breach() -> void:
	if _bar:
		_bar.queue_free()
		_bar = null

# ---------- the ship ----------

## Half the width of the hull at this place along the ship and this height.
static func half(x: float, y: float) -> float:
	var u := x / LONG
	var plan := 1.0 - .38 * absf(u) ** 3
	if x > 0.0:
		plan = maxf(0.0, 1.0 - (x / (LONG - 4.0 * (1.0 - clampf(y / 12.0, 0, 1)))) ** 2.3) ** .95
	return 10.5 * plan * (.62 + .38 * sin(clampf((y + 2.0) / 8.0, 0, 1) * PI / 2)) - maxf(0.0, y - 8.0) * .06

func _hole(x: float, y: float, side: float) -> bool:
	var rag := sin(x * 5.1 + y * 3.7) * .5 + sin(x * 11.3 - y * 7.9) * .3
	if side < 0.0 and absf(x - 6.5) < 4.0 - .06 * y * y + rag * .5 and y < 5.5 + rag:
		return true
	return false

## The broken upper edge; it rises towards both ends.
static func rim(x: float) -> float:
	return 9.5 + (3.6 if x > 0.0 else 2.6) * absf(x / LONG) ** 2.5 + sin(x * 5.3) * .28 + sin(x * 2.1) * .22

func _hull() -> void:
	var s := Shape.new()
	var ys := []
	for j in 21:
		ys.append(-1.2 + j * .66)
	var on := func(i: int, j: int, side: float) -> bool: return i >= 0 and i < 48 and j >= 0 and j < 20 and ys[j] < rim(i - 23.5) - .1 and not _hole(i - 23.5, ys[j] + .33, side)
	for side: float in [-1.0, 1.0]:
		for i in 48:
			for j in 20:
				if not on.call(i, j, side):
					continue
				var c := []         # outer corners, then the inner ones
				for t: float in [0.0, .28]:
					for q: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var y := minf(ys[q[1]], rim(q[0] - 24.0))
						c.append(Vector3(q[0] - 24.0, y, side * maxf(0.0, half(q[0] - 24.0, y) - t)))
				var n: Vector3 = (c[1] - c[0]).cross(c[3] - c[0]).normalized() * side
				n = n if n.z * side > 0.0 or i > 44 else -n
				s.quad(c[0], c[1], c[2], c[3], [n], Color.WHITE)
				s.quad(c[4], c[5], c[6], c[7], [-n], Color.WHITE)
				for e: Array in [[i, j - 1, 0, 1, Vector3.DOWN], [i + 1, j, 1, 2, Vector3.RIGHT], [i, j + 1, 2, 3, Vector3.UP], [i - 1, j, 3, 0, Vector3.LEFT]]:
					if not on.call(e[0], e[1], side):
						s.quad(c[e[2]], c[e[3]], c[e[3] + 4], c[e[2] + 4], [e[4]], Color.WHITE)
	for j in 19:        # the flat stern
		var a := half(-24, ys[j])
		var b := half(-24, ys[j + 1])
		for t: Array in [[-24.0, Vector3.LEFT], [-23.75, Vector3.RIGHT]]:
			s.quad(Vector3(t[0], ys[j], -a), Vector3(t[0], ys[j], a), Vector3(t[0], ys[j + 1], b), Vector3(t[0], ys[j + 1], -b), [t[1]], Color.WHITE)
	_wall(s, mats.hull)

func _decks() -> void:
	var s := Shape.new()
	# from x, to x, from z, to z, height: cut to the shape of the hull
	for r: Array in [[-24, -4, -12, 12, MID], [-4, 8, 0, 12, MID], [-24, -10, -12, 12, TOP], [-10, 8, 6.6, 12, TOP], [8, 23, -12, 12, TOP]]:
		for x in range(r[0], r[1]):
			var z := []
			for q: int in [x, x + 1]:
				var w := half(q, r[4]) - .12
				z.append([maxf(r[2], -w), minf(r[3], w)])
			for h: Array in [[r[4], Vector3.UP], [r[4] - .3, Vector3.DOWN]]:
				s.quad(Vector3(x, h[0], z[0][0]), Vector3(x + 1, h[0], z[1][0]), Vector3(x + 1, h[0], z[1][1]), Vector3(x, h[0], z[0][1]), [h[1]], Color.WHITE)
			for k in 2:
				s.quad(Vector3(x, r[4], z[0][k]), Vector3(x + 1, r[4], z[1][k]), Vector3(x + 1, r[4] - .3, z[1][k]), Vector3(x, r[4] - .3, z[0][k]), [Vector3(0, 0, k * 2 - 1)], Color.WHITE)
			for k: int in ([0] if x == r[0] else []) + ([1] if x == r[1] - 1 else []):
				s.quad(Vector3(x + k, r[4], z[k][0]), Vector3(x + k, r[4], z[k][1]), Vector3(x + k, r[4] - .3, z[k][1]), Vector3(x + k, r[4] - .3, z[k][0]), [Vector3(k * 2 - 1, 0, 0)], Color.WHITE)
	_wall(s, mats.deck)

const TIMBER := Color("#6d6250")
const DARK := Color("#4a4338")
const PALE := Color("#a8997c")
const ROPE := Color("#a58a55")
const YELLOW := Color("#e2b52c")

## Steps to look at, a slope to walk on.
func _stairs(s: Shape, top: Vector3, foot: Vector3, wide: float) -> void:
	var c := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for z: float in [-wide / 2, wide / 2]:
		for p: Vector3 in [top, foot, foot + Vector3.DOWN * .1, top + Vector3.DOWN * .4]:
			pts.append(p + Vector3(0, 0, z))
	c.points = pts
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = c
	b.add_child(cs)
	add_child(b)
	var n := 14
	for i in n:
		var p := top.lerp(foot, (i + .5) / n)
		s.box(p + Vector3.DOWN * .03, Vector3(absf(top.x - foot.x) / n + .05, .07, wide), PALE)
	for z: float in [-1.0, 1.0]:
		s.tube([top + Vector3(0, -.12, z * wide / 2), foot + Vector3(0, -.12, z * wide / 2)], .10, DARK, 4)
		s.tube([top + Vector3(0, .95, z * wide / 2), foot + Vector3(0, .95, z * wide / 2)], .035, ROPE)
		for t: float in [0.0, .33, .66, 1.0]:
			s.box(top.lerp(foot, t) + Vector3(0, .45, z * wide / 2), Vector3(.09, 1.05, .09), TIMBER)

func _block(at: Vector3, size: Vector3, turn := 0.0, layer := 1) -> void:
	_solid(at, size, null, layer).rotation.y = deg_to_rad(turn)

func _crate(s: Shape, foot: Vector3, size: float, high: float, turn := 0.0) -> void:
	s.at = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), foot)
	s.box(Vector3(0, high / 2, 0), Vector3(size - .06, high - .04, size - .06), PALE)
	for y: float in [.06, high - .06]:
		for k: float in [-1.0, 1.0]:
			s.box(Vector3(0, y, k * size / 2), Vector3(size, .12, .06), TIMBER)
			s.box(Vector3(k * size / 2, y, 0), Vector3(.06, .12, size), TIMBER)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			s.box(Vector3(a * size / 2, high / 2, b * size / 2), Vector3(.1, high, .1), TIMBER)
	s.at = Transform3D.IDENTITY
	_block(foot + Vector3.UP * high / 2, Vector3(size, high, size), turn)

func _barrel(s: Shape, at: Vector3, k := 1.0) -> void:
	s.lathe(at, [.30 * k, 0, .37 * k, .25 * k, .38 * k, .30 * k, .40 * k, .48 * k, .38 * k, .66 * k, .37 * k, .71 * k, .30 * k, .95 * k, .27 * k, .90 * k, 0, .90 * k], PALE, 12, DARK)
	_block(at + Vector3.UP * .47 * k, Vector3(.7, .95, .7) * k)

func _stall(s: Shape, at: Vector3, turn: float, a: Color, b: Color, goods: Color) -> void:
	s.at = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	for x: float in [-1.3, 1.3]:
		s.box(Vector3(x, 1.25, -.8), Vector3(.1, 2.5, .1), TIMBER)
		s.box(Vector3(x, 1.05, .8), Vector3(.1, 2.1, .1), TIMBER)
	s.box(Vector3(0, .84, .35), Vector3(2.7, .08, .9), PALE)
	s.box(Vector3(0, .42, .72), Vector3(2.6, .76, .05), TIMBER)
	s.cloth(Vector3(-1.45, 2.55, -.95), Vector3(1.45, 2.55, -.95), Vector3(1.45, 2.05, 1.15), Vector3(-1.45, 2.05, 1.15), .10, a, b)
	for i in 3:
		s.box(Vector3(-.85 + i * .85, .96, .4), Vector3(.7, .16, .6), DARK)
		for k in 6:
			s.lathe(Vector3(-1.05 + i * .85 + (k % 3) * .2, 1.0, .28 + (k / 3) * .24), [0, 0, .09, .05, .09, .11, 0, .17], goods.lerp([a, PALE, goods][i], .35), 6)
	s.at = Transform3D.IDENTITY
	_block(at + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0, .44, .35), Vector3(2.7, .88, .9), turn)

func _furnish(s: Shape) -> void:
	for r: Array in RAILS:
		var a := Vector3(r[0], r[4], r[1])
		var b := Vector3(r[2], r[4], r[3])
		var n := maxi(1, roundi(a.distance_to(b) / 1.6))
		for i in n + 1:
			s.box(a.lerp(b, float(i) / n) + Vector3.UP * .48, Vector3(.1, .96, .1), TIMBER)
		for i in n:
			for y: float in [.92, .5]:
				s.rope(a.lerp(b, float(i) / n) + Vector3.UP * y, a.lerp(b, float(i + 1) / n) + Vector3.UP * y, .06, .025, ROPE)
		_block((a + b) / 2 + Vector3.UP * .45, Vector3(maxf(.12, absf(a.x - b.x)), .9, maxf(.12, absf(a.z - b.z))), 0.0, 8)
	_stairs(s, Vector3(8, TOP, 2.2), Vector3(1, MID, 2.2), 2.4)
	_stairs(s, Vector3(-4, MID, -5), Vector3(3, 0, -5), 2.4)
	# ribs of the ship, posts under the decks, and the beams between them
	for i in 15:
		var x := -21.0 + i * 3.0
		for side: float in [-1.0, 1.0]:
			var pts := []
			for j in 13:
				var y := j * 1.0
				if side < 0.0 and absf(x - 6.5) < 4.3 and y < 6.0:
					continue
				pts.append(Vector3(x, y, side * (half(x, y) - .38)))
			if pts.size() > 1 and half(x, 0.0) > 1.0:
				s.tube(pts, .19, DARK, 4)
	for p: Array in [[-10, -4, 0, MID], [-10, 4, 0, MID], [-16, -4, 0, MID], [-16, 4, 0, MID], [-4, 0, 0, MID], [8, .4, 0, TOP], [8, -5.5, 0, TOP], [2, 6.6, MID, TOP], [-4, 6.6, 0, TOP], [-10, 6.6, MID, TOP], [-10, -6, MID, TOP], [-16, -5, MID, TOP], [8, 6.6, 0, TOP]]:
		s.box(Vector3(p[0], (p[2] + p[3]) / 2 - .15, p[1]), Vector3(.32, p[3] - p[2] - .3, .32), TIMBER)
		_block(Vector3(p[0], (p[2] + p[3]) / 2 - .15, p[1]), Vector3(.34, p[3] - p[2] - .3, .34), 0.0, 8)
	# the mast, snapped, with a yard for the washing
	s.tube([Vector3(-6.8, 0, -1.6), Vector3(-6.7, 9, -1.5), Vector3(-6.3, 17.5, -1.2)], .42, TIMBER, 10)
	_block(Vector3(-6.7, 6, -1.5), Vector3(.8, 12, .8))
	s.tube([Vector3(-6.2, 13, -7), Vector3(-6.6, 13.4, 6)], .16, TIMBER, 8)
	for l: Array in [[Vector3(-6.6, 11.4, -1.4), Vector3(8, 10.6, 4.5), 0], [Vector3(-6.6, 10.6, -1.4), Vector3(7.8, 10.4, -7.0), 1]]:
		s.rope(l[0], l[1], .7, .02, ROPE)
		for i in 5:
			var t := .18 + i * .16
			var p: Vector3 = l[0].lerp(l[1], t) + Vector3.DOWN * .7 * 4 * t * (1 - t)
			var d: Vector3 = (l[1] - l[0]).normalized() * .45
			var h: Vector3 = Vector3.DOWN * [1.1, .8, 1.3, .7, 1.0][i]
			var col: Color = [Color("#d9cdb2"), Color("#b5563f"), Color("#4f7f86"), YELLOW, Color("#d9cdb2")][(i + l[2] * 2) % 5]
			s.cloth(p - d, p + d, p + d + h, p - d + h, .03, col, col * .93, 6)
	# bow: Kit's hammock and chest
	for z: float in [-1.0, 1.0]:
		s.box(Vector3(18.4, TOP + 1.1, z * 1.7), Vector3(.18, 2.2, .18), TIMBER)
	s.cloth(Vector3(17.95, TOP + 1.15, -1.3), Vector3(17.95, TOP + 1.15, 1.3), Vector3(18.85, TOP + 1.15, 1.3), Vector3(18.85, TOP + 1.15, -1.3), .55, Color("#c7b58c"), Color("#b9a67c"), 10)
	for z: float in [-1.0, 1.0]:
		s.rope(Vector3(18.4, TOP + 1.7, z * 1.7), Vector3(18.4, TOP + 1.12, z * 1.3), .02, .03, ROPE)
	_crate(s, Vector3(15.6, TOP, 3.6), 1.0, .7, 12)
	# outside: broken planks round the breach, the wales, the bowsprit and her name
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 17:
		var y := .1 + i * .34
		for e: float in [-1.0, 1.0]:
			var x := 6.5
			while _hole(x, y, -1.0) and absf(x - 6.5) < 6.0:
				x += e * .1
			var l := r.randf_range(.5, 1.7)
			s.box(Vector3(x - e * (l / 2 - .5), y, -(half(x, y) - .14)), Vector3(l, .30, .13), Color("#64766c"), Vector3(0, r.randf_range(-7, 7), r.randf_range(-5, 5)))
	for y: float in [3.7, 7.7]:
		for side: float in [-1.0, 1.0]:
			var pts := []
			for x in range(-24, 24):
				if side > 0.0 or absf(x - 6.5) > 4.5 or y > 6.0:
					pts.append(Vector3(x, y, side * (half(x, y) + .03)))
				elif pts.size() > 1:
					s.tube(pts, .17, DARK, 5)
					pts = []
			s.tube(pts, .17, DARK, 5)
	for x: float in [-20, -16.5, -13, -9.5, -6, -2.5, 13.5]:      # lit windows
		for side: float in [-1.0, 1.0]:
			s.box(Vector3(x, 6.1, side * (half(x, 6.1) + .02)), Vector3(.95, .8, .12), DARK)
			s.box(Vector3(x, 6.1, side * (half(x, 6.1) + .07)), Vector3(.72, .57, .10), Color("#ffd27a"))
			s.box(Vector3(x, 6.1, side * (half(x, 6.1) + .11)), Vector3(.07, .57, .08), DARK)
	s.tube([Vector3(20, 9.6, 0), Vector3(30, 14.0, 0)], .30, TIMBER, 8)
	s.tube([Vector3(20.2, -1, 0), Vector3(21.6, 4, 0), Vector3(23.4, 9, 0), Vector3(24.4, 13.2, 0)], .30, DARK, 6)
	s.rope(Vector3(29.6, 13.8, 0), Vector3(-6.3, 17.2, -1.2), 1.6, .04, ROPE)
	if not quiet:
		for side: float in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = "PATIENT MARGARET"
			l.font = load("res://fonts/ZillaSlab-Bold.ttf")
			l.font_size = 96
			l.pixel_size = .0085
			l.modulate = Color("#d9cdb2")
			l.outline_size = 0
			l.shaded = true
			l.position = Vector3(16.0, 8.9, side * (half(16.0, 8.9) + .12))
			var t := (half(17.5, 8.9) - half(14.5, 8.9)) / 3.0
			l.rotation = Vector3(0, atan(-t) if side > 0.0 else PI + atan(t), 0)
			add_child(l)
	# stern: seats, the lamp-reader's cabin, crates up to the loft
	for p: Array in PEOPLE.values():        # seated people have their hips a little behind the place they are given
		if p[3].begins_with("Sit"):
			s.box(p[1] + Basis(Vector3.UP, deg_to_rad(p[2])) * Vector3(0, .22, -.38), Vector3(.62, .44, .5), TIMBER, Vector3(0, p[2], 0))
	s.box(Vector3(-14.5, TOP + 1.35, 8.9), Vector3(5.6, 2.7, .12), PALE)
	s.box(Vector3(-17.3, TOP + 1.35, 7.6), Vector3(.12, 2.7, 2.6), PALE)
	s.box(Vector3(-14.5, TOP + 2.8, 7.4), Vector3(6.0, .12, 3.4), DARK, Vector3(-7, 0, 0))
	s.box(Vector3(-11.8, TOP + 1.25, 6.0), Vector3(.14, 2.5, .14), TIMBER)
	_block(Vector3(-17.3, TOP + 1.35, 7.6), Vector3(.2, 2.7, 2.6))
	_block(Vector3(-14.5, TOP + 2.8, 7.4), Vector3(6.0, .2, 3.4))
	s.box(Vector3(-15.0, TOP + .8, 8.2), Vector3(2.4, .08, .9), TIMBER)
	_block(Vector3(-15.0, TOP + .42, 8.2), Vector3(2.4, .84, .9))
	for i in 7:
		s.box(Vector3(-16.0 + i * .33, TOP + .9 + (i % 3) * .03, 8.2 + (i % 2) * .2), Vector3(.26, .08 + (i % 3) * .06, .34), [Color("#8c3b30"), Color("#2f5b66"), PALE][i % 3], Vector3(0, i * 23, 0))
	s.tube([Vector3(-12.6, TOP + 1.35, 5.6), Vector3(-12.3, TOP + 1.62, 4.9)], .07, Color("#a07a30"), 10)      # telescope
	for a: float in [0.0, 2.1, 4.2]:
		s.tube([Vector3(-12.5, TOP + 1.4, 5.4), Vector3(-12.5 + cos(a) * .4, TOP, 5.4 + sin(a) * .4)], .025, DARK, 4)
	_crate(s, Vector3(-18.0, TOP, -6.4), 1.5, 1.2, 6)
	_crate(s, Vector3(-16.0, TOP, -6.9), 1.5, 1.2, -4)      # from here the loft is an edge to catch, not a jump
	s.box(Vector3(-12.6, LOFT - .1, -7.0), Vector3(4.2, .2, 3.2), PALE)
	_block(Vector3(-12.6, LOFT - .15, -7.0), Vector3(4.2, .3, 3.2))
	for x: float in [-14.4, -10.8]:
		for z: float in [-8.3, -5.6]:
			s.box(Vector3(x, (TOP + LOFT) / 2 - .1, z), Vector3(.18, LOFT - TOP, .18), TIMBER)
			s.box(Vector3(x, LOFT + 1.1, z), Vector3(.1, 2.2, .1), TIMBER)
	s.cloth(Vector3(-14.6, LOFT + 2.3, -8.5), Vector3(-10.6, LOFT + 2.3, -8.5), Vector3(-10.6, LOFT + 2.0, -5.4), Vector3(-14.6, LOFT + 2.0, -5.4), .25, YELLOW, Color("#d9cdb2"))
	# market
	_stall(s, Vector3(-12.6, MID, -6.6), 0, Color("#2f7f7c"), Color("#d9cdb2"), Color("#c46a4a"))
	_stall(s, Vector3(-7.4, MID, -7.2), 0, Color("#c4583f"), Color("#d9cdb2"), Color("#7fa07a"))
	_stall(s, Vector3(-13.6, MID, 7.0), 180, YELLOW, Color("#d9cdb2"), Color("#5f8f98"))
	for i in 6:
		s.rope(Vector3(-10.4, MID + 1.5 - i * .2, 7.4), Vector3(-8.0, MID + 1.5 - i * .2, 7.4), .12, .015, ROPE)
	# Osk's desk with the sign-out book
	s.box(Vector3(-.6, MID + .9, 3.95), Vector3(1.5, .08, .8), PALE, Vector3(0, 30, 0))
	s.box(Vector3(-.6, MID + .45, 3.95), Vector3(1.2, .86, .5), TIMBER, Vector3(0, 30, 0))
	s.box(Vector3(-.6, MID + .97, 3.95), Vector3(.55, .05, .38), Color("#e6dcc0"), Vector3(0, 30, 0))
	_block(Vector3(-.6, MID + .47, 3.95), Vector3(1.5, .94, .8), 30)
	# Marrin's fire: a stone ring, a pot, the anvil
	s.lathe(Vector3(-15.8, MID, .6), [.95, 0, .95, .45, .7, .45, .65, .2, 0, .2], Color("#76817c"), 9)
	_block(Vector3(-15.8, MID + .25, .6), Vector3(1.5, .5, 1.5))
	s.lathe(Vector3(-15.8, MID + .75, .6), [.12, 0, .42, .14, .46, .4, .40, .55, .44, .6, .36, .56, .34, .46, 0, .46], Color("#2d3032"), 12)
	for a: float in [.4, 2.5, 4.6]:
		s.tube([Vector3(-15.8 + cos(a) * .9, MID, .6 + sin(a) * .9), Vector3(-15.8, MID + 2.1, .6)], .04, DARK, 5)
	s.box(Vector3(-18.0, MID + .35, 1.8), Vector3(.5, .7, .5), TIMBER)
	s.box(Vector3(-18.0, MID + .82, 1.8), Vector3(.75, .22, .28), Color("#3b4144"))
	_block(Vector3(-18.0, MID + .45, 1.8), Vector3(.7, .9, .5))
	# Dorrit's berth under the gallery: a made bed and the yellow rope
	s.box(Vector3(5.4, MID + .25, 8.3), Vector3(2.1, .5, 1.0), TIMBER)
	s.box(Vector3(5.5, MID + .55, 8.3), Vector3(1.9, .12, .95), Color("#4f6f86"))
	s.box(Vector3(4.6, MID + .66, 8.3), Vector3(.4, .14, .7), Color("#d9cdb2"))
	_block(Vector3(5.4, MID + .3, 8.3), Vector3(2.1, .6, 1.0))
	for i in 4:
		var ring := []
		for k in 13:
			ring.append(Vector3(3.2 + cos(TAU * k / 12) * (.34 - i * .02), MID + .05 + i * .07, 8.4 + sin(TAU * k / 12) * (.34 - i * .02)))
		s.tube(ring, .035, YELLOW, 5)
	# cargo below, and buckets for the new drip
	for p: Array in [[Vector3(12, 0, 2.6), 1.2, 1.2, 8], [Vector3(13.4, 0, 2.2), 1.3, 1.3, -14], [Vector3(12.6, 1.25, 2.4), 1.0, 1.0, 30], [Vector3(-8, 0, 5.5), 1.4, 1.2, 0], [Vector3(-13, 0, -5), 1.4, 1.2, 20]]:
		_crate(s, p[0], p[1], p[2], p[3])
	for p: Vector3 in [Vector3(11.2, 0, -3.4), Vector3(12.0, 0, -3.0), Vector3(-6, MID, 7.8), Vector3(-5.1, MID, 8.2), Vector3(2.4, 0, 3.6), Vector3(-20.5, MID, 4.5), Vector3(-20.8, MID, 3.6)]:
		_barrel(s, p)
	s.lathe(Vector3(9.0, 0, -5.6), [.2, 0, .27, .38, .25, .38, .19, .06, 0, .06], Color("#7b8a88"), 10)
	# Dorrit's yellow rope posts along the way out
	for z: float in [-17, -25, -33, -41, -49]:
		var x := way(z) + 3.0
		var y := height(x, z)
		s.tube([Vector3(x, y - .3, z), Vector3(x + .1, y + 1.7, z)], .07, TIMBER, 6)
		s.lathe(Vector3(x + .08, y + 1.25, z), [.10, 0, .13, .05, .13, .22, .10, .27], YELLOW, 8)
		s.cloth(Vector3(x + .1, y + 1.6, z), Vector3(x + .7, y + 1.55, z + .1), Vector3(x + .7, y + 1.3, z + .1), Vector3(x + .1, y + 1.3, z), .03, YELLOW, YELLOW * .94, 4)
	for h: Array in HOUSES:
		_model("hull_house", h[0] + Vector3.UP * (height(h[0].x, h[0].z) - .15), 7.0 / 6.77, Vector3(0, h[1], 0), Color("#c3cdc0"))
	_model("ship", Vector3(-35, 1.0, -46), 1.5, Vector3(7, 118, 15), Color("#9fb3ab"))

## One of the downloaded models: solid, and bleached towards driftwood.
func _model(n: String, at: Vector3, k: float, turn: Vector3, tint: Color) -> void:
	var m: Node3D = load("res://models/%s.glb" % n).instantiate()
	m.position = at
	m.scale = Vector3.ONE * k
	m.rotation_degrees = turn
	add_child(m)
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		g.create_trimesh_collision()
		for i in g.mesh.get_surface_count():
			var mat: BaseMaterial3D = g.mesh.surface_get_material(i).duplicate()
			mat.albedo_color = mat.albedo_color * tint
			mat.roughness = .95
			g.set_surface_override_material(i, mat)
		if n == "hull_house":    # its lowest point is the floor
			m.position.y -= (g.transform * g.get_aabb()).position.y * k

# ---------- ground ----------

## Middle of the path from the breach to the kelp.
static func way(z: float) -> float:
	return lerpf(6.5, 0.0, smoothstep(-14.0, -44.0, z)) + 2.2 * sin(z * .11) * smoothstep(-14.0, -24.0, z)

func height(x: float, z: float) -> float:
	var out := absf(z) - half(clampf(x, -LONG, LONG), 0.0)     # distance from the hull
	if absf(x) > LONG:
		out = maxf(out, absf(x) - LONG)
	var free := smoothstep(1.0, 9.0, out)
	if z < 0.0:
		free *= smoothstep(3.0, 9.0, absf(x - way(z)))
	for h: Array in HOUSES:
		free *= smoothstep(8.0, 13.0, Vector2(x - h[0].x, z - h[0].z).length())
	var y := (noise.get_noise_2d(x, z) * 2.4 + .7) * free
	y += 1.7 * smoothstep(.3, 1.6, out) * exp(-maxf(0.0, out) / 3.0) * (smoothstep(4.0, 8.0, absf(x - 6.5)) if z < 0.0 else 1.0)   # sand blown against the hull
	return y + smoothstep(0.0, 16.0, maxf(maxf(absf(x) - 42.0, z - 22.0), 0.0)) * 11.0

func _free_spot(x: float, z: float, gap: float) -> bool:
	return z < -half(clampf(x, -LONG, LONG), 0.0) - 5.0 - gap and absf(x - way(z)) > 4.0 + gap and HOUSES.all(func(h): return Vector2(x - h[0].x, z - h[0].z).length() > 9.5 + gap)

# ---------- light and air ----------

func _look() -> void:
	_sky()
	_env.fog_density = .007
	_held_sea(PI - .95, TAU + .95, 125.0, Vector2.ZERO)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var area := Rect2(-48, -61, 96, 50)
	_scatter([["stalk0", "blades0"], ["stalk1", "blades1"], ["stalk2", "blades2"]], 46, 1.0, .8, 1.2, 1.0, "stalk", r, Rect2(-48, -61, 96, 28))
	_scatter([["brain0"], ["brain1"], ["stone0"], ["stone1"], ["stone2"]], 26, 1.2, .5, 1.8, .72, "rock", r, area)
	_scatter([["coral0"], ["coral1"], ["coral2"]], 60, .2, .5, 1.2, 1.0, "", r, area)
	var post := _prop("post")
	post.position = BELL
	add_child(post)
	_bell_mesh = _prop("bell")
	_bell_mesh.position = BELL + Vector3(.6, 1.98, 0)
	_bell_mesh.scale = Vector3.ONE * 1.25
	add_child(_bell_mesh)
	for l: Array in [[Vector3(-15.8, MID + 1.1, .6), 7.5, 1.7, "#ff9a4a"], [Vector3(-10.4, MID + 2.7, -4.2), 8.0, 1.1, "#ffc67a"], [Vector3(-10.4, MID + 2.7, 4.6), 8.0, 1.1, "#ffc67a"], [Vector3(3.8, MID + 2.8, 7.4), 6.0, .9, "#ffc67a"], [Vector3(11, 3.2, 0), 9.0, 1.1, "#ffc67a"], [Vector3(-8, 2.9, 0), 9.0, 1.0, "#ffc67a"], [Vector3(-14.2, TOP + 2.2, 7.2), 5.0, .9, "#ffc67a"]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = l[1]
		o.light_energy = l[2]
		o.light_color = Color(l[3])
		add_child(o)
		if l[2] < 1.6:
			var b := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = .11
			sp.height = .28
			sp.radial_segments = 10
			sp.rings = 5
			b.mesh = sp
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("#ffdf9c")
			b.material_override = m
			b.position = l[0]
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
	_rising(Vector3(-15.8, MID + .4, .6), Color("#ffab45"), .07, .7, 14)
	_rising(Vector3(-15.8, MID + 1.4, .6), Color(.85, .92, .88, .22), .22, 2.6, 10)
	_motes()
	_drip()

func _rising(at: Vector3, c: Color, size: float, life: float, n: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.position = at
	p.direction = Vector3.UP
	p.spread = 14
	p.gravity = Vector3(.1, .5, 0)
	p.initial_velocity_min = .4
	p.initial_velocity_max = .9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = .22
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0, .25, 1])
	p.color_ramp = fade
	var q := SphereMesh.new()
	q.radius = size
	q.height = size * 2
	q.radial_segments = 8
	q.rings = 4
	var m := _glow(c, c.a)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	q.material = m
	p.mesh = q
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)

## The first drip in three hundred years, on Osk's desk.
func _drip() -> void:
	var d := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = .035
	m.height = .11
	d.mesh = m
	var c := StandardMaterial3D.new()
	c.albedo_color = Color("#bff3ee")
	c.emission_enabled = true
	c.emission = Color("#5fbfb8")
	d.material_override = c
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(d)
	var to := Vector3(-.2, MID + .96, 3.75)
	while is_inside_tree():
		d.visible = true
		var tw := d.create_tween()
		tw.tween_property(d, "position", to, 1.5).from(to + Vector3.UP * 11.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		d.visible = false
		_burst(to, 7, Color("#d6f5ea"), .02, 1.4, .35, 8.0, 2.0)
		await get_tree().create_timer(2.2).timeout

func _process(dt: float) -> void:
	if quiet:
		return
	_draw_trail()
	_bell_t += dt
	_bell_mesh.rotation.z = .5 * sin(_bell_t * 9.0) * exp(-_bell_t * 1.6)
	_env.adjustment_saturation = .45 if Game.rewinding else 1.08

# ---------- what Kit can do here ----------

func place() -> String:
	return "Longberth"

func goal() -> String:
	if Game.story.get("signed", false) and not Game.owns("sword"):
		return "Fetch your sword from Marrin, by the fire"
	return "Leave through the hole in the hull" if Game.story.get("signed", false) else "Sign out with Osk on the market deck"

func near_bell() -> bool:
	return hero.global_position.distance_to(BELL) < 2.0

func _near() -> Villager:
	var best: Villager
	var r := 2.5
	for v in people:
		var d := v.global_position.distance_to(hero.global_position)
		if d < r:
			best = v
			r = d
	return best

func route() -> Array:
	if lesson.to_loft():
		return [START, Vector3(9.5, TOP, 5), Vector3(9.5, TOP, 8.3), Vector3(-9.6, TOP, 8.0), Vector3(-10.8, TOP, 4.0), Vector3(-17.6, TOP, -1.0), Vector3(-20.2, TOP, -5.6)]
	var r := [START, Vector3(9, TOP, 2.2), Vector3(.2, MID, 2.2), Vector3(-5.2, MID, 1.6)] + ([] if Game.owns("sword") else [Vector3(-13.6, MID, 1.9), Vector3(-5.2, MID, 1.0)]) + [Vector3(-5.2, MID, -5), Vector3(4, 0, -5), Vector3(6.5, 0, -13)]
	for z: float in [-17, -25, -33, -41, -49]:
		r.append(Vector3(way(z) + 3.0, height(way(z) + 3.0, z), z))
	return r

func prompt() -> String:
	if _with:
		return "E   Go on"
	var v := _near()
	if v:
		return "E   Talk to " + v.called
	return bell_prompt()

func use(_who: Kit) -> bool:
	var v := _with if _with else _near()
	if v:
		_talk(v)
		return false
	if near_bell() and _bell_t > 1.5:
		_bell_t = 0.0
		ring_bell(BELL)
		return true
	return false

## What the coat changes: who has something new to say, and the chair by the bell.
func _coat_news() -> void:
	if not Game.story.get("coat", false):
		return
	var to: String = Game.story.get("coat_to", "")
	for v in people:
		var new: Array = COAT.get(v.id, []) if to == "" else []
		var after: Dictionary = AFTER.get(v.id, {})
		if new.is_empty() and to:
			new = after.get(to, after.get("", []))
		if new and v.lines != new:
			v.lines = new
			v.said = 0
	if to == "constance" and _chair == null and not quiet:
		var s := Shape.new()
		s.at = Transform3D(Basis(Vector3.UP, deg_to_rad(40)), Vector3(-19.7, TOP, 2.3))
		s.box(Vector3(0, .42, 0), Vector3(.5, .06, .5), PALE)
		s.box(Vector3(0, .78, -.23), Vector3(.5, .5, .05), PALE)
		for x: float in [-.2, .2]:
			for z: float in [-.2, .2]:
				s.box(Vector3(x, .2, z), Vector3(.06, .42, .06), TIMBER)
		_chair = s.done(_still())
		add_child(_chair)

func _talk(v: Villager) -> void:
	if v.id == "marrin" and not Game.owns("sword"):
		add_child(Gifts.Sword.new())
		return
	var line := v.next()
	_with = v if line else null
	speech = [v.called, line] if line else []
	if line == "" and Game.story.get("coat", false) and Game.story.get("coat_to", "") == "" and v.id in COAT and v.said > v.lines.size():
		Game.story.coat_to = v.id
		Game.store()
		_coat_news()
	if v.id == "marrin" and v.said >= 2:      # soup
		hero.health = Game.stat("max_health")
		hero.broth = 3
		hero.health_changed.emit()
	if v.id == "osk" and v.said >= 4 and not Game.story.get("signed", false):
		Game.story.signed = true
		Game.store()

func _physics_process(_dt: float) -> void:
	if _with and _with.global_position.distance_to(hero.global_position) > 4.0:
		_with.talking = false
		_with = null
		speech = []
	if _bar and (hero.global_position.z < -5.5 and hero.global_position.y < 2.0) != _called:
		_called = not _called
		speech = ["Marrin Oake", "Kit! You're going out there with your bare hands? Your sword's up here, by the fire."] if _called else []
	if hero.global_position.z < EXIT and not _gone:
		_gone = true
		Game.go("forest", "home")

func interesting(at: Vector3, f: Vector3) -> Node3D:
	var v := _near()
	return v if v and f.dot((v.global_position - at).normalized()) > -.1 else super(at, f)

func kit_died() -> void:
	await get_tree().create_timer(1.9).timeout
	hero.revive(START)
	cam.snap()
