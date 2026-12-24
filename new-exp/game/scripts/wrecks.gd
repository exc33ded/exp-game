extends Wild
## The hanging wrecks: evacuation ships caught in giant kelp, one above the other. The way spirals up (docs/systems.md section 9):
## lowest ship with Dorrit's hook > three rings > second ship with the camp > two wall runs > third ship > two rings > top ship.
## The held sea stands at -z. A drop onto a deck, a net or a stage is part of the way; a fall to the sand ends on the last firm footing (Wild._catch).

const START := Vector3(0, .1, 0)
const HOME_AT := 9.0         # z: back into the forest
const BELL := Vector3(-1.3, 0, -7.4)
const LOW := 3.0             # decks
const ROOF := 8.0            # the lowest ship's cabin: too high without the rope
const MID := 13.0
const THIRD := 17.6
const CATCH := 17.0          # the ship under the last rings
const TOP := 25.0
const LOOKOUT := 28.4
const NEST := 32.0

# name: [middle of the deck, turn, length, half width, depth of the hull]
const SHIPS := {
	"low": [Vector3(0, LOW, -22), 0.0, 30.0, 4.6, 4.4],
	"mid": [Vector3(-12, MID, -55.5), 180.0, 26.0, 4.7, 4.6],
	"third": [Vector3(16.5, THIRD, -62.1), 0.0, 24.0, 4.8, 5.6],
	"catch": [Vector3(18, CATCH, -48.9), 180.0, 22.0, 4.6, 4.6],
	"top": [Vector3(24, TOP, -27), -90.0, 26.0, 4.8, 5.0],
}
const HOOK_AT := Vector3(2.6, LOW, -21.2)
const RINGS := [Vector3(-7.6, 10.2, -22), Vector3(-16.5, 12.2, -31), Vector3(-19.5, 13.4, -39.4), Vector3(-18, 15.0, -49.2)]
const STAGES := [Vector3(-18.3, 10.2, -34.4), Vector3(-19.3, 11.3, -43.2)]     # hatch covers slung between the rings: somewhere to breathe
const DROPPED := [Vector3(0, 11, -32.5), Vector3(-3, 13.4, -41), Vector3(-5, 15.2, -49.2)]     # let down from the second ship: the short way back up
const LAST := [Vector3(23.5, 23.8, -51.5), Vector3(24, 27.2, -42)]
const NEST_RING := Vector3(26.5, 34.2, -34)
const REEL := Vector3(-1.9, MID, -52.7)
const CAMP := Vector3(-9.5, MID, -57.6)
const MID_BELL := Vector3(-2.4, MID, -58.2)
const KETTLE := Vector3(10.5, LOW, -20.6)
const BOOK := Vector3(-20.5, MID, -57.2)
const GLOVE := Vector3(22.3, TOP, -21.8)
const TIN := Vector3(25.8, TOP, -21.8)
const RAFTER := Vector3(24, NEST, -34.0)
const DOWN := Vector3(24, LOOKOUT, -21.6)

# where, who [kind, place, turn]
const GROUPS := [
	[Vector3(3, LOW, -22), [["oilskin", Vector3(7, LOW, -23.5), -90.0], ["oilskin", Vector3(10, LOW, -20.5), 200.0], ["oilskin", Vector3(-4, LOW, -23.5), 30.0]]],
	[Vector3(-14, MID, -55.5), [["kiteray", Vector3(-11, MID, -56.5), 0.0], ["kiteray", Vector3(-17, MID, -56.0), 90.0]]],
	[Vector3(16, THIRD, -61), [["oilskin", Vector3(12, THIRD, -62), 90.0], ["oilskin", Vector3(16, THIRD, -64), 0.0], ["oilskin", Vector3(9, THIRD, -60.5), 60.0]]],
	[Vector3(20, CATCH, -49), [["urchin", Vector3(15, CATCH, -48), 20.0], ["urchin", Vector3(19.5, CATCH, -46.8), 40.0], ["kiteray", Vector3(20, CATCH, -49), 0.0]]],
	[Vector3(24, TOP, -32), [["oilskin", Vector3(22, TOP, -30), 180.0], ["oilskin", Vector3(26.2, TOP, -29.5), 180.0], ["kiteray", Vector3(24, TOP, -28.8), 180.0]]],
]
const BACK := [Vector3(0, LOW, -20), Vector3(-6, MID, -55.5), Vector3(24, THIRD, -56.4), Vector3(24, THIRD, -56.4), Vector3(24, TOP, -36)]
const POSTS := [Vector3(-2.6, 0, -2), Vector3(-6.2, 0, -10), Vector3(0, LOW, -19), Vector3(-9.6, ROOF, -24.8), Vector3(-19.7, 10.2, -35.8), Vector3(-20.7, 11.3, -44.6), Vector3(-17.2, MID, -52.4), Vector3(-.4, MID, -53.2), Vector3(10.5, MID, -54.1), Vector3(25.5, THIRD, -54.2), Vector3(21, THIRD, -59.0), Vector3(26.6, TOP, -37), Vector3(26.2, LOOKOUT, -26)]

const WHY := [
	["A brass plate under the bell", "'RING IT. The next one up will answer, and whoever comes after you can find the way. I hung them for exactly that. D.'"],
	["Kit", "One at every turning. Ring here, and the rope ahead wakes up."]]
const WHY2 := [
	["A second brass plate", "'HALFWAY. Ring it. If you are reading this and you are not me, well done, and mind the painted walls. D.'"]]
const HOOK := [
	["Dorrit's hook", "Driven into the mast up to the barbs. The handle is worn to the shape of a hand a little larger than Kit's."],
	["Dorrit's hook", "The rope behind it has been cut. Not frayed: cut, in one go, with a good blade."],
	["Kit", "You never let go of this. You told me so every single day."]]
const LETTER2 := [
	["Caught Letter, in a kettle", "'Hattie, you said I'd be late to my own funeral and I am pleased to report a queue. I've made nine friends.'"],
	["Caught Letter, in a kettle", "'There's a girl here minding a little one all on her own, and doing it better than we ever did. If they've nowhere to go I've said they can come to us.'"],
	["Caught Letter, in a kettle", "'I've not asked you. This is me asking. Tobias.'"]]
const LETTER3 := [
	["Caught Letter, used as a bookmark", "'Sirs, I resign. I also wish to report an error in this morning's drawing, sheet nine. The fastening line has been laid over the causeway, where people are standing.'"],
	["Caught Letter, used as a bookmark", "'I'm sure it is a slip. I have left my sandwich on the desk to show I mean to come back and explain. Please do nothing until I do. L. Coyle, copyist.'"]]
const LETTER6 := [
	["Caught Letter, on the yard", "'We've only the one ticket, but I'm working on it. If the small one gets there before me, they like the crusts cut off and they'll say they don't.'"],
	["Caught Letter, on the yard", "'They won't cry in front of you. That doesn't mean they're all right. Tell them a story with a boat in it. I'll be right behind. T.'"]]
