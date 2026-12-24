extends Wild
## The muster basin: outer harbour of the drowned town, dry now and grown over by the Kelpstand. The bell still calls the
## watch to the ring between the ribs of a ship; whoever beats them sends them off watch. West the wrecked jetty (a climbing
## course with the watch's broth and book at its end), east the pool. What Kit can touch is built by _course() and
## _solids(), the rest by _dress().

const WATER := -.35
const POOL := Rect2(18, -19, 26, 27)   # x, z, width, depth of the area where water can stand
const START := Vector3(0, 0, 12)
const BELL := Vector3(3.2, 0, 4)
const HOME := Vector3(-3.2, 0, 14.5)   # signpost back to the wrecks
const WAVES := [["oilskin"], ["oilskin", "oilskin"], ["oilskin", "urchin"], ["doorman"], ["kiteray", "kiteray"], ["oilskin", "oilskin", "urchin"], ["doorman", "kiteray"], ["doorman", "oilskin", "urchin", "kiteray"]]
const RING := Vector3(0, 0, -14)
const WIDE := 14.6                     # the ring's edge, marked by bollards
const WATCH := [-.16, .16, -.46, .46]  # where the next watch waits outside the north gate, in radians from it
const KETTLE := Vector3(-27.3, 6, -14.2)
const BOOK := Vector3(-24.7, 6, -14.3)
const CRANE := Vector3(-29.7, 0, -16)
const TIP := Vector3(-6.75, 16.4, -7.4)     # end of the crane's boom, over the way of the rope
const SIGNAL := Vector3(20, 0, 16.9)        # the signal mast that takes up the crane's hawser
const RINGS := [[Vector3(-19, 12.2, -12), 3.7], [Vector3(-11, 13.0, -9), 3.0], [Vector3(-3, 12.0, -4), 3.5], [Vector3(8, 9.5, 6), 4.2]]
# ribs of the ship around the ring: right (1) or left (-1), z, how much of it is left
const RIBS := [[1, -27, .9], [1, -23, 1.0], [1, -19, 1.0], [1, -9, .55], [1, -5, 1.0], [1, -1, .7], [-1, -27, .6], [-1, -23, 1.0], [-1, -19, .8], [-1, -9, 1.0], [-1, -5, .75]]
# harbour houses: middle, turn, width, height to the eaves, depth
const HOUSES := [[Vector3(-27, 0, -42), 8.0, 11.0, 6.5, 7.0], [Vector3(27, 0, -40), -14.0, 9.0, 8.0, 7.0], [Vector3(-56, 0, -26), 80.0, 12.0, 6.0, 7.0], [Vector3(-55, 0, 8), 97.0, 9.0, 8.5, 7.0],
	[Vector3(-24, 0, 34), 172.0, 12.0, 6.0, 7.0], [Vector3(14, 0, 34), 187.0, 10.0, 7.5, 7.0], [Vector3(51, 0, 16), -100.0, 10.0, 6.5, 7.0], [Vector3(51, 0, -28), -78.0, 9.0, 8.0, 6.0]]
const JETTY := [BELL, Vector3(-12, 0, 2), Vector3(-21, 2.6, 2), Vector3(-27, 6, 1), Vector3(-35, 6, 1), Vector3(-35, 6, -13), Vector3(-26, 6, -13)]     # up to the broth
const WAYS := [[Vector3(-3, 0, 25.4), Vector3(0, 0, 13)], [Vector3(0, 0, 12), Vector3(1.6, 0, 4)], [Vector3(1.4, 0, 3), Vector3(0, 0, -.2)], [Vector3(-.6, 0, 2.4), Vector3(-11.4, 0, 2)], [Vector3(4.4, 0, 2.2), Vector3(18.2, 0, -4)]]
const LOW := [Rect2(-23, -.5, 11, 5), Rect2(-30.5, 9.2, 7, 4.1), Rect2(-5.5, 26, 5, 4), Rect2(8.5, 11, 11.6, 4)]     # solid work standing on the sand
const PLATE := [
	["A brass plate under the bell", "'Outer basin. Ring, and the watch turns out.' Somebody has kept it polished with a sleeve."],
	["Kit", "They still come. Three hundred and twelve years, and nobody ever rang them off."],
	["Kit", "Beaten fairly, they lie down. So: I ring, they come, and then they can go home."]]
const RELIEVED := [["The watch", "The bones lie down slowly, one after another, like people at the end of a long shift."], ["Kit", "Off watch, all of you. Mind the step."]]
const ROLL := [
	["The muster book", "'Night watch, outer basin. All present. The sea is standing up. We have no instruction for this.'"],
	["The muster book", "'Cook has left broth on the jetty for whoever relieves us. We are to stay until the bell goes.'"],
	["The muster book", "Every line after that is a tick, in a dozen hands. The last ticks are only scratches."]]

var wave := 0
var kettle := true           # the watch's broth is warm; again after every fight won
var _watchers: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _flame: StandardMaterial3D
var _floor := Shape.new()
var _halo: StandardMaterial3D
var _lit := .3               # how bright the lamps burn
var _fish: MultiMesh
var _wide := 0.0             # how far the fish keep away
var _clock := 0.0
var _raft: Node3D            # the platform on the cable