const LOG := [
	["Dorrit's log, twelve years old", "'Foot of the wave, dead calm. Took a card, first I ever did. Man holding a door. Wanted the strength for hauling.'"],
	["Dorrit's log, twelve years old", "'A child came down after it, like a coat off a peg. Six or seven. Soaked through and breathing. Half a ticket in one fist.'"],
	["Dorrit's log, twelve years old", "'I have told Longberth I found the child on the sand. That is true as far as it goes.'"],
	["Dorrit's log, twelve years old", "'I will not take another card. I don't know what I took the first one from.'"],
	["In newer ink", "'Kit asked today if anyone had been with them. I said I saw no one. I should have said I didn't look up.'"]]
const GREY := [
	["A grey glove", "Very clean, and mended twice. Inside the cuff somebody has stitched 'H.P.'"],
	["Kit", "That isn't Dorrit's. Dorrit has never mended anything twice."]]
const VIEW := [
	["Kit", "There. That's Dunmarrow Light."],
	["Kit", "It's walking."],
	["Kit", "And you went after it. With no rope."]]
const REST := [["Dorrit's camp", "Two blankets, one still folded. The broth is cold, and there is enough for two. There was always enough for two."]]

var _hook_mesh: Node3D
var _dropped: Array[Node3D] = []
var _halo := {}              # ring: its light
var _light: Node3D
var _light_t := 0.0
var _mid_bell: Node3D

func _ready() -> void:
	id = "wrecks"
	near = 24.0
	rope = Game.story.get("hook", false)
	_sleepers()
	materials()
	mats.hull = mats.wood.duplicate()
	mats.hull.set_shader_parameter("dark", Color("#33443f"))
	mats.hull.set_shader_parameter("light", Color("#75877c"))
	mats.deck = mats.wood.duplicate()
	mats.deck.set_shader_parameter("dark", Color("#4d4a3c"))
	mats.deck.set_shader_parameter("light", Color("#9c9478"))
	_ground(Vector2(2, -34), 96, 104)
	for q: Array in [[Vector3(47, 0, -34), Vector3(1, 160, 108)], [Vector3(-43, 0, -34), Vector3(1, 160, 108)], [Vector3(2, 0, 16), Vector3(96, 160, 1)], [Vector3(2, 0, -84), Vector3(96, 160, 1)]]:
		_solid(q[0], q[1], null, 9)
	for n: String in SHIPS:
		_ship(n)
	var s := Shape.new()
	_build(s)
	_rings(s)
	_furnish(s)
	_grow(s)
	if quiet:
		s.done(null).free()
	else:
		add_child(s.done(_still()))
		_sky()
		_env.fog_density = .0075
		_held_sea(PI + .25, TAU - .25, 130.0, Vector2(2, -8))
		_motes()
		_far_ships()
		_walking_light()
	backdrop(Rect2(-46, -86, 96, 104))
	navigate(self)
	var at: Vector3 = {"bell": BELL + Vector3(-1.2, .1, .6), "far": DOWN + Vector3(0, .1, -1.6), "home": START}.get(Game.arrive, _start())
	populate(at, PI)
	_check = _start() if Game.arrive == "home" else at
	if rope:
		_take_hook()
	if Game.story.get("wreck_rope", false):
		_let_down()
	if Game.story.get("wreck_low", false):
		_kindle(RINGS)
	if Game.story.get("wreck_mid", false):
		_kindle(LAST + [NEST_RING])
	dress(Rect2(-36, -74, 76, 82), .7)

## Where a saved game goes on: at the last bell.
func _start() -> Vector3:
	return MID_BELL + Vector3(-1.2, .1, .8) if Game.story.get("wreck_mid", false) else BELL + Vector3(-1.2, .1, .6) if id in Game.bells else START

# ---------- the ground ----------

## Trodden from the way in to the plank and the bell.
func bare(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(0, 12), Vector2(-1.5, -4))), p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(-1.5, -4), Vector2(-4, -11))))
	return 1.0 - smoothstep(1.2, 4.0, d)

## A bowl of sand between coral cliffs, with a way in at +z.
func height(x: float, z: float) -> float:
	var gate := smoothstep(-6.0, 2.0, z)
	var wide := lerpf(36.0, 7.0, gate)
	var out := maxf(absf(x - 2.0 * (1.0 - gate)) - wide, -70.0 - z)
	var y := noise.get_noise_2d(x, z) * 1.3 * smoothstep(5.0, 12.0, Vector2(x, z + 14).length()) * smoothstep(2.0, 8.0, absf(z + 22.0) + maxf(0.0, absf(x) - 14.0))
	# sand banked against the lowest ship fills the gap under its sides
	var u := clampf(x / 15.0, -1.0, 1.0)
	var off := maxf(absf(z + 22.0) - 4.6 * half(u, 0.0), absf(x) - 15.0)
	y = lerpf(y, 1.35, smoothstep(3.6, -.3, off))
	return lerpf(y, 12.0 + noise.get_noise_2d(x * 2.0, z * 2.0) * 3.5, smoothstep(0.0, 5.0, out))

# ---------- ships ----------

## Half the width of a hull, 0 to 1: u from the stern (-1) to the bow (1), d from the deck (0) to the keel (1).
static func half(u: float, d: float) -> float:
	var plan := 1.0 - maxf(0.0, (u - .3) / .7) ** 2.2 - .18 * maxf(0.0, (-.5 - u) / .5)
	return maxf(.02, plan) * (1.0 - .82 * d ** 2.8)

func _ship(n: String) -> void:
	var q: Array = SHIPS[n]
	var long := int(q[2])
	var b := StaticBody3D.new()
	b.position = q[0]
	b.rotation.y = deg_to_rad(q[1])
	var hull := Shape.new()
	var deck := Shape.new()
	const ROWS := 6
	var at := func(i: int, j: int, side: float) -> Vector3:
		var u := 2.0 * i / long - 1.0
		return Vector3(i - long / 2.0, -q[4] * j / ROWS, side * q[3] * half(u, float(j) / ROWS))
	for i in long:
		for side: float in [-1.0, 1.0]:
			for j in ROWS:
				var c := [at.call(i, j, side), at.call(i + 1, j, side), at.call(i + 1, j + 1, side), at.call(i, j + 1, side)]
				var nn: Vector3 = (c[1] - c[0]).cross(c[3] - c[0]).normalized()
				hull.quad(c[0], c[1], c[2], c[3], [nn if nn.z * side > 0.0 else -nn], Color.WHITE)
		for j: int in [0, ROWS]:
			(deck if j == 0 else hull).quad(at.call(i, j, -1.0), at.call(i + 1, j, -1.0), at.call(i + 1, j, 1.0), at.call(i, j, 1.0), [Vector3.UP if j == 0 else Vector3.DOWN], Color.WHITE)
	for j in ROWS:       # the flat stern
		hull.quad(at.call(0, j, -1.0), at.call(0, j, 1.0), at.call(0, j + 1, 1.0), at.call(0, j + 1, -1.0), [Vector3.LEFT], Color.WHITE)
	var c := CollisionShape3D.new()       # solid all through: a shell would let Kit in
	var solid := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i in long + 1:
		for j in ROWS + 1:
			for side: float in [-1.0, 1.0]:
				points.append(at.call(i, j, side))
	solid.points = points
	c.shape = solid
	b.add_child(c)
	for part: Array in [[hull, mats.hull], [deck, mats.deck]]:
		var m: MeshInstance3D = part[0].done(part[1])
		if quiet:
			m.free()
		else:
			b.add_child(m)
	b.add_to_group("deck")
	add_child(b)

## A place on a ship: along from -1 (stern) to 1 (bow), across from -1 to 1, up from the deck.
func _on(n: String, u: float, v: float, up := 0.0) -> Vector3:
	var q: Array = SHIPS[n]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(q[1])), q[0]) * Vector3(u * q[2] / 2.0, up, v * q[3] * half(u, 0.0))

const TIMBER := Color("#6d6250")
const DARK := Color("#4a4338")
const PALE := Color("#a8997c")
const ROPE := Color("#a58a55")
const YELLOW := Color("#e2b52c")
const PAPER := Color("#efe6cc")

## A plank to walk up, from its foot to its top.
func _plank(foot: Vector3, top: Vector3, wide: float) -> void:
	var d := top - foot
	var b := _solid(foot + d / 2 + Vector3.DOWN * .1, Vector3(d.length() + .3, .2, wide), mats.wood)
	var x := d.normalized()
	b.basis = Basis(x, Vector3.UP.slide(x).normalized(), x.cross(Vector3.UP.slide(x).normalized()))
	b.add_to_group("deck")

func _rail(s: Shape, a: Vector3, b: Vector3) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.0))
	for i in n + 1:
		s.box(a.lerp(b, float(i) / n) + Vector3.UP * .5, Vector3(.12, 1.0, .12), TIMBER, Vector3(sin(i * 3.1) * 4.0, 0, sin(i * 5.3) * 4.0))
		if i < n:
			for y: float in [.5, .92]:
				s.rope(a.lerp(b, float(i) / n) + Vector3.UP * y, a.lerp(b, float(i + 1) / n) + Vector3.UP * y, .06, .025, ROPE)
	var w := _solid((a + b) / 2 + Vector3.UP * .55, Vector3(a.distance_to(b), 1.1, .1), null, 8)
	w.rotation.y = -atan2(b.z - a.z, b.x - a.x)

func _build(s: Shape) -> void:
	_plank(Vector3(-4, 0, -9.6), Vector3(-4, LOW + .02, -17.35), 2.2)
	# the lowest ship: cabin at the stern, stump of a mast with the hook in it
	_deck(Vector3(-12, (LOW + ROOF) / 2 - .1, -22), Vector3(6, ROOF - LOW + .2, 7.2), mats.hull)
	_mast(s, _on("low", .10, 0), 9.0, .32)
	# the corridor of the wall runs: nets below, so that nobody has to be brave
	_deck(Vector3(10.5, MID - 4, -55.5), Vector3(7, 8, 3.7), mats.hull)
	_deck(Vector3(24, THIRD - 5.27, -56.0), Vector3(4, 10.6, 5.1), mats.hull)
	for q: Array in [[7.4, 13.6, -57.0, -54.0, MID - 7.9], [22.4, 25.6, -58.1, -53.9, THIRD - 10.5]]:
		_trestle(s, Vector2(q[0], q[2]), Vector2(q[1], q[3]), q[4])
	for q: Array in [[1.6, -57.85, 18.6], [9.2, -57.85, 11.8], [14.4, -53.15, 19.4], [22.8, -53.15, 19.4]]:     # what the painted walls are nailed to
		var foot := height(q[0], q[1]) - .4
		s.box(Vector3(q[0], (foot + q[2]) / 2, q[1]), Vector3(.3, q[2] - foot, .3), DARK)
	for p: Vector3 in STAGES:
		_deck(p + Vector3.DOWN * .12, Vector3(3.8, .24, 3.8), mats.deck)
		for x: float in [-1.8, 1.8]:
			for z: float in [-1.8, 1.8]:
				s.tube([p + Vector3(x, 0, z), p + Vector3(x * .1, 6.5, z * .1)], .045, ROPE, 5)
		s.tube([p + Vector3(0, 6.4, 0), p + Vector3(0, 40, 0)], .08, ROPE, 5)
	for q: Array in [[1.0, 7.0], [14.0, 22.0]]:
		var a := Vector3(q[0], MID - 3.4, -55.5)
		var b := Vector3(q[1], MID - 5.4, -55.5)
		var n := _deck((a + b) / 2 + Vector3.DOWN * .06, Vector3(a.distance_to(b) + .1, .12, 3.6), null)
		n.rotation.z = atan2(b.y - a.y, b.x - a.x)
		for i in int(q[1] - q[0]) * 2 + 1:
			var p := a.lerp(b, i / (q[1] - q[0]) / 2.0)
			s.tube([p + Vector3(0, 0, -1.8), p + Vector3(0, 0, 1.8)], .022, ROPE, 4)
		for i in 8:
			var o := Vector3(0, 0, -1.8 + i * .514)
			s.tube([a + o, b + o], .022, ROPE, 4)
	_run_wall(s, Vector3(5.4, 15.2, -57.5), 8.2, 1.0)
	_run_wall(s, Vector3(18.6, 16.0, -53.5), 9.0, -1.0)
	# the top ship: a cabin, its roof the lookout, and a crow's nest
	for w: Array in [[21.0, 23.2, -27.0, -27.0, 3.2, 0.0], [24.8, 27.0, -27.0, -27.0, 3.2, 0.0], [23.2, 24.8, -27.0, -27.0, .8, 2.4], [21.0, 27.0, -21.0, -21.0, 3.2, 0.0], [21.0, 21.0, -27.0, -21.0, 3.2, 0.0], [27.0, 27.0, -27.0, -21.0, 3.2, 0.0]]:
		_solid(Vector3((w[0] + w[1]) / 2, TOP + w[5] + w[4] / 2, (w[2] + w[3]) / 2), Vector3(maxf(.24, w[1] - w[0]), w[4], maxf(.24, w[3] - w[2])), mats.hull)
	_deck(Vector3(24, LOOKOUT - .1, -24), Vector3(6.8, .2, 6.8), mats.deck)
	_mast(s, Vector3(24, TOP, -34.0), 13.0, .30)
	_deck(Vector3(24, NEST - .12, -34.0), Vector3(2.6, .24, 2.6), mats.deck)
	s.box(Vector3(24, NEST - 1.2, -34.0), Vector3(8.0, .22, .22), DARK)
	# rails where nobody has to pass
	_rail(s, _on("low", -.12, .97), _on("low", .3, .97))
	_rail(s, _on("mid", -.5, -.97), _on("mid", .3, -.97))
	_rail(s, _on("third", -.5, -.97), _on("third", .3, -.97))
	_rail(s, _on("top", -.6, .97), _on("top", .3, .97))
	_rail(s, _on("top", -.6, -.97), _on("top", .3, -.97))