func _ready() -> void:
	id = "kelpstand"
	materials()
	_ground(Vector2(-4, -6), 150)
	for m in find_children("*", "MeshInstance3D", false, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # flat: 45,000 triangles for no shadow
	rank = 1
	done = [false]              # one group: whoever the bell has called
	_walls()
	_course()
	_pool()
	_solids()
	_grow()
	if not quiet:
		_sky()
		_held_sea(0.0, TAU)
		_scenery()
	navigate(self)
	_muster()
	populate(BELL + Vector3(0, .1, 1.4) if Game.arrive == "bell" else START, PI)

# ---------- ground ----------

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 1.6 + .25
	# flat where people fight, climb and land
	h *= smoothstep(15.0, 26.0, Vector2(x, z + 14).length()) * smoothstep(6.0, 12.0, Vector2(x, z - 10).length())
	h *= 1.0 - smoothstep(0.0, 1.0, clampf((4.0 - absf(z + 4.0) + 17.0) / 6.0, 0, 1)) * smoothstep(0.0, 1.0, clampf((26.0 - absf(x + 34.0)) / 6.0, 0, 1))
	var far := maxf(absf(x + 4.0) - 54.0, absf(z + 6.0) - 42.0)
	h += smoothstep(0.0, 16.0, far) * 7.0
	# the pool: a gentle shore on the west side, steep on the others
	var u := smoothstep(20.0, 28.0, x) * smoothstep(44.0, 41.5, x) * smoothstep(-19.0, -16.0, z) * smoothstep(8.0, 5.0, z)
	var rim := smoothstep(16.0, 19.0, x) * smoothstep(47.0, 44.0, x) * smoothstep(-22.0, -19.0, z) * smoothstep(11.0, 8.0, z)
	return lerpf(h, 0.0, rim) - u * 5.6

func _walls() -> void:
	for w: Array in [[Vector3(56, 0, -6), Vector3(1, 60, 110)], [Vector3(-64, 0, -6), Vector3(1, 60, 110)], [Vector3(-4, 0, 42), Vector3(130, 60, 1)], [Vector3(-4, 0, -54), Vector3(130, 60, 1)]]:
		_solid(w[0], w[1], null, 9)

## A wooden block standing on the ground, given by its top.
func _deck(x: float, z: float, w: float, d: float, top: float, thick := -1.0) -> StaticBody3D:
	var h := top + .6 if thick < 0.0 else thick
	return _solid(Vector3(x, top - h / 2, z), Vector3(w, h, d), mats.wood)

func _ramp(at: Vector3, size: Vector3, tilt: float, turn := 0.0) -> void:
	var b := _solid(at, size, mats.wood)
	b.rotation = Vector3(0, deg_to_rad(turn), deg_to_rad(tilt))

func _mover(a: Vector3, b: Vector3, size: Vector3, period: float) -> Node3D:
	var m: AnimatableBody3D = load("res://scripts/mover.gd").new()
	m.a = a
	m.b = b
	m.period = period
	_box(m, size, mats.wood)
	add_child(m)
	return m

## A round post that is solid.
func _post(foot: Vector3, high: float, r: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1 if r > .2 else 8     # the view passes thin ones
	b.position = foot + Vector3.UP * high / 2
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = high
	c.shape = s
	b.add_child(c)
	add_child(b)

func _course() -> void:
	# steps you jump, a ledge you hang from, then a second storey
	_deck(-16, 2, 4, 4, 1.2)
	_deck(-21, 2, 4, 5, 2.6)
	_deck(-27, 1, 5, 7, 6.0, .5)       # 3.4 above the last: ledge grab
	_ramp(Vector3(-13.0, .52, 2), Vector3(3.2, .25, 2.4), 24)
	# a low tunnel to roll through
	_deck(-27, 9.5, 7, .6, 2.4)
	_deck(-27, 13.0, 7, .6, 2.4)
	_solid(Vector3(-27, 1.85, 11.25), Vector3(7, 1.5, 3.0), mats.wood)
	# across: a jump, a moving platform and a dash gap
	_deck(-35, 1, 4, 4, 6.0, .5)
	_raft = _mover(Vector3(-40, 5.75, -1), Vector3(-40, 5.75, -11), Vector3(3.2, .5, 3.2), 7.0)
	_deck(-35, -13, 5, 4, 6.0, .5)
	_deck(-26, -13, 4, 4, 6.0, .5)
	for q: Array in RINGS:             # back above the ring, under the crane and its hawser
		_hook_ring(q[0], q[1])
	_deck(-3, 28, 5, 4, .7)
	# uneven ground for the feet
	for i in 5:
		_deck(9.0 + i * .9, 13, .9, 4, .17 * (i + 1))
	_deck(15.4, 13, 3, 4, .85)
	_ramp(Vector3(18.35, .36, 13), Vector3(3.4, .25, 3), -16)

func _pool() -> void:
	_deck(43.5, -5, 4, 9, WATER + 1.0, 1.0)       # a jetty: climb out here
	_deck(33, -18.6, 8, 2.6, WATER + .75, 1.0)
	_solid(Vector3(34, WATER - 2.6, -6), Vector3(1.2, .8, 9), mats.wood)  # a sunken beam to swim under
	if quiet:
		return
	var w := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = POOL.size
	p.subdivide_width = 26
	p.subdivide_depth = 27
	w.mesh = p
	w.position = Vector3(POOL.get_center().x, WATER, POOL.get_center().y)
	w.material_override = mats.water
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)

## Height of the water surface above this spot, or far below everything if there is none.
func water_at(p: Vector3) -> float:
	return WATER if POOL.has_point(Vector2(p.x, p.z)) else -1000.0

# ---------- look ----------

## The ways and the ring are trodden, the rest is green.
func bare(x: float, z: float) -> float:
	var d := Vector2(x, z + 14).length() - 15.5
	for w: Array in WAYS:
		d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(w[0].x, w[0].z), Vector2(w[1].x, w[1].z)).distance_to(Vector2(x, z)) - 1.3)
	return 1.0 - smoothstep(0.0, 4.0, d)