## Something solid that Kit is meant to stand on, or to drop onto.
func _deck(at: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var b := _solid(at, size, mat)
	b.add_to_group("deck")
	return b

func _meant(p: Vector3) -> bool:
	if hero._safe.y < height(hero._safe.x, hero._safe.z) + 1.0:      # down a slope of the bowl on foot
		return true
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .5, p + Vector3.DOWN * 60, 1)
	for i in 4:      # a trunk or a rail may stand on the deck
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return false
		if hit.collider.is_in_group("deck"):
			return true
		q.exclude = q.exclude + [hit.rid]
	return false

## Four legs with braces, from the sand up to the underside of a block.
func _trestle(s: Shape, a: Vector2, b: Vector2, top: float) -> void:
	var c := [Vector3(a.x, top, a.y), Vector3(b.x, top, a.y), Vector3(b.x, top, b.y), Vector3(a.x, top, b.y)]
	for i in 4:
		var foot := func(p: Vector3) -> Vector3: return Vector3(p.x, height(p.x, p.z) - .4, p.z)
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i + 1) % 4]
		var low: Vector3 = foot.call(p)
		_solid((p + low) / 2, Vector3(.4, top - low.y, .4), null, 8)
		s.box((p + low) / 2, Vector3(.4, top - low.y, .4), TIMBER)
		s.tube([p, foot.call(q) + Vector3.UP * .8], .09, DARK, 4)
		s.tube([q, low + Vector3.UP * .8], .09, DARK, 4)

func _mast(s: Shape, foot: Vector3, high: float, r: float) -> void:
	s.lathe(foot, [r, 0, r * .9, high * .5, r * .75, high, 0, high + .3], TIMBER, 10)
	for y: float in [.8, high * .55]:
		s.lathe(foot + Vector3.UP * y, [r + .05, 0, r + .06, .10, r + .04, .2], DARK, 10)
	_solid(foot + Vector3.UP * high / 2, Vector3(r * 1.7, high, r * 1.7), null)

## A hull side that rope-runners have painted: pale boards, a yellow line to run along and arrows. s: +1 faces +z, -1 faces -z.
func _run_wall(s: Shape, mid: Vector3, long: float, face: float) -> void:
	var b := _solid(mid, Vector3(long, 7.0, .4), mats.hull)
	b.add_to_group("wallrun")
	s.box(mid + Vector3(0, .0, .205 * face), Vector3(long - .1, 5.6, .01), Color("#8fa39a"))      # scraped pale
	var z := mid.z + .21 * face
	var y := MID + 2.0
	for i in int(long / .8):
		var x := mid.x - long / 2 + .5 + i * .8
		s.box(Vector3(x, y + sin(i * 1.7) * .05, z), Vector3(.70, .34, .04), YELLOW * (.88 + .12 * sin(i * 2.9)))
		s.box(Vector3(x, y + 1.35 + sin(i * 2.3) * .06, z), Vector3(.72, .9, .015), PALE)
	for i in 3:
		var x := mid.x - long / 2 + long * (.2 + .3 * i)
		for k: float in [-1.0, 1.0]:
			s.box(Vector3(x, y + 1.35 + k * .16, z + .012 * face), Vector3(.62, .17, .03), Color("#c4472f"), Vector3(0, 0, -k * 38.0))

func _rings(s: Shape) -> void:
	const TO := [ROOF, 10.2, 11.3, MID, TOP, TOP, 0.0]       # how high each one leads; the nest is a detour
	var all: Array = RINGS + LAST + [NEST_RING]
	for i in all.size():
		_new_ring(all[i], TO[i])
	# a yellow line runs through the rings: the way can be seen in the air too
	for way: Array in [[POSTS[3] + Vector3.UP * 1.5] + RINGS.slice(1) + [POSTS[6] + Vector3.UP * 1.5], [POSTS[10] + Vector3.UP * 1.5] + LAST + [POSTS[11] + Vector3.UP * 1.5]]:
		for i in way.size() - 1:
			s.rope(way[i], way[i + 1], .35, .03, YELLOW)
	for i: int in [6, 9]:       # and along the decks, from landing to leap
		s.rope(POSTS[i] + Vector3.UP * 1.5, POSTS[i + 1] + Vector3.UP * 1.5, .5, .03, YELLOW)
	# the rope that can be let down lies on a reel until then
	for z: float in [-.45, .45]:
		s.box(REEL + Vector3(0, .45, z), Vector3(.12, .9, .1), TIMBER)
		s.at = Transform3D(Basis(Vector3.RIGHT, PI / 2), REEL + Vector3(0, .75, z * .72 - .03))
		s.lathe(Vector3.ZERO, [.0, 0, .36, 0, .36, .06, 0, .06], PALE, 12)
	s.at = Transform3D(Basis(Vector3.RIGHT, PI / 2), REEL + Vector3(0, .75, -.3))
	s.lathe(Vector3.ZERO, [.24, 0, .27, .1, .27, .5, .24, .6], ROPE, 12)
	s.at = Transform3D.IDENTITY
	_solid(REEL + Vector3.UP * .5, Vector3(.6, 1.0, 1.0), null)

func _let_down() -> void:
	if _dropped.is_empty():
		for p: Vector3 in DROPPED:
			_dropped.append(_new_ring(p, MID))
		_kindle(DROPPED)

func _new_ring(p: Vector3, to: float) -> Node3D:
	var n := _hook_ring(p)
	n.set_meta("to", to)
	_halo[n] = null
	return n

## Lights these rings.
func _kindle(which: Array) -> void:
	for n: Node3D in _halo:
		if n.position in which and _halo[n] == null:
			_halo[n] = _light_at(n)

func _light_at(n: Node3D) -> Node3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.5
	m.mesh = q
	if "halo" not in mats:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(.5, .5)
		g.fill_to = Vector2(1, .5)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color(1, 1, 1, .8), Color(1, 1, 1, 0)])
		mats.halo = _glow(Color("#ffc93c"))
		mats.halo.albedo_texture = g
		mats.halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mats.halo.billboard_keep_scale = true
		mats.halo.disable_fog = true
	m.material_override = mats.halo
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(m)
	return m