func _free_spot(x: float, z: float, gap: float) -> bool:
	if gap < 0.0:      # undergrowth comes right up to the ways and under the jetty
		return bare(x, z) < .8 and not POOL.grow(-2.0).has_point(Vector2(x, z)) and not LOW.any(func(q): return q.has_point(Vector2(x, z)))
	if absf(z - 2.0) < 1.8 + gap and absf(x) < 14.0 or HOUSES.any(func(h): return Vector2(x - h[0].x, z - h[0].z).length() < h[2] * .6 + gap):
		return false
	for m: Vector3 in [CRANE, SIGNAL, Vector3(-3, 0, 28)]:
		if Vector2(x - m.x, z - m.z).length() < 3.0 + gap:
			return false
	return Vector2(x, z + 14).length() > 18.5 + gap and Vector2(x, z - 9).length() > 7.0 + gap and not POOL.grow(gap + 1.0).has_point(Vector2(x, z)) \
		and not Rect2(-44, -17, 34, 33).grow(gap).has_point(Vector2(x, z)) and not Rect2(7, 10, 14, 6).grow(gap).has_point(Vector2(x, z))

const TIMBER := Color("#6d6250")
const DARK := Color("#4a4338")
const PALE := Color("#a8997c")
const ROPE := Color("#a58a55")
const IRON := Color("#3d4a4b")
const STONE := Color("#7d948c")
const YELLOW := Color("#e2b52c")

## A place on a circle round the ring; 0 is the side of the bell, PI the north gate.
static func _polar(a: float, r: float) -> Vector3:
	return RING + Vector3(sin(a) * r, 0, cos(a) * r)

## Bollards round the ring, with a gate on each of the four sides.
func _bollard(i: int) -> Vector3:
	return _polar((i + .5) * TAU / 16.0, WIDE)

## Legs of a deck: [x, z, half width, half depth, top]
const TRESTLES := [[-27.0, 1.0, 2.2, 3.2, 5.5], [-35.0, 1.0, 1.7, 1.7, 5.5], [-35.0, -13.0, 2.2, 1.7, 5.5], [-26.0, -13.0, 1.7, 1.7, 5.5], [43.5, -5.0, 1.8, 4.2, WATER], [33.0, -18.6, 3.7, 1.1, WATER - .25]]
const GANTRY := [Vector3(-40, 0, 3.6), Vector3(-40, 0, -15.6)]     # masts of the cable the moving platform hangs from

func _legs(q: Array) -> Array:
	var feet: Array = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x: float = q[0] + sx * q[2]
			var z: float = q[1] + sz * q[3]
			feet.append(Vector3(x, height(x, z) - .3, z))
	return feet

func _solids() -> void:
	for q: Array in TRESTLES:
		for f: Vector3 in _legs(q).filter(func(l): return l.y < q[4]):
			_post(f, q[4] - f.y, .16)
	for m: Vector3 in GANTRY:
		_post(m, 9.6, .24)
	_post(CRANE, 19.0, .4)
	_post(SIGNAL, 14.5, .3)
	for i in 16:
		_post(_bollard(i), .9, .19)
	for q: Array in RIBS:
		_post(Vector3(q[0] * 16.6, -.3, q[1]), 4.0, .3)
	for h: Array in HOUSES:         # mostly below the sand, so that nobody hangs from the eaves
		_solid(h[0] + Vector3.UP * (h[3] - 8.0), Vector3(h[2], 16.0, h[4]), null).rotation.y = deg_to_rad(h[1])
	_solid(Vector3(0, 4, -43.5), Vector3(28, 16, 7), null)
	for q: Array in [["arch0", Vector3(-42, 0, 22), 40.0], ["ribs0", Vector3(33, 0, 16), 25.0], ["boulder0", Vector3(24, 0, -27), 0.0], ["boulder1", Vector3(-38, 0, -30), 60.0], ["log0", Vector3(14.5, .2, 8.0), 70.0]]:
		landmark(q[0], q[1] + Vector3.UP * height(q[1].x, q[1].z), q[2])
	_solid(Vector3(-13.6, .7, 5.6), Vector3(1.8, 1.4, 1.2), null).rotation.y = deg_to_rad(20.0)     # the crates by the jetty

func _grow() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for area: Rect2 in [Rect2(-62, -52, 58, 46), Rect2(-4, -52, 58, 46), Rect2(-62, -6, 58, 46), Rect2(-4, -6, 58, 46)]:     # in quarters, so that what is behind the view costs nothing
		_scatter([["stalk0", "blades0"], ["stalk1", "blades1"], ["stalk2", "blades2"], ["stalk2", "blades2"]], 17, 1.0, .85, 1.25, 1.0, "stalk", r, area)
	_scatter([["brain0"], ["brain1"], ["stone0"], ["stone1"]], 56, 1.2, .5, 2.0, .72, "rock", r, Rect2(-62, -52, 116, 92))
	dress(Rect2(-50, -44, 96, 78), .6)
	backdrop(Rect2(-62, -52, 118, 94), -2.0, Vector2.ZERO)

## One model of the kit, if it is there.
func _put(n: String, at: Vector3, turn := 0.0, k := 1.0) -> void:
	if not _has(n):
		return
	var m := _prop(n)
	m.position = at
	m.rotation.y = deg_to_rad(turn)
	m.scale = Vector3.ONE * k
	add_child(m)

func _scenery() -> void:
	_bell_mesh = _bell_post(BELL)
	_flame = StandardMaterial3D.new()
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo = _glow(Color("#ffc66e"))
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(.5, .5)
	g.fill_to = Vector2(1, .5)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(1, 1, 1, .8), Color(1, 1, 1, 0)])
	_halo.albedo_texture = g
	var s := Shape.new()
	_dress_ring(s)
	_dress_jetty(s)
	_dress_crane(s)
	_dress_ways(_floor)
	for h: Array in HOUSES:
		_house(s, h)
	s.at = Transform3D.IDENTITY
	add_child(s.done(_still()))
	var low := _floor.done(_still())      # what lies flat throws no shadow worth its price
	low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(low)
	_wreck(Vector3(-1, -1.0, -43.5), Vector3(3, 176, 7), 2.3)      # the ship that never cast off: north, where the watch comes from
	for q: Array in [["crates0", Vector3(-13.6, 0, 5.6), 20.0, 1.0], ["crates0", Vector3(39.5, .6, -18.6), 70.0, .9], ["anemone0", Vector3(19.5, 0, -12), 0.0, 1.4], ["anemone0", Vector3(18.6, 0, -3), 0.0, 1.0], ["tube0", Vector3(18.8, 0, -13.2), 0.0, 1.0], ["fan0", Vector3(30, .1, 10), 0.0, 1.2], ["fan1", Vector3(40, .1, 10.4), 30.0, 1.0], ["net0", Vector3(43.5, .7, -.5), 0.0, 1.0]]:
		_put(q[0], q[1], q[2], q[3])
	for i in 9:                     # the pool's shore
		var a := lerpf(-.5, .9, i / 8.0)
		_put("grass%d" % (i % 3), Vector3(18.2 - .6 * absf(a), 0, -6 + a * 16), i * 70.0, 1.5)
	_school()
	_motes()

## The ring: a floor of trodden sand with a star of shells, stones round it, chains, lamps, and the ship's ribs behind.
func _dress_ring(s: Shape) -> void:
	for i in 44:
		var a := TAU * i / 44.0
		_floor.box(_polar(a, WIDE - .2 + .12 * sin(i * 5.0)) + Vector3.UP * .0, Vector3(1.85, .11, .8), STONE * (.8 + .2 * sin(i * 2.7)), Vector3(0, rad_to_deg(a), 0))
	# the old quay floor shows through: rings of slate, more gone towards the middle, and a compass inlaid in pale stone
	for j in 5:
		var r := 13.2 - j * 1.55
		var n := roundi(TAU * r / 1.75)
		for i in n:
			if noise.get_noise_2d(i * 31.0 + j * 7.0, j * 90.0) > .16 - j * .10:
				continue
			var a := TAU * (i + .5 * (j % 2)) / n
			_floor.box(_polar(a, r) + Vector3.DOWN * .025, Vector3(TAU * r / n - .08, .08, 1.45), Color("#8f8b6c").lerp(Color("#6f8278"), .5 + .5 * sin(i * 5.3 + j)), Vector3(1.2 * sin(i * 9.0), rad_to_deg(a), 1.2 * sin(i * 4.0)))
	for i in 8:
		var a := TAU * i / 8.0
		var tip := _polar(a, 9.2 if i % 2 == 0 else 5.6) + Vector3.UP * .035
		for k: float in [-1.0, 1.0]:
			var side := _polar(a + k * PI / 8.0, 2.3) + Vector3.UP * .035
			_floor.quad(RING + Vector3.UP * .035, side, tip, tip, [Vector3.UP], Color("#ddd0a6") if k > 0.0 else Color("#94997c"))
	for i in 16:
		var b := _bollard(i)
		s.lathe(b, [.26, -.1, .19, .08, .17, .62, .27, .70, .27, .84, 0, .92], IRON, 10)
		if i % 4 != 3:              # no chain across a gate
			_chain(_floor, b + Vector3.UP * .66, _bollard((i + 1) % 16) + Vector3.UP * .66, .34)
		if i % 4 in [0, 3]:         # a lamp on either side of each gate
			var out := (b - RING).normalized()
			var foot := b + out * .7
			s.tube([foot + Vector3.DOWN * .3, foot + Vector3.UP * 3.3, foot + Vector3.UP * 3.6 - out * .5], .07, DARK, 6)
			_lamp(foot + Vector3.UP * 3.5 - out * .55)
	for q: Array in RIBS:
		_rib(s, q[0], q[1], q[2])
	for side: float in [-1.0, 1.0]:      # what is left of the planking holds the ribs together
		for z: Array in [[-27.6, -18.4], [-9.6, -4.4]]:
			for y: float in [1.5, 2.1, 4.4]:
				s.box(Vector3(side * (17.15 + .1 * sin(y * 4.0)), y, (z[0] + z[1]) / 2), Vector3(.12, .46, z[1] - z[0] - y * .3), Color("#54706a"), Vector3(0, 0, side * 3.0))
	for x: float in [-7.0, 7.0]:
		var l := OmniLight3D.new()
		l.position = RING + Vector3(x, 4.5, 0)
		l.light_color = Color("#ffc27a")
		l.omni_range = 15.0
		add_child(l)
		_lights.append(l)

func _rib(s: Shape, side: float, z: float, left: float) -> void:
	var p := [Vector3(16.3, -.4, 0), Vector3(17.0, 1.6, 0), Vector3(17.1, 3.6, 0), Vector3(16.5, 5.6, .1), Vector3(15.3, 7.4, .2), Vector3(13.4, 8.8, .3)]
	var n := maxi(3, roundi(p.size() * left))
	for i in n - 1:
		var a: Vector3 = p[i]
		var b: Vector3 = p[i + 1]
		s.tube([Vector3(a.x * side, a.y, z + a.z), Vector3(b.x * side, b.y, z + b.z)], .34 - .035 * i, TIMBER.lerp(Color("#4f6b5c"), .5), 6)

## Links in turn upright and flat.
func _chain(s: Shape, a: Vector3, b: Vector3, sag: float) -> void:
	var n := roundi(a.distance_to(b) / .34)
	var d := b - a
	for i in n:
		var u := (i + .5) / n
		s.box(a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u), Vector3(.05, .17, .36) if i % 2 else Vector3(.17, .05, .36), IRON, Vector3(rad_to_deg(sag * 4.0 * (1.0 - 2.0 * u) / d.length()), rad_to_deg(atan2(d.x, d.z)), 0))