## The ring to throw at now: the farthest along the way that the rope reaches. Null without a rope.
func next_ring() -> Node3D:
	if not rope:
		return null
	var best: Node3D
	for n: Node3D in _halo:
		var d := n.position.distance_to(hero.global_position + Vector3.UP)
		if d < Game.stat("hook_range") - .3 and d > 1.8 and hero.global_position.y < n.get_meta("to") - .6:
			best = n
	return best

func _take_hook() -> void:
	rope = true
	hero.body.hook_on_belt(true)
	if _hook_mesh:
		_hook_mesh.queue_free()
		_hook_mesh = null

# ---------- furniture ----------

func _letter(s: Shape, at: Vector3, turn := 14.0) -> void:
	s.box(at, Vector3(.22, .015, .15), PAPER, Vector3(0, turn, 4))

func _furnish(s: Shape) -> void:
	for i in POSTS.size():
		s.at.origin = POSTS[i] if i > 1 else Vector3(POSTS[i].x, height(POSTS[i].x, POSTS[i].z), POSTS[i].z)
		s.tube([Vector3(0, -.3, 0), Vector3(.05, 1.7, 0)], .06, TIMBER, 6)
		s.lathe(Vector3(.04, 1.2, 0), [.10, 0, .13, .05, .13, .22, .10, .27], YELLOW, 8)
		s.cloth(Vector3(.05, 1.6, 0), Vector3(.6, 1.55, .1), Vector3(.6, 1.28, .1), Vector3(.05, 1.3, 0), .03, YELLOW, YELLOW * .94, 4)
	s.at = Transform3D.IDENTITY
	_bell_mesh = _bell_post(BELL)
	_mid_bell = _bell_post(MID_BELL)
	# windows and a door on the lowest ship's cabin
	for z: float in [-24.2, -19.8]:
		s.box(Vector3(-8.96, LOW + 3.6, z), Vector3(.08, .9, .9), DARK)
		s.box(Vector3(-8.93, LOW + 3.6, z), Vector3(.08, .66, .66), Color("#d8c98a"))
	s.box(Vector3(-8.96, LOW + 1.05, -22), Vector3(.08, 2.1, 1.1), DARK)
	s.box(Vector3(-8.90, LOW + 1.05, -22), Vector3(.06, 1.9, .9), TIMBER)
	s.box(Vector3(-8.87, LOW + 1.1, -22), Vector3(.05, .14, 1.3), PALE, Vector3(24, 0, 0))
	# things people had carried on board
	for q: Array in [[_on("low", .45, .6), .9, 12.0], [_on("low", .52, -.5), .7, 40.0], [_on("mid", .55, .6), .9, 20.0], [_on("mid", .62, -.3), .65, 65.0], [_on("third", -.75, -.6), .9, 8.0], [_on("third", -.68, -.75), .6, 50.0], [_on("top", -.72, .7), .8, 30.0], [_on("catch", .5, .5), .9, 25.0]]:
		_trunk(s, q[0], q[1], q[2])
	# a kettle nobody has emptied
	s.lathe(KETTLE, [.10, 0, .19, .05, .19, .18, .10, .27, .04, .30, 0, .32], Color("#8d5b3a"), 12)
	s.tube([KETTLE + Vector3(.15, .12, 0), KETTLE + Vector3(.32, .25, 0)], .025, Color("#8d5b3a"), 6)
	_letter(s, KETTLE + Vector3(0, .34, 0), 30.0)
	# a book on a sea chest
	_trunk(s, BOOK, .6, 15.0)
	s.box(BOOK + Vector3(0, .47, 0), Vector3(.30, .06, .22), Color("#7b2f2a"), Vector3(0, 20, 0))
	_letter(s, BOOK + Vector3(.06, .50, .02), 26.0)
	# Dorrit's camp
	s.lathe(CAMP, [.30, 0, .30, .10, .24, .10, 0, .10], Color("#3a3d3f"), 8)
	s.lathe(CAMP + Vector3.UP * .12, [.16, 0, .24, .06, .25, .24, .22, .26, .20, .20, 0, .20], Color("#55605e"), 12)
	s.box(CAMP + Vector3(-1.5, .05, .1), Vector3(.8, .08, 1.7), Color("#8e4d3c"), Vector3(0, 6, 0))
	s.box(CAMP + Vector3(1.4, .12, .2), Vector3(.62, .22, .5), Color("#5f7f77"), Vector3(0, -10, 0))
	s.cloth(CAMP + Vector3(-2.2, 1.9, -.6), CAMP + Vector3(2.0, 1.9, -.6), CAMP + Vector3(2.0, 1.2, 1.1), CAMP + Vector3(-2.2, 1.2, 1.1), .15, YELLOW * .9, Color("#b5a06b"))
	for x: float in [-2.2, 2.0]:
		s.tube([CAMP + Vector3(x, 0, -.6), CAMP + Vector3(x, 1.95, -.6)], .04, TIMBER, 5)
		s.tube([CAMP + Vector3(x, 0, 1.1), CAMP + Vector3(x, 1.25, 1.1)], .04, TIMBER, 5)
	_solid(CAMP + Vector3.UP * .2, Vector3(.5, .4, .5), null)
	# the cabin on the top ship: a bunk, a table, and what lies on them
	s.box(Vector3(22.0, TOP + .4, -25.2), Vector3(1.4, .5, 2.4), TIMBER)
	s.box(Vector3(22.0, TOP + .68, -25.2), Vector3(1.3, .10, 2.3), Color("#7d8a83"))
	_solid(Vector3(22.0, TOP + .35, -25.2), Vector3(1.4, .7, 2.4), null)
	for p: Vector3 in [GLOVE, TIN]:
		s.box(p + Vector3(0, .74, .1), Vector3(1.1, .07, .8), PALE)
		for x: float in [-.45, .45]:
			s.box(p + Vector3(x, .36, .1), Vector3(.08, .72, .7), TIMBER)
		_solid(p + Vector3(0, .4, .1), Vector3(1.1, .8, .8), null)
	s.box(GLOVE + Vector3(0, .80, 0), Vector3(.12, .035, .15), Color("#9aa1a3"), Vector3(0, 12, 0))
	for i in 4:
		s.box(GLOVE + Vector3(-.045 + i * .032, .80, -.12), Vector3(.026, .03, .10), Color("#9aa1a3"), Vector3(0, 12, 0))
	s.box(GLOVE + Vector3(.09, .80, -.03), Vector3(.03, .03, .09), Color("#9aa1a3"), Vector3(0, -40, 0))
	s.box(TIN + Vector3(0, .86, 0), Vector3(.34, .16, .24), Color("#a33b2e"), Vector3(0, -14, 0))
	s.box(TIN + Vector3(.02, .95, 0), Vector3(.28, .03, .20), PAPER, Vector3(0, -8, 0))
	_letter(s, RAFTER + Vector3(.7, .03, .5))
	# the long rope onward
	s.tube([DOWN + Vector3(0, 0, .6), DOWN + Vector3(0, 1.3, .6)], .08, TIMBER, 6)
	s.rope(DOWN + Vector3(0, 1.15, .6), Vector3(30, 11, 10), 2.0, .035, YELLOW)
	if quiet:
		return
	_hook_mesh = hook_model()
	_hook_mesh.position = HOOK_AT + Vector3(-1.1, 1.35, -.48)
	add_child(_hook_mesh)