## A lamp that swings from its hook.
func _lamp(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.scale = Vector3.ONE * 1.3
	var s := Shape.new()
	s.tube([Vector3.ZERO, Vector3(0, -.22, 0)], .02, IRON, 4)
	s.lathe(Vector3(0, -.34, 0), [.17, 0, .05, .12, 0, .13], IRON, 6)
	s.lathe(Vector3(0, -.72, 0), [.0, 0, .15, 0, .15, .05, 0, .05], IRON, 6)
	var g := Shape.new()
	g.lathe(Vector3(0, -.68, 0), [.10, 0, .13, .17, .10, .34], Color.WHITE, 6)
	n.add_child(s.done(_still()))
	n.add_child(g.done(_flame))
	for m: GeometryInstance3D in n.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_lamps.append(n)
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.4
	halo.mesh = q
	halo.material_override = _halo
	halo.position.y = -.5
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(halo)

## The wrecked jetty: every deck on its own legs, braced; the platform on a cable between two masts.
func _dress_jetty(s: Shape) -> void:
	for q: Array in TRESTLES:
		var f := _legs(q)
		var top: float = q[4]
		for a: Vector3 in f.filter(func(l): return l.y < top):
			s.tube([a, Vector3(a.x, top, a.z)], .17, TIMBER, 7)
			s.lathe(Vector3(a.x, a.y + .3, a.z), [.24, 0, .25, .5, .18, .9], Color("#55685a"), 7)      # barnacles up to the old tide line
		for e: Array in [[0, 1], [2, 3], [0, 2], [1, 3]]:
			var a: Vector3 = f[e[0]]
			var b: Vector3 = f[e[1]]
			s.tube([Vector3(a.x, top - .25, a.z), Vector3(b.x, top - .25, b.z)], .10, DARK, 5)
			if top > 3.0:
				s.tube([Vector3(a.x, 2.7, a.z), Vector3(b.x, top - .4, b.z)], .07, TIMBER, 5)
				s.tube([Vector3(b.x, 2.7, b.z), Vector3(a.x, top - .4, a.z)], .07, TIMBER, 5)
	# the low stages are cribs of heavy timber filled with stone
	for q: Array in [[-16.0, 2.0, 4.0, 4.0, 1.2], [-21.0, 2.0, 4.0, 5.0, 2.6], [-3.0, 28.0, 5.0, 4.0, .7]]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				s.box(Vector3(q[0] + sx * q[2] / 2, q[4] / 2 - .1, q[1] + sz * q[3] / 2), Vector3(.22, q[4], .22), DARK)
	for m: Vector3 in GANTRY:
		s.lathe(m, [.26, -.3, .22, 5, .17, 9.6, 0, 9.8], TIMBER, 8)
		var out := signf(m.z + 6.0)
		s.rope(m + Vector3.UP * 9.4, m + Vector3(0, .1, out * 5.0), .1, .04, ROPE)
	s.rope(GANTRY[0] + Vector3.UP * 9.4, GANTRY[1] + Vector3.UP * 9.4, .12, .05, ROPE)
	var r := Shape.new()            # slings of the platform, moving with it
	r.lathe(Vector3(0, 3.38, 0), [0, -.05, .14, 0, .14, .22, 0, .27], IRON, 8)
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.5, 1.5]:
			r.tube([Vector3(x, .2, z), Vector3(0, 3.4, 0)], .03, ROPE, 4)
			r.box(Vector3(x, .28, z), Vector3(.12, .12, .12), IRON)
	_raft.add_child(r.done(_still()))
	# the low tunnel is a stretch of jetty that has come down
	for i in 5:
		s.box(Vector3(-30 + i * 1.5, 2.66, 11.2 + .1 * sin(i * 4.0)), Vector3(1.1, .10, 4.6 + .4 * sin(i * 2.0)), PALE * .8, Vector3(1.5 * sin(i * 3.0), 6.0 * sin(i * 5.0), 0))
	for z: float in [9.1, 13.4]:
		s.cloth(Vector3(-30.3, 2.4, z), Vector3(-27.6, 2.45, z), Vector3(-27.9, .9, z), Vector3(-30.1, 1.3, z), .05, Color("#4c6a34"), Color("#5f7f3c"), 5)
	# the watch's corner at the end
	s.lathe(KETTLE, [.28, 0, .28, .12, .22, .12, 0, .12], Color("#3a3d3f"), 8)
	s.lathe(KETTLE + Vector3.UP * .14, [.14, 0, .23, .06, .25, .28, .21, .30, .19, .24, 0, .24], Color("#8d5b3a"), 12)
	s.box(BOOK + Vector3(0, .32, 0), Vector3(.6, .64, .5), TIMBER, Vector3(0, 14, 0))
	s.box(BOOK + Vector3(0, .68, 0), Vector3(.44, .05, .32), Color("#7b2f2a"), Vector3(0, 20, 0))
	s.box(BOOK + Vector3(0, .715, 0), Vector3(.40, .02, .28), Color("#efe6cc"), Vector3(0, 20, 0))
	for x: float in [-27.7, -24.3]:
		s.tube([Vector3(x, 6, -14.75), Vector3(x, 8.4, -14.75)], .05, TIMBER, 5)
	s.cloth(Vector3(-27.7, 8.4, -14.75), Vector3(-24.3, 8.4, -14.75), Vector3(-24.4, 7.8, -12.7), Vector3(-27.6, 7.8, -12.7), .12, YELLOW * .9, Color("#b5a06b"))
	_lamp(Vector3(-26, 8.25, -14.7))
	_lamp(Vector3(-40, 9.2, 3.2))
	s.box(Vector3(43.5, 1.4, -8.6), Vector3(.12, 1.6, .12), TIMBER)
	_lamp(Vector3(43.5, 2.5, -8.45))
	s.tube([Vector3(43.5, 2.1, -8.6), Vector3(43.5, 2.55, -8.4)], .05, TIMBER, 5)

## The harbour crane: its boom holds the first two rings, its hawser, made fast to the signal mast, the others.
func _dress_crane(s: Shape) -> void:
	s.lathe(CRANE, [.75, -.3, .7, .9, .42, 1.1, .36, 12, .26, 19, 0, 19.3], TIMBER, 10)
	for y: float in [1.6, 8.0, 14.0]:
		s.lathe(CRANE + Vector3.UP * y, [.44, 0, .46, .12, .42, .26], IRON, 10)
	var from := CRANE + Vector3.UP * 14.6
	var up := Vector3.UP * 1.1
	s.tube([from, TIP], .15, TIMBER, 6)
	s.tube([from + up, TIP], .10, TIMBER, 5)
	for i in 9:
		s.tube([from.lerp(TIP, i / 9.0), (from + up).lerp(TIP, (i + .5) / 9.0), from.lerp(TIP, (i + 1) / 9.0)], .05, DARK, 4)
	var top := CRANE + Vector3.UP * 18.8
	for u: float in [.5, 1.0]:
		s.rope(top, (from + up).lerp(TIP, u), .15, .045, ROPE)
	s.rope(top, CRANE + Vector3(-9, .2, -5), .3, .05, ROPE)
	for q: Array in RINGS.slice(0, 2):     # a strop round the boom where each ring hangs
		var u: float = inverse_lerp(from.x, TIP.x, q[0].x)
		s.lathe(from.lerp(TIP, u) + Vector3.DOWN * .2, [.1, 0, .2, .08, .2, .32, .1, .4], ROPE, 7)
	var third: Vector3 = RINGS[2][0] + Vector3.UP * RINGS[2][1]
	var last: Vector3 = RINGS[3][0] + Vector3.UP * RINGS[3][1]
	s.tube([TIP, third, last, SIGNAL + Vector3.UP * 14.2], .065, ROPE, 6)
	s.lathe(SIGNAL, [.42, -.3, .32, 1, .22, 14.5, 0, 14.8], TIMBER, 9)
	s.box(SIGNAL + Vector3.UP * 11.5, Vector3(5.2, .16, .16), DARK, Vector3(0, 48, 0))
	for k: float in [-1.0, 1.0]:
		var yard := SIGNAL + Vector3(k * 1.7, 11.5, -k * 1.9)
		s.rope(yard, SIGNAL + Vector3(k * 3.4, .1, -k * 3.8), .1, .03, ROPE)
		for i in 5:                # the last signal anybody set
			var a := yard.lerp(SIGNAL + Vector3(k * 3.4, .1, -k * 3.8), .06 + i * .13)
			s.cloth(a, a + Vector3(.75, -.05, .2), a + Vector3(.75, -.6, .2), a + Vector3(0, -.62, 0), .04, [YELLOW, Color("#c4472f"), Color("#d9cfae"), Color("#2c5f8f")][(i + int(k + 1)) % 4], Color("#d9cfae"), 4)
	s.rope(SIGNAL + Vector3.UP * 14.2, SIGNAL + Vector3(5.5, .1, 5.0), .2, .05, ROPE)

## Where to walk: boards from the landing to the bell and the ring, branches to the jetty and the pool.
func _dress_ways(s: Shape) -> void:
	for q: Array in WAYS:
		var d: Vector3 = q[1] - q[0]
		var n := roundi(d.length() / .95)
		for i in n:
			var p: Vector3 = q[0] + d * ((i + .5) / n)
			s.box(p + Vector3.UP * (height(p.x, p.z) + .02), Vector3(1.9 - .3 * sin(i * 2.3), .06, .46), PALE * (.72 + .1 * sin(i * 4.1)), Vector3(0, rad_to_deg(atan2(d.x, d.z)) + 7.0 * sin(i * 3.0), 0))
	for p: Vector3 in [Vector3(-1.9, 0, 19), Vector3(-1.6, 0, 8), Vector3(-10.6, 0, .4), Vector3(17.4, 0, -1.6)]:     # Dorrit's yellow posts
		s.at.origin = p + Vector3.UP * height(p.x, p.z)
		s.tube([Vector3(0, -.3, 0), Vector3(.05, 2.0, 0)], .07, TIMBER, 6)
		s.lathe(Vector3(.04, 1.35, 0), [.10, 0, .13, .05, .13, .22, .10, .27], YELLOW, 8)
		s.cloth(Vector3(.05, 1.85, 0), Vector3(.7, 1.8, .1), Vector3(.7, 1.5, .1), Vector3(.05, 1.52, 0), .03, YELLOW, YELLOW * .94, 4)
	s.at.origin = HOME
	s.tube([Vector3(0, -.3, 0), Vector3(.05, 2.1, 0)], .07, TIMBER, 6)
	s.box(Vector3(.05, 1.75, .08), Vector3(1.1, .3, .06), PALE, Vector3(0, 0, -3))
	s.lathe(Vector3(.04, 1.2, 0), [.10, 0, .13, .05, .13, .22, .10, .27], YELLOW, 8)
	s.at = Transform3D.IDENTITY
	# the landing, and the long rope Kit came down
	s.tube([Vector3(-4.6, 0, 29.4), Vector3(-4.6, 4.6, 29.4)], .14, TIMBER, 7)
	s.rope(Vector3(-4.6, 4.4, 29.4), Vector3(-30, 52, 78), 3.0, .05, YELLOW)