## Dorrit's hook.
func hook_model() -> Node3D:
	var h := Shape.new()
	var steel := Color("#8f9a9a")
	h.tube([Vector3(0, 0, .55), Vector3(0, 0, .28)], .035, Color("#6b4527"), 7)
	h.tube([Vector3(0, 0, .28), Vector3(0, 0, .02)], .022, steel, 7)
	for i in 3:
		var a := TAU * i / 3.0 + .5
		var o := Vector3(cos(a), sin(a), 0)
		h.tube([Vector3(0, 0, .04), o * .13 + Vector3(0, 0, -.02), o * .17 + Vector3(0, 0, .12)], .018, steel, 6)
	h.rope(Vector3(0, 0, .55), Vector3(.10, -.75, .60), .12, .022, ROPE)
	return h.done(_still())

func _trunk(s: Shape, at: Vector3, k: float, turn: float) -> void:
	s.at = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	var c := [Color("#7a5a3c"), Color("#5f7f77"), Color("#8e4d3c")][int(turn) % 3] as Color
	s.box(Vector3(0, .36 * k, 0), Vector3(1.1, .72, .7) * k, c)
	for x: float in [-.38, .38]:
		s.box(Vector3(x * k, .37 * k, 0), Vector3(.08, .76, .74) * k, DARK)
	s.box(Vector3(0, .42 * k, .36 * k), Vector3(.14, .16, .04) * k, YELLOW * .8)
	s.at = Transform3D.IDENTITY
	_solid(at + Vector3.UP * .36 * k, Vector3(1.1, .72, .7) * k, null).rotation.y = deg_to_rad(turn)

# ---------- what grows ----------

const GIANTS := [[-20, -14.5, 2.0], [17.5, -17, 1.9], [-28, -40, 2.2], [-9, -45, 2.1], [-27.5, -58, 2.3], [-14, -63.5, 2.2], [2.5, -47.5, 2.3], [28.6, -57.5, 2.4], [12, -70, 2.3], [31.5, -37, 2.5], [17.3, -33, 2.4], [31, -20, 2.3], [10, -39, 2.0]]

# on the sea floor below: what, x, z, turn, size, room to keep free
const LANDMARKS := [["arch0", 0.0, -2.6, 0.0, 1.0, 0.0], ["ribs0", -25, -27, 35.0, 1.25, 5.0], ["ribs0", 22, -9, -60.0, 1.0, 4.5], ["ribs0", 6, -63, 80.0, 1.1, 5.0], ["boulder0", -31, -12, 20.0, 1.3, 3.0], ["boulder1", 31, -28, 80.0, 1.4, 3.0],
	["boulder0", -30, -49, 140.0, 1.5, 3.5], ["boulder1", 33, -48, 10.0, 1.2, 3.0], ["log0", -9, -38, 25.0, 1.0, 2.5], ["log0", 14, -36, -40.0, 1.1, 2.5], ["crates0", -18, -34, 10.0, 1.0, 1.8], ["crates0", 8, -45, 70.0, 1.1, 1.8], ["crates0", 20, -40, 130.0, 1.2, 1.8],
	["stack0", -33, -66, 0.0, 1.0, 4.0], ["stack1", 36, -68, 50.0, 1.0, 4.5], ["scaffold0", 18.6, -22, 0.0, .8, 3.0], ["scaffold0", -9, -51, 0.0, 1.0, 3.0]]

## Kelp as thick as masts: it holds the ships.
func _grow(s: Shape) -> void:
	for q: Array in LANDMARKS:
		landmark(q[0], Vector3(q[1], height(q[1], q[2]) - .15, q[2]), q[3], q[4])
	var stand := []
	for i in GIANTS.size():
		var q: Array = GIANTS[i]
		var foot := Vector3(q[0], height(q[0], q[1]) - .4, q[1])
		var b := _solid(foot + Vector3.UP * 22, Vector3(1.1, 44, 1.1), null, 8)
		b.name = "Giant%d" % i
		stand.append(Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3(1.5, q[2], 1.5)), foot))
		# ropes and stalks round the nearest hulls
		for n: String in SHIPS:
			var c: Vector3 = SHIPS[n][0]
			if Vector2(c.x - q[0], c.z - q[1]).length() < 15.0:
				for u: float in [-.55, .35]:
					for v: float in [-1.0, 1.0]:
						var p := _on(n, u, v, -.5)
						var at := Vector3(q[0], p.y + 5.0, q[1])
						if Vector2(p.x - q[0], p.z - q[1]).length() < 7.5:
							s.rope(p, at, .5, .13, Color("#5b6b35"))
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var area := Rect2(-38, -76, 78, 84)
	_scatter([["stalk0", "blades0"], ["stalk1", "blades1"]], 40, .5, .8, 1.15, 1.0, "stalk", r, area)
	_scatter([["brain0"], ["brain1"], ["stone0"], ["stone1"], ["stone2"]], 34, 1.0, .5, 1.8, .72, "rock", r, area)
	if quiet:
		return
	_many("stalk2", stand)
	_many("blades2", stand)
	var grown := [[], [], []]
	_scatter([["coral0"], ["coral1"], ["coral2"]], 14, .1, .5, 1.3, 1.0, "", r, area)
	_cargo(r)
	for n: String in SHIPS:       # weed and coral along the hulls
		for i in 12:
			var u := r.randf_range(-.95, .7)
			var v := -1.0 if i % 2 else 1.0
			var p := _on(n, u, v, .02)
			var o := (_on(n, u, v) - _on(n, u, 0.0)).normalized()
			var w := r.randf_range(.3, .7)
			var d := r.randf_range(.8, 2.4)
			var a := o.cross(Vector3.UP) * w
			if i % 6:
				s.cloth(p + a + o * .05, p - a + o * .05, p - a * .6 + o * .12 + Vector3.DOWN * d, p + a * .6 + o * .12 + Vector3.DOWN * d, .1, Color("#4c6a34"), Color("#5f7f3c"), 4)
			else:
				var at := p + o * .05 + Vector3.DOWN * r.randf_range(1.0, 2.2)
				grown[i % 9 / 3].append(Transform3D(Basis(Quaternion(Vector3.UP, (o + Vector3.UP * .4).normalized())).scaled(Vector3.ONE * r.randf_range(.4, .8)), at))
	for i in 3:
		_many("coral%d" % i, grown[i])