## A house of the harbour front: walls of sea-worn stone, a slate roof with holes, dark windows, here and there a lit one.
func _house(s: Shape, h: Array) -> void:
	var w: float = h[2] / 2
	var e: float = h[3]
	var d: float = h[4] / 2
	s.at = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(h[1]), .03)), h[0])
	var wall := Color("#6d8a82") if int(h[2]) % 2 else Color("#87876f")
	s.box(Vector3(0, e / 2 - 1, 0), Vector3(w * 2, e + 2, d * 2), wall)
	s.box(Vector3(0, .5, 0), Vector3(w * 2 + .3, 1.2, d * 2 + .3), Color("#4d6660"))
	var top := e + d * .95
	for z: float in [-1.0, 1.0]:
		var n := Vector3(0, d, z * d * .95).normalized()
		for i in 5:                 # courses of slate; the weather has had some
			var u := i / 5.0
			var x := w + .3 - (1.6 * absf(sin(i * 2.4 + h[2])) if i > 2 else 0.0)
			s.quad(Vector3(-w - .3, lerpf(e - .2, top, u), z * lerpf(d + .4, 0, u)), Vector3(x, lerpf(e - .2, top, u), z * lerpf(d + .4, 0, u)), Vector3(x, lerpf(e - .2, top, u + .2), z * lerpf(d + .4, 0, u + .2)), Vector3(-w - .3, lerpf(e - .2, top, u + .2), z * lerpf(d + .4, 0, u + .2)), [n], Color("#3b5a5e") * (.85 + .3 * absf(sin(i * 3.0))))
	for x: float in [-w, w]:        # gables
		s.quad(Vector3(x, e, -d), Vector3(x, e, d), Vector3(x, top - .1, 0), Vector3(x, top - .1, 0), [Vector3(signf(x), 0, 0)], wall * .9)
	s.box(Vector3(-w * .5, top + .3, 0), Vector3(.8, 1.8, .8), wall * .8)
	for y: float in ([1.9, 4.9] if e > 6.2 else [2.3]):
		for i in 3:
			var x := (i - 1) * w * .62
			if y < 2.5 and i == 1:
				s.box(Vector3(0, 1.4, d + .02), Vector3(1.4, 2.7, .12), DARK)
				s.box(Vector3(0, 2.85, d + .06), Vector3(1.8, .22, .2), PALE)
				continue
			s.box(Vector3(x, y, d + .02), Vector3(1.25, 1.5, .10), PALE * .75)
			s.box(Vector3(x, y, d + .06), Vector3(.95, 1.2, .08), Color("#ffd98a") if int(h[0].x + i) % 5 == 0 else Color("#1d3a3c"))
			s.box(Vector3(x, y, d + .11), Vector3(.07, 1.2, .04), PALE * .7)

## A school of small fish over the ring. A fight drives it up and apart.
func _school() -> void:
	_fish = MultiMesh.new()
	_fish.transform_format = MultiMesh.TRANSFORM_3D
	if _has("fish0"):
		_fish.mesh = _props.fish0
	else:
		var s := Shape.new()
		s.at = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
		s.lathe(Vector3.ZERO, [0, -.16, .05, -.04, .04, .06, .0, .16], Color("#e8b45a"), 5)
		var m := s.done(null)
		_fish.mesh = m.mesh
		m.free()
	_fish.instance_count = 70
	var n := MultiMeshInstance3D.new()
	n.multimesh = _fish
	n.material_override = _still()
	n.custom_aabb = AABB(Vector3(-30, 0, -44), Vector3(70, 30, 60))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)

## What moves by itself: lamps, light, fish.
func _live(dt: float) -> void:
	if get_tree().paused:
		return
	_clock += dt
	_lit = lerpf(_lit, 1.0 if foes else .35, 1.0 - exp(-dt * 1.6))
	_flame.albedo_color = Color("#7a4a22").lerp(Color("#ffd98a"), clampf(_lit * 1.1, 0, 1))
	_halo.albedo_color.a = clampf(_lit * .75, .1, 1)
	for l in _lights:
		l.light_energy = _lit * (2.4 + .15 * sin(_clock * 9.0 + l.position.x))
	for i in _lamps.size():
		var a := .07 + (.12 if foes else 0.0)
		_lamps[i].rotation = Vector3(a * sin(_clock * 1.7 + i), 0, a * sin(_clock * 1.3 + i * 2.0))
	_wide = lerpf(_wide, 1.0 if foes else 0.0, 1.0 - exp(-dt * (2.5 if foes else .5)))
	for i in _fish.instance_count:
		var pool := i % 3 == 0      # one in three keeps to the pool
		var a := _clock * (.22 if pool else .34) * (1.0 + .5 * _wide) + i * .11 + .25 * sin(i * 7.0)
		var r := 6.0 + 2.2 * sin(i * 3.7) + _wide * (0.0 if pool else 9.0 + 3.0 * sin(i * 5.0))
		var mid := Vector3(31, 3.2, -6) if pool else RING + Vector3.UP * (6.5 + _wide * 5.0)
		var p := mid + Vector3(cos(a) * r, sin(a * 2.0 + i) * .5 + sin(i * 2.1) * 1.1, sin(a) * r)
		_fish.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a + PI + .15 * sin(_clock * 9.0 + i)), p))

func _process(dt: float) -> void:
	if quiet:
		return
	_draw_trail()
	_bell_t += dt
	_bell_mesh.rotation.z = .5 * sin(_bell_t * 9.0) * exp(-_bell_t * 1.6)
	var under := cam.eye().y < WATER and POOL.has_point(Vector2(cam.eye().x, cam.eye().z))
	_env.fog_density = .075 if under else .0105
	_env.fog_light_color = Color("#1d6f70") if under else Color("#58b3a6")
	_env.adjustment_saturation = .45 if Game.rewinding else 1.08
	_live(dt)

# ---------- rules of the arena ----------