## Many of one model in one draw call.
func _many(part: String, at: Array) -> void:
	var src := _prop(part)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = src.material_override
	add_child(m)
	src.free()

## What hangs on the ships and off them: slings that hold them up, chains, nets, lamps.
func _cargo(r: RandomNumberGenerator) -> void:
	var s := Shape.new()
	for n: String in SHIPS:
		if n == "low":
			continue
		for u: float in [-.8, .25]:
			var left := _on(n, u, -1.0)
			var right := _on(n, u, 1.0)
			var keel := _on(n, u, 0.0, -SHIPS[n][4] - .1)
			s.tube([left + Vector3.UP * 40, left, left.lerp(keel, .5) + (left - right) * .12 + Vector3.DOWN * .9, keel, right.lerp(keel, .5) + (right - left) * .12 + Vector3.DOWN * .9, right, right + Vector3.UP * 40], .10, ROPE, 5)
	add_child(s.done(_still()))
	if not _has("chain0"):
		return
	var sets := {}
	for q: Array in [["chain0", _on("mid", .9, 0, -.6), 0.0], ["chain0", _on("top", .92, 0, -.6), 0.0], ["chain0", _on("catch", .92, 0, -.6), 0.0], ["chain0", _on("low", .97, 0, 0), 0.0],
			["net0", _on("low", .5, 1.0, -2.9), 0.0], ["net0", _on("mid", -.1, -1.02, -2.9), 0.0], ["net0", _on("top", .1, -1.02, -2.9), 90.0], ["net0", _on("third", .1, -1.02, -2.9), 180.0],
			["lantern0", Vector3(-9.2, ROOF + 2.2, -25.0), 0.0], ["lantern0", STAGES[0] + Vector3(0, 3.4, 0), 40.0], ["lantern0", STAGES[1] + Vector3(0, 3.4, 0), 80.0]]:
		sets.get_or_add(q[0], []).append(Transform3D(Basis(Vector3.UP, deg_to_rad(q[2] + r.randf_range(-4, 4))), q[1]))
		if q[0] == "lantern0":
			var glow := Node3D.new()
			glow.position = q[1] + Vector3.DOWN * .45
			add_child(glow)
			_light_at(glow).scale = Vector3.ONE * .7
	for n: String in sets:
		_many(n, sets[n])

func _free_spot(x: float, z: float, gap: float) -> bool:
	if LANDMARKS.any(func(q): return Vector2(x - q[1], z - q[2]).length() < q[5] + gap):
		return false
	if z > -13.0 and absf(x) < 5.0 + gap or Vector2(x - BELL.x, z - BELL.z).length() < 3.0 + gap:
		return false
	return not Rect2(-17, -28, 34, 12).grow(gap).has_point(Vector2(x, z)) and not Rect2(-1.5, -36, 3, 10).grow(gap).has_point(Vector2(x, z))

func _far_ships() -> void:
	_wreck(Vector3(-44, 30, -78), Vector3(10, 40, 16), 1.6)
	_wreck(Vector3(-30, 47, -40), Vector3(-8, -25, -14), 1.5)
	_wreck(Vector3(46, 40, -72), Vector3(6, 120, 12), 1.7)
	_wreck(Vector3(2, 52, -86), Vector3(16, 10, -9), 1.6)

# ---------- the lighthouse that walks ----------

## Seen from the lookout only. Its colours are already those of the haze, so the fog leaves it alone.
func _walking_light() -> void:
	var s := Shape.new()
	var stone := Color("#b4d2c4")
	var dark := Color("#6fa39c")
	s.lathe(Vector3.ZERO, [4.4, 0, 3.7, 8, 3.2, 18, 3.0, 25, 4.0, 25.4, 4.0, 26.4, .5, 26.4, .5, 30.4, 3.2, 30.4, 0, 33.5], stone, 14, dark)
	s.lathe(Vector3(0, -3.5, 0), [0, 0, 8.0, 1.0, 9.0, 3.0, 6.0, 5.0, 0, 5.6], dark, 12)
	_light = Node3D.new()
	_light.scale = Vector3.ONE * 1.35
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	m.roughness = 1.0
	_light.add_child(s.done(m))
	for i in 6:
		var leg := Shape.new()
		var k := 1.0 if i % 2 else -1.0
		var x := -5.0 + (i / 2) * 5.0
		leg.tube([Vector3.ZERO, Vector3(x * .5, 3.5, k * 7.0), Vector3(x * .9, -9.0, k * 12.0)], 1.0, dark, 6)
		var l := leg.done(m)
		l.position = Vector3(x, -1.0, k * 5.0)
		l.name = "Leg%d" % i
		_light.add_child(l)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .8
	c.bottom_radius = 9.0
	c.height = 70.0
	c.cap_top = false
	c.cap_bottom = false
	beam.mesh = c
	var g := StandardMaterial3D.new()
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.disable_fog = true
	g.albedo_color = Color(1, .93, .62, .09)
	beam.material_override = g
	beam.position = Vector3(35, 28, 0)
	beam.rotation.z = PI / 2
	var turn := Node3D.new()
	turn.name = "Beam"
	turn.add_child(beam)
	_light.add_child(turn)
	var lamp := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 2.2
	ball.height = 3.6
	lamp.mesh = ball
	var glow := g.duplicate()
	glow.albedo_color = Color(1, .95, .7, 1)
	lamp.material_override = glow
	lamp.position.y = 28.2
	_light.add_child(lamp)
	for n: GeometryInstance3D in _light.find_children("*", "GeometryInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(dt: float) -> void:
	super(dt)
	if quiet:
		return
	_mid_bell.rotation.z = _bell_mesh.rotation.z
	_light.visible = hero.global_position.y > TOP - 1.0
	if get_tree().paused:
		return
	var next := next_ring()
	for n: Node3D in _halo:
		if n == next and _halo[n] == null:
			_halo[n] = _light_at(n)
		if _halo[n]:
			_halo[n].scale = Vector3.ONE * (2.2 + .45 * sin(_light_t * 6.0) if n == next else .8)
	_light_t += dt
	var w := _light_t * 1.5
	_light.position = Vector3(-6 - 26 * sin(_light_t * .035), 19.0 + .7 * absf(sin(w)), -116)
	_light.rotation = Vector3(0, .3, .035 * sin(w))
	_light.get_node("Beam").rotation.y = _light_t * .5
	for i in 6:
		_light.get_node("Leg%d" % i).rotation.z = .22 * sin(w + (PI if i in [0, 3, 4] else 0.0))

# ---------- what happens ----------

func groups() -> int:
	return GROUPS.size()

func far(i: int) -> float:
	return hero.global_position.distance_to(GROUPS[i][0])

func wake(i: int) -> Array:
	rank = 2 if GROUPS[i][0].y > TOP - 1.0 else 1      # the oldest hands have the topmost ship
	return GROUPS[i][1]

func behind(i: int) -> Vector3:
	return BACK[i] + Vector3.UP * .1 if BACK[i].y >= _check.y - 1.0 else _check     # never back down

func near_bell() -> bool:
	return _by(BELL, 2.3) or _by(MID_BELL, 2.3)

func _near_foe() -> bool:
	return enemy_near(hero.global_position, 14.0)

func use(_who: Kit) -> bool:
	if speech:
		_go_on()
		return false
	if not rope and _by(HOOK_AT, 2.0):
		_take_hook()
		Game.story.hook = true
		Game.store()
		sound("grab", HOOK_AT)
		add_child(Gifts.Hook.new())
		_tell(HOOK)
		return true
	if _by(REEL) and _dropped:
		hero.place(Vector3(0, LOW + .1, -24.0))
		_blink()
		sound("throw", hero.global_position, .7)
		return true
	if _by(REEL) and _dropped.is_empty():
		_let_down()
		Game.story.wreck_rope = true
		Game.store()
		sound("throw", REEL, .7)
		sound("catch", REEL + Vector3.DOWN * 6, .7)
		return true
	for q: Array in [[KETTLE, "letter2", LETTER2], [BOOK, "letter3", LETTER3], [GLOVE, "glove", GREY], [TIN, "log", LOG], [RAFTER, "letter6", LETTER6]]:
		if _by(q[0]):
			Game.story[q[1]] = true
			Game.store()
			_tell(q[2], q[1] == "log")
			return true
	if _by(CAMP) and not _near_foe():
		_rest()
		_check = CAMP + Vector3(0, .1, 1.6)
		if not Game.story.get("camp", false):
			Game.story.camp = true
			_tell(REST)
		Game.store()
		return true
	if near_bell() and _bell_t > 1.5:
		_bell_t = 0.0
		var high := _by(MID_BELL, 2.3)
		var flag := "wreck_mid" if high else "wreck_low"
		if not Game.story.get(flag, false):
			Game.story[flag] = true
			_tell(WHY2 if high else WHY)
		_kindle(LAST + [NEST_RING] if high else RINGS)
		ring_bell((MID_BELL if high else BELL) + Vector3.UP * 2.0)
		var here := (MID_BELL if high else BELL) + Vector3(-1.2, .1, .7)
		if here.y > _check.y - 1.0:
			_check = here
		get_tree().create_timer(1.3, false).timeout.connect(func():
			hero.call_.target = hero.call_.next()
			hero.call_._answer())
		return true
	if _by(DOWN) and Game.story.get("view", false):
		_gone = true
		Game.go("kelpstand")
		return true
	return false

func place() -> String:
	return "The Hanging Wrecks"

func goal() -> String:
	var y := hero.global_position.y
	if not Game.story.get("wreck_low", false) and y < LOW - .5:
		return "Ring Dorrit's bell to wake the way up"
	if not rope:
		return "Look for Dorrit on the lowest ship"
	if not Game.story.get("view", false):
		if y < ROOF - 1.0:
			return "Throw the rope at the ring over the cabin" if y > LOW - .5 else "Back aboard, up the plank"
		if y < MID - 1.0:
			return "From ring to ring, along the yellow line"
		if y < THIRD - 1.0:
			return "Run along the painted walls" if Game.story.get("wreck_mid", false) or hero.global_position.x > 1.0 else "Follow the rope to the second bell"
		return "Two last rings to the topmost ship" if y < TOP - 1.0 else "Look out from the cabin's roof"
	return "Down the long rope, onward" if y > TOP - 1.0 else "Up again, and down the long rope"

func prompt() -> String:
	var p := hero.global_position
	if fall_prompt():
		return fall_prompt()
	if speech:
		return "E   Go on"
	if not rope and _by(HOOK_AT, 2.0):
		return "E   Pull the hook out of the mast"
	if _by(REEL) and _dropped.is_empty():
		return "E   Let the rope down: a short way back up"
	if _by(REEL):
		return "E   Down the rope to the lowest ship"
	for q: Array in [[KETTLE, "Read the letter in the kettle"], [BOOK, "Read the bookmark"], [GLOVE, "Look at the glove"], [TIN, "Read Dorrit's log"], [RAFTER, "Read the letter"]]:
		if _by(q[0]):
			return "E   " + q[1]
	if _by(CAMP) and not _near_foe():
		return "E   Rest at Dorrit's camp"
	if _by(DOWN) and Game.story.get("view", false):
		return "E   Down the long rope"
	if absf(p.y - MID) < .4 and absf(p.z + 55.5) < 2.4 and (p.x > -2.5 and p.x < 1.0 or p.x > 7.0 and p.x < 14.0):
		return "Space at the painted wall, keep running" + ("" if p.x < 5.0 else "; Space again leaps off")
	if near_bell():
		return bell_prompt()
	var ring := next_ring()
	if ring and hud._learned.get("hook", 0) < 5 and hero.state == "move":      # the first throws are told step by step
		return "F   Throw the rope" if hero.hook.find() == ring else "Mouse   Look up at the shining ring, then F"
	return ""

## The line of the current: over the decks, and in the air from ring to stage to ring.
func stream() -> Array:
	var r: Array = [START, Vector3(-2.2, .3, -6), Vector3(-4, .3, -9.8), Vector3(-4, LOW, -17.6), Vector3(1.6, LOW, -20.4)]
	if rope:
		r += [RINGS[0], Vector3(-12.5, ROOF, -23.5), RINGS[1], STAGES[0], RINGS[2], STAGES[1], RINGS[3], Vector3(-17.5, MID, -54), Vector3(-3, MID, -54.6), Vector3(.5, MID, -56.6), Vector3(9, MID, -56.2), Vector3(13.5, MID, -54.4),
			Vector3(22.8, THIRD, -55), Vector3(22.6, THIRD, -59.6)] + LAST + [Vector3(24, TOP, -38), Vector3(26, TOP, -29), Vector3(25.8, LOOKOUT, -25)]
	return r

func route() -> Array:
	var r: Array = POSTS.slice(0, 3) + [HOOK_AT] if not rope else POSTS.duplicate()
	if not Game.story.get("wreck_low", false):
		r.insert(1, BELL)
	return r

func _physics_process(_dt: float) -> void:
	_watch()
	var p := hero.global_position
	if p.y > LOOKOUT - .3 and p.y < NEST - 1.0 and hero.is_on_floor() and not Game.story.get("view", false):
		Game.story.view = true
		Game.store()
		_tell(VIEW)
	if not _gone and p.z > HOME_AT:
		_gone = true
		Game.go("forest", "far")