func use(who: Kit) -> bool:
	if speech:
		_go_on()
		return false
	if _by(BOOK, 1.4):
		Game.story.muster_book = true
		_tell(ROLL)
		return true
	if _by(KETTLE, 1.6) and kettle and who.broth < 3:
		kettle = false
		who.broth = 3
		who.health_changed.emit()
		sound("splash", KETTLE, 1.5, -6.0)
		return true
	if _at_post():
		Game.go("wrecks", "far")
		return false
	if who.global_position.distance_to(BELL) > 2.2 or _bell_t < 1.5:
		return false
	_bell_t = 0.0
	ring_bell(BELL)
	if foes.is_empty():
		_call_watch()
	return true

## The next watch gathers outside the north gate, where it can be seen before the bell is rung.
func _muster() -> void:
	for n in _watchers:
		n.queue_free()
	_watchers.clear()
	if quiet:
		return
	var w: Array = WAVES[wave % WAVES.size()]
	for i in w.size():
		_watchers.append(_watcher(w[i], _waits(i, w[i])))

func _waits(i: int, kind: String) -> Vector3:
	return _polar(PI + WATCH[i], WIDE + (-5.0 if kind == "urchin" else 2.0))      # an urchin cannot walk: it sits in the ring already

## Somebody on watch: only the look of an enemy, standing still.
func _watcher(kind: String, at: Vector3) -> Node3D:
	var m: Node3D = load("res://models/%s.glb" % Enemy.KIND[kind].model).instantiate()
	m.scale = Vector3.ONE * {"oilskin": 1.27, "doorman": 1.36, "kiteray": .30}.get(kind, 1.0)
	m.position = at + Vector3.UP * (height(at.x, at.z) + {"urchin": .42, "kiteray": 4.0}.get(kind, 0.0))
	add_child(m)
	if kind == "urchin":
		m.get_node("spine").visible = false
		for g: MeshInstance3D in m.find_children("*", "MeshInstance3D"):
			g.material_override = _still()
	for ap: AnimationPlayer in m.find_children("*", "AnimationPlayer"):
		for n in ap.get_animation_list():
			if n.ends_with("|Idle") or n.ends_with("|Swim"):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				ap.play(n, -1, .6)
				ap.advance(at.x + 20.0)
	return m

func _call_watch() -> void:
	var w: Array = WAVES[wave % WAVES.size()]
	wave += 1
	rank = clampi((wave + 1) / 2, 1, 4)      # the later the watch, the better it knows its trade
	adapt.forget(.5)
	for i in w.size():
		var e := spawn(w[i], _waits(i, w[i]))
		if e is Walker:           # called from across the ring: sets out at once
			e._to("chase")
	for n in _watchers:
		n.queue_free()
	_watchers.clear()
	for i in _lamps.size():       # the lamps catch one after another
		get_tree().create_timer(.15 + .12 * i, false).timeout.connect(func(): sound("glint", _lamps[i].global_position, .6, -14.0))
	_sway(Vector3(0, 0, 1))

func _on_died(e: Enemy) -> void:
	super(e)
	if foes:
		return
	kettle = true
	_lit = 2.2                    # the lamps flare up and burn down
	_sway(Vector3(0, 0, -1))
	sound("bell", RING + Vector3.UP * 4.0, .5, 2.0)
	get_tree().create_timer(3.0, false).timeout.connect(func():
		if foes.is_empty():
			_muster())
	if not Game.story.get("ring_won", false):
		Game.story.ring_won = true
		_tell(RELIEVED)

## The kelp leans once, all together.
func _sway(to: Vector3) -> void:
	if quiet:
		return
	var bend := func(b: float) -> void: mats.plant.set_shader_parameter("bend", to * b)
	var tw := create_tween()
	tw.tween_method(bend, 0.0, .7, .8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(bend, .7, 0.0, 1.8).set_trans(Tween.TRANS_SINE)

func _physics_process(_dt: float) -> void:
	var d := hero.global_position.distance_to(BELL)
	if d > 3.0 and d < 6.5 and foes.is_empty() and speech.is_empty() and not Game.story.get("ring_told", false):
		Game.story.ring_told = true
		_tell(PLATE)
	if speech and hero.global_position.distance_to(_told_at) > 12.0:
		_told.clear()
		_go_on()

func no_walk() -> Array[Rect2]:
	return [POOL]

func place() -> String:
	return "The muster basin"

func goal() -> String:
	if foes:
		return "%d still on watch" % foes.size()
	return "Ring the bell and call the watch" if wave == 0 else "Ring for the next watch" + (", or fetch their broth from the jetty" if kettle and hero.broth < 3 else "")

func prompt() -> String:
	if speech:
		return "E   Go on"
	if _by(BOOK, 1.4):
		return "E   Read the muster book"
	if _by(KETTLE, 1.6):
		return "E   Fill up on the watch's broth" if kettle and hero.broth < 3 else "The kettle is warm again after the next fight" if not kettle else ""
	return "E   Back to the wrecks" if _at_post() else "" if foes else bell_prompt().replace("Ring the bell", "Ring the bell: call the watch")

func _at_post() -> bool:
	return hero.global_position.distance_to(HOME) < 2.0 and foes.is_empty()

func route() -> Array:
	if foes:
		return [BELL, RING]
	return JETTY if wave > 0 and kettle and hero.broth < 2 else [START, BELL]

func near_bell() -> bool:
	return hero.global_position.distance_to(BELL) < 2.2

func kit_died() -> void:
	await get_tree().create_timer(1.9).timeout
	for e in foes.duplicate():
		e.queue_free()
	foes.clear()
	Game.attackers.clear()
	wave = maxi(0, wave - 1)
	_muster()
	hero.revive(START)
	hero.yaw = PI
	cam.yaw = 0.0
	cam.snap()
