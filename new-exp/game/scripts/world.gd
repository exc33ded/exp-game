class_name World
extends Node3D
## What every level offers to Kit and the enemies: effects, sounds, spawning, finding targets.
## A level extends this, builds its ground, answers height() and water_at(), and calls populate().

var id := ""                # this place in Game.PLACES
var hero: Kit
var cam: OrbitCam
var hud: Control
var adapt: Node
var lesson: Lesson
var current: Current        # draws towards the next post
var foes: Array[Enemy] = []
var rank := 0               # how experienced the enemies of this place are, 0 to 4: how well they adapt to Kit
var sounds := {}
var mats := {}               # shared materials by name
var quiet := DisplayServer.get_name() == "headless"   # tests: no sound, no scenery

var _trail: MeshInstance3D
var _trail_pts: Array = []

# ---------- each level answers these ----------

func height(_x: float, _z: float) -> float:
	return 0.0

## How trodden the sand is, 0 to 1: weed grows over the rest, so a way shows as a light line.
func bare(_x: float, _z: float) -> float:
	return .5

func water_at(_p: Vector3) -> float:
	return -999.0

func use(_who: Kit) -> bool:
	return false

func kit_died() -> void:
	pass

## The ticket at the top left: name of the place, and what to do next.
func place() -> String:
	return ""

func goal() -> String:
	return ""

## What E (and T) would do here, or nothing.
func prompt() -> String:
	return ""

func near_bell() -> bool:
	return false

var rope := true             # false in places Kit comes to before finding Dorrit's hook

## The rope posts on the way onward, in order: what the hand bell gets its answer from.
func route() -> Array:
	return []

## The line the guiding current runs along: the posts, unless the place has a finer one.
func stream() -> Array:
	return route()

var speech: Array = []      # [who, what] while somebody talks to Kit

# ---------- bells ----------

func ring_bell(at: Vector3) -> void:
	sound("bell", at)
	if id not in Game.bells:
		Game.bells.append(id)
	Game.store()

## The next place whose bell Kit has rung; at each bell another one, so T leads round all of them.  ponytail: a chart to choose from when there are more than a handful
func _other() -> String:
	if near_bell() and id in Game.bells and foes.is_empty():
		var all: Array = Game.PLACES.keys()
		for i in range(1, all.size()):
			var b: String = all[(all.find(id) + i) % all.size()]
			if b in Game.bells:
				return b
	return ""

func bell_prompt() -> String:
	if not near_bell():
		return ""
	return "E   Ring the bell" + ("      T   Go to " + Game.NAMES[_other()] if _other() else "")

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("travel") and hero.state == "move" and not get_tree().paused and _other():
		Game.go(_other(), "bell")

# ---------- set-up ----------

func populate(at: Vector3, yaw: float) -> void:
	if not quiet:
		for f in ["jump", "land", "dash", "roll", "throw", "catch", "splash", "swing", "swing_big", "hit", "parry", "hurt", "rewind", "glint", "card", "bell", "grab", "guard", "break", "defeat", "slam", "spit", "glint_eye", "sword", "step"]:
			sounds[f] = load("res://sounds/%s.wav" % f)
	hero = Kit.new()
	hero.world = self
	hero.position = at
	hero.yaw = yaw
	add_child(hero)
	cam = OrbitCam.new()
	cam.hero = hero
	hero.cam = cam
	cam.yaw = wrapf(yaw + PI, -PI, PI)     # behind Kit: whoever holds W walks on, not back out
	add_child(cam)
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	add_child(_trail)
	adapt = load("res://scripts/adapt.gd").new()
	adapt.hero = hero
	add_child(adapt)
	current = Current.new()
	current.world = self
	add_child(current)
	hud = load("res://scripts/hud.gd").new()
	hud.world = self
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	lesson = Lesson.new()
	lesson.world = self
	lesson.on = OS.get_cmdline_user_args().is_empty()   # tests and pictures switch it on themselves
	add_child(lesson)
	if Game.carry:
		hero.health = Game.carry.health
		hero.broth = Game.carry.broth
		hero.charges = Game.carry.charges
		Game.carry = {}
	Game.arrive = ""
	var args := OS.get_cmdline_user_args()
	if args and args[0].begins_with("test") and args[0] != "test:travel":
		add_child(load("res://tests/run.gd").new())
	elif args and args[0] == "shots":
		add_child(load("res://tests/shots.gd").new())
	elif args and args[0] == "reel":
		add_child(load("res://tests/reel.gd").new())

func _box(b: Node3D, size: Vector3, mat: Material) -> void:
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	b.add_child(s)
	if mat:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		m.mesh = bm
		m.material_override = mat
		b.add_child(m)

func _still() -> Material:
	if "still" not in mats:
		mats.still = mats.plant.duplicate()
		mats.still.set_shader_parameter("sway", 0.0)
	return mats.still

func _glow(c: Color, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, a)
	return m

# ---------- effects ----------

## A bell far off answers Kit's: from its true direction, but near enough to hear.
func answer(post: Vector3, flat: Vector3) -> void:
	sound("bell", hero.global_position + Vector3.UP * 2.0 + flat * minf(12.0, post.distance_to(hero.global_position)), .62, 2.0)
	current.surge()          # and the water draws that way
	if quiet:
		return
	var star := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.6
	star.mesh = q
	var m := _glow(Color("#ffd75e"))
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(.5, .5)
	g.fill_to = Vector2(1, .5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0, .12, .3, 1])
	g.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, .35), Color(1, 1, 1, 0)])
	m.albedo_texture = g
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	star.material_override = m
	star.position = post + Vector3.UP * 1.6
	add_child(star)
	var ts := star.create_tween()
	ts.tween_property(star, "scale", Vector3.ONE * 1.5, .25).from(Vector3.ONE * .1)
	ts.tween_property(star, "scale", Vector3.ONE, 2.2)
	ts.tween_property(m, "albedo_color:a", 0.0, .6)
	ts.tween_callback(star.queue_free)

func _burst(at: Vector3, n: int, col: Color, size: float, speed: float, life: float, grav: float, up: float) -> void:
	if quiet:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = .95
	p.amount = maxi(1, n)
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 80 if up < 1.0 else 40
	p.initial_velocity_min = speed * .4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -grav, 0)
	p.scale_amount_min = .5
	p.scale_amount_max = 1.2
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(1, 0))
	p.scale_amount_curve = cv
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	s.material = m
	p.mesh = s
	p.position = at
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func puff(at: Vector3, n: int) -> void:
	_burst(at + Vector3.UP * .08, n, Color("#cdb88c"), .085, 1.8, .5, 1.0, .5)

func splash(at: Vector3, n: int) -> void:
	var y := water_at(at)
	_burst(Vector3(at.x, y if y > -100.0 else at.y, at.z), n, Color("#d6f5ea"), .05, 4.2, .7, 11.0, 2.0)

func sparks(at: Vector3, n: int, col := Color("#ffd98a")) -> void:
	_burst(at, n, col, .028, 5.0, .32, 8.0, .5)

func number(at: Vector3, n: int) -> void:
	if quiet:
		return
	var l := Label3D.new()
	l.text = str(n)
	l.font = load("res://fonts/ZillaSlab-Bold.ttf")
	l.font_size = 64
	l.outline_size = 18
	l.modulate = Color("#ffe9b8")
	l.outline_modulate = Color("#2c231a")
	l.pixel_size = .0055
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	l.position = at + Vector3(randf_range(-.2, .2), .5, 0)
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + .6, .55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, .25).set_delay(.35)
	tw.tween_callback(l.queue_free)

func sound(n: String, at: Vector3, pitch := 1.0, loud := 0.0) -> void:
	if quiet or n not in sounds:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[n]
	p.unit_size = 9
	p.pitch_scale = randf_range(.94, 1.07) * pitch
	p.volume_db = loud
	p.position = at
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _draw_trail() -> void:
	var on: bool = hero.state == "attack" and hero.body.armed and hero.t > hero.sword.blow[5] - .05 and hero.t < hero.sword.blow[5] + .14
	if on:
		_trail_pts.append(hero.body.blade())
	elif _trail_pts:
		_trail_pts.pop_front()
	while _trail_pts.size() > 12:
		_trail_pts.pop_front()
	var im: ImmediateMesh = _trail.mesh
	im.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var a := float(i) / (_trail_pts.size() - 1)
		im.surface_set_color(Color(1, .97, .85, 0.0))
		im.surface_add_vertex(_trail_pts[i][0])
		im.surface_set_color(Color(1, .97, .85, a * .55))
		im.surface_add_vertex(_trail_pts[i][1])
	im.surface_end()

## Red patch where a special attack will land. Follows the attacker's aim.
func warn(e: Enemy, r: float, time: float) -> void:
	if quiet:
		return
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = .02
	m.mesh = disc
	var red := _glow(Color("#e0301c"), .34)
	red.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.material_override = red
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	var t := 0.0
	while t < time and is_instance_valid(e) and e.special != "":
		t += get_process_delta_time() if not get_tree().paused else 0.0
		var at := e.special_spot()
		var q := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .5, at + Vector3.DOWN * 8.0, 1)) if not get_tree().paused else {}
		m.position = (q.position if q else at) + Vector3.UP * .04
		m.scale = Vector3(r, 1, r) * Vector3(lerpf(.35, 1.0, minf(1.0, t / time * 1.4)), 1, lerpf(.35, 1.0, minf(1.0, t / time * 1.4)))
		await get_tree().process_frame
	m.queue_free()

## A wave running outwards along the ground.
func ring(at: Vector3, r: float) -> void:
	cam.shake(clampf(.45 - hero.global_position.distance_to(at) * .03, 0.0, .4))
	if quiet:
		return
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .86
	torus.outer_radius = 1.0
	m.mesh = torus
	var mat := _glow(Color("#ffe0b0"), .8)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.material_override = mat
	m.position = at + Vector3.UP * .1
	m.scale = Vector3(.3, .8, .3)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(r, .8, r), .22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, .32)
	tw.tween_callback(m.queue_free)
	puff(at, 14)

## The door falls out of its bearer's hands and lies there for a while.
func drop(n: Node3D, push: Vector3) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 20.0
	_box(b, Vector3(1.02, 1.72, .10), null)
	add_child(b)
	b.global_transform = n.global_transform.orthonormalized()
	n.reparent(b)
	b.linear_velocity = push + Vector3.UP * 1.5
	b.angular_velocity = Vector3(push.z, 0, -push.x) * .7
	get_tree().create_timer(4.0).timeout.connect(b.queue_free)

# ---------- enemies ----------

## Where enemies cannot walk although there is ground.
func no_walk() -> Array[Rect2]:
	return []

## Works out where enemies can walk, from everything solid under this node.
func navigate(root: Node) -> void:
	var m := NavigationMesh.new()
	m.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	m.geometry_collision_mask = 9
	m.agent_radius = .5
	m.agent_height = 2.0
	m.agent_max_climb = .25
	m.agent_max_slope = 42.0
	var g := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(m, g, root)
	for r in no_walk():
		g.add_projected_obstruction(PackedVector3Array([Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]), -20.0, 40.0, true)
	var region := NavigationRegion3D.new()
	add_child(region)
	var ready := func() -> void:
		if is_instance_valid(region):
			region.navigation_mesh = m
	if quiet:
		NavigationServer3D.bake_from_source_geometry_data(m, g)
		ready.call()
	else:  # beside the game, without holding it up
		NavigationServer3D.bake_from_source_geometry_data_async(m, g, ready)

## called: a bell told it where Kit is. The others have to see or hear Kit first.
func spawn(kind: String, at: Vector3, called := true) -> Enemy:
	var e: Enemy = load("res://scripts/enemies/%s.gd" % kind).new()
	e.kind = kind
	e.hero = hero
	e.world = self
	e.called = called
	e.rank = rank
	if called:
		e.leash = 70.0  # comes for Kit, wherever Kit stands
	e.position = at + Vector3.UP * (height(at.x, at.z) + Enemy.KIND[kind].get("high", .1))
	add_child(e)
	e.died.connect(_on_died)
	foes.append(e)
	return e

func _on_died(e: Enemy) -> void:
	foes.erase(e)
	if hero.target == e:
		hero.target = null
	if Game.stat("rewind_gain") > 0.0:
		hero.charges = minf(3.0, hero.charges + Game.stat("rewind_gain"))
		hero.rewind_changed.emit()
	sound("glint", e.global_position)
	sparks(e.global_position + Vector3.UP, 16, Color("#ffd27a"))
	Game.add_glint(e.k.glint)
	if foes.is_empty() and hero.broth < 3 and hero.state != "dead":  # the bell itself heals nothing
		hero.broth += 1
		hero.health_changed.emit()

func shoot(from: Enemy, at: Vector3, v: Vector3, dmg: float) -> void:
	var s: Node3D = load("res://scripts/spine.gd").new()
	s.v = v
	s.dmg = dmg
	s.from = from
	s.hero = hero
	s.world = self
	s.position = at
	if not quiet:
		var m := MeshInstance3D.new()
		m.mesh = from._parts.spine.mesh
		m.material_override = _still()
		m.rotation.x = -PI / 2
		m.position.z = .3
		s.add_child(m)
	add_child(s)

func nearest_enemy(at: Vector3, f: Vector3, reach: float) -> Enemy:
	var best: Enemy
	var score := reach
	for e in foes:
		if not e.alive():
			continue
		var d := e.global_position - at
		var s := d.length() * (1.0 if f.dot(d.normalized()) > .2 else 1.7)
		if absf(d.y) < 2.2 and s < score:
			best = e
			score = s
	return best

func enemy_near(at: Vector3, r: float) -> bool:
	return foes.any(func(e): return e.global_position.distance_to(at) < r)

func interesting(at: Vector3, f: Vector3) -> Node3D:
	var best: Node3D
	var r := 9.0
	for e in foes:
		var d := e.global_position - at
		if d.length() < r and f.dot(d.normalized()) > -.1:
			best = e
			r = d.length()
	return best

# ---------- building a place ----------

var noise := FastNoiseLite.new()
var noise_tex: NoiseTexture2D
var _env: Environment

func materials() -> void:
	noise.seed = 7
	noise.frequency = .045
	noise.fractal_octaves = 3
	noise_tex = NoiseTexture2D.new()
	noise_tex.seamless = true
	noise_tex.width = 256
	noise_tex.height = 256
	noise_tex.generate_mipmaps = true
	var n := FastNoiseLite.new()
	n.frequency = .02
	noise_tex.noise = n
	for m: String in ["sand", "wood", "plant", "wave", "water", "rock"]:
		mats[m] = ShaderMaterial.new()
		mats[m].shader = load("res://shaders/%s.gdshader" % m)
		if m != "plant":
			mats[m].set_shader_parameter("noise_tex", noise_tex)

## Sand in one-metre squares, shaped by height().
func _ground(c: Vector2, n: int, deep := 0) -> void:
	deep = deep if deep else n      # squares along z
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var ix := PackedInt32Array()
	var data := PackedFloat32Array()
	var tone := PackedColorArray()
	for j in deep + 1:
		for i in n + 1:
			var x := c.x + i - n * .5
			var z := c.y + j - deep * .5
			var h := height(x, z)
			v.append(Vector3(x, h, z))
			data.append(h)
			tone.append(Color(bare(x, z), 0, 0))
			nr.append(Vector3(height(x - .5, z) - height(x + .5, z), 1, height(x, z - .5) - height(x, z + .5)).normalized())
	for j in deep:
		for i in n:
			var a := j * (n + 1) + i
			ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = tone
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mats.sand
	add_child(mi)
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = n + 1
	hm.map_depth = deep + 1
	hm.map_data = data
	s.shape = hm
	b.position = Vector3(c.x, 0, c.y)
	b.add_child(s)
	add_child(b)

func _solid(at: Vector3, size: Vector3, mat: Material, layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.position = at
	_box(b, size, mat)
	add_child(b)
	return b

## Adds a mesh that is also solid.
func _wall(s: Shape, mat: Material) -> void:
	var m := s.done(mat)
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = m.mesh.create_trimesh_shape()
	(c.shape as ConcavePolygonShape3D).backface_collision = true
	b.add_child(c)
	add_child(b)
	if quiet:
		m.free()
	else:
		b.add_child(m)

## Something for the rope to catch, hanging this far below what holds it.
func _hook_ring(at: Vector3, below := 14.0) -> Node3D:
	var h := Node3D.new()
	h.add_to_group("hook")
	h.position = at
	add_child(h)
	if quiet:
		return h
	var m := _prop("ring")
	h.add_child(m)
	var rope := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .025
	c.bottom_radius = .025
	c.height = below
	rope.mesh = c
	rope.position.y = below / 2 + .2
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("#8d7446")
	rope.material_override = rm
	h.add_child(rope)
	return h

const SWAYS := ["blades", "stalk", "grass", "fern", "fan", "anemone"]     # models that move with the water
const ROCKS := ["arch", "stack", "ridge", "boulder"]
var _props := {}
var _hulls := {}             # rock model: corners of its collision shape

func _prop(n: String) -> MeshInstance3D:
	if _props.is_empty():
		for file: String in ["props", "nature"]:
			if ResourceLoader.exists("res://models/%s.glb" % file):
				var s: Node = load("res://models/%s.glb" % file).instantiate()
				for m: MeshInstance3D in s.find_children("*", "MeshInstance3D"):
					_props[String(m.name)] = m.mesh
				s.free()
	var o := MeshInstance3D.new()
	o.mesh = _props[n]
	o.material_override = mats.rock if ROCKS.any(func(q): return n.begins_with(q)) else mats.plant if SWAYS.any(func(q): return n.begins_with(q)) else _still()
	return o

func _sky() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sk := ProceduralSkyMaterial.new()
	sk.sky_top_color = Color("#bfe9d8")
	sk.sky_horizon_color = Color("#7cc7b8")
	sk.ground_bottom_color = Color("#3f8f8b")
	sk.ground_horizon_color = Color("#58b3a6")
	sk.sun_angle_max = 12
	_env.sky = Sky.new()
	_env.sky.sky_material = sk
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#9fd2cc")
	_env.ambient_light_energy = .5
	_env.fog_enabled = true
	_env.fog_light_color = Color("#58b3a6")
	_env.fog_density = .0105
	_env.fog_sky_affect = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 3.0
	_env.tonemap_exposure = 1.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_color = Color("#ffedc4")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = .06
	add_child(sun)

## The Held Sea: a wall of water that leans over the horizon, from one compass angle to another.
func _held_sea(from: float, to: float, tall := 74.0, mid := Vector2(-4, -6)) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 72
	for j in rows + 1:
		for i in cols + 1:
			var a := lerpf(from, to, float(i) / cols)
			var u := float(j) / rows
			var end := 1.0 if to - from > 6.2 else smoothstep(0.0, .30, minf(i, cols - i) / float(cols))   # an open end thins out into haze
			st.set_uv(Vector2(float(i) / cols * (to - from) / TAU, u))
			st.set_color(Color(1, 1, 1, end))
			var r := 150.0 - 46.0 * pow(u, 2.6)
			st.add_vertex(Vector3(cos(a) * r + mid.x, u * tall * lerpf(.45, 1.0, end) - 6.0, sin(a) * r + mid.y))
	for j in rows:
		for i in cols:
			var k := j * (cols + 1) + i
			for q in [k, k + 1, k + cols + 1, k + 1, k + cols + 2, k + cols + 1]:
				st.add_index(q)
	var w := MeshInstance3D.new()
	w.mesh = st.commit()
	w.material_override = mats.wave
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)

## Places where nothing may grow.
func _free_spot(_x: float, _z: float, _gap: float) -> bool:
	return true

func _scatter(parts: Array, count: int, gap: float, smin: float, smax: float, squash: float, solid: String, rnd: RandomNumberGenerator, area := Rect2(-58, -48, 108, 84), see := 0.0, patch := -1.0) -> void:   # see: drawn up to this far; patch: -1 anywhere, higher only in clumps
	var sets := {}
	for i in count * 6:
		if count <= 0:
			break
		var x := rnd.randf_range(area.position.x, area.end.x)
		var z := rnd.randf_range(area.position.y, area.end.y)
		if not _free_spot(x, z, gap) or patch > -1.0 and noise.get_noise_2d(x * 3.0, z * 3.0 + 200.0) < patch:
			continue
		count -= 1
		var k: int = rnd.randi() % parts.size()
		if parts[k][0] in LITTER and maxf(absf(height(x + .6, z) - height(x - .6, z)), absf(height(x, z + .6) - height(x, z - .6))) > .3:
			continue       # does not lie on a slope
		var s := rnd.randf_range(smin, smax)
		var at := Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3(s, s * squash, s)), Vector3(x, height(x, z) - (.0 if parts[k][0] in LITTER else .12), z))
		sets.get_or_add(k, []).append(at)
		if solid and area.get_center().distance_to(Vector2(x, z)) < 50.0:
			var b := StaticBody3D.new()
			b.collision_layer = 8 if solid == "stalk" else 1
			var c := CollisionShape3D.new()
			if solid == "stalk":
				var cy := CylinderShape3D.new()
				cy.radius = .22
				cy.height = 8
				c.shape = cy
				c.position.y = 4
				b.position = at.origin
			else:
				var rock: String = parts[k][0]
				if rock not in _hulls:      # slow to work out: once for each model
					_prop(rock).free()
					_hulls[rock] = _props[rock].create_convex_shape(true, true).points
				var pts := PackedVector3Array()
				for p: Vector3 in _hulls[rock]:
					pts.append(at.basis * p)
				var cv := ConvexPolygonShape3D.new()
				cv.points = pts
				c.shape = cv
				b.position = at.origin
			b.add_child(c)
			add_child(b)
	for k: int in sets:
		for part: String in parts[k]:
			var src := _prop(part)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = src.mesh
			mm.instance_count = sets[k].size()
			for i in sets[k].size():
				mm.set_instance_transform(i, sets[k][i])
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = src.material_override
			if see > 0.0:
				n.visibility_range_end = see
				n.visibility_range_end_margin = 4.0
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # small things: the dear part of them is the shadow
			add_child(n)
			src.free()

const LITTER := ["shells0", "pebbles0"]

func _has(n: String) -> bool:
	if _props.is_empty():
		_prop("ring").free()
	return n in _props

## Everything small that covers a sea floor: grass, ferns, fans, sponges, shells. Keeps off where _free_spot() says no.
## density 1 is a full undergrowth, .4 a thin one. Call it last, after what is solid.
func dress(area: Rect2, density := 1.0) -> void:
	if quiet or not _has("grass0"):
		return
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 41
	const CELL := 24.0
	var across := ceili(area.size.x / CELL)
	var along := ceili(area.size.y / CELL)
	var size := area.size / Vector2(across, along)
	for i in across * along:
		var c := Rect2(area.position + size * Vector2(i % across, i / across), size)
		var n := size.x * size.y / 100.0 * density
		var k := i % 2
		_scatter([["grass%d" % (i % 3)], ["grass%d" % ((i + 1) % 3)]], int(n * 26), -.9, .7, 1.5, 1.0, "", rnd, c, 42.0, -.10)
		_scatter([["fern%d" % k]], int(n * 5), -.2, .8, 1.6, 1.0, "", rnd, c, 48.0, -.05)
		_scatter([["fan%d" % k], ["tube%d" % k]], int(n * .8), .2, .7, 1.4, 1.0, "", rnd, c, 50.0)
		_scatter([["anemone0"], [LITTER[k]]], int(n * 3), -1.2, .7, 1.5, 1.0, "", rnd, c, 24.0)

## What stands beyond the reach of a place, so that no view ends in nothing: kelp, stacks and ridges round this area.
## open: the side the Held Sea is on; no ridge there.
func backdrop(area: Rect2, foot := -2.0, open := Vector2(0, -1)) -> void:
	if quiet or not _has("ridge0"):
		return
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 17
	var floor_ := MeshInstance3D.new()       # the sea floor goes on
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	floor_.mesh = pm
	floor_.material_override = mats.sand
	floor_.position = Vector3(area.get_center().x, -7.5, area.get_center().y)
	add_child(floor_)
	var kinds := {}
	for ring: Array in [["stalk0", 9.0, 12.0, 1.9, 2.8], ["stack", 26.0, 34.0, .8, 1.3], ["ridge", 62.0, 60.0, 2.0, 2.6]]:   # what, how far out, how far apart, size
		var r := area.grow(ring[1])
		var n := int((r.size.x + r.size.y) * 2.0 / ring[2])
		for i in n:
			var u := (i + rnd.randf() * .6) / n * (r.size.x + r.size.y) * 2.0
			var d := Vector2.ZERO        # which side of the rectangle
			var p := Vector2.ZERO
			if u < r.size.x:
				d = Vector2(0, -1)
				p = Vector2(r.position.x + u, r.position.y)
			elif u < r.size.x + r.size.y:
				d = Vector2(1, 0)
				p = Vector2(r.end.x, r.position.y + u - r.size.x)
			elif u < r.size.x * 2.0 + r.size.y:
				d = Vector2(0, 1)
				p = Vector2(r.end.x - (u - r.size.x - r.size.y), r.end.y)
			else:
				d = Vector2(-1, 0)
				p = Vector2(r.position.x, r.end.y - (u - r.size.x * 2.0 - r.size.y))
			if d == open and ring[0] != "stalk0":
				continue
			p += d * rnd.randf_range(0.0, ring[1] * .5)
			var s := rnd.randf_range(ring[3], ring[4])
			var name_: String = ring[0] + ("" if ring[0] == "stalk0" else str(i % (3 if ring[0] == "stack" else 2)))
			var turn := atan2(-d.x, -d.y) if ring[0] == "ridge" else rnd.randf() * TAU     # a ridge shows its good side
			for part: String in [name_] + (["blades0"] if name_ == "stalk0" else []):
				kinds.get_or_add([part, d], [])     # one batch a side, so that those behind the camera cost nothing
				kinds[[part, d]].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * s), Vector3(p.x, foot, p.y)))
	for part: Array in kinds:
		var src := _prop(part[0])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh
		mm.instance_count = kinds[part].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, kinds[part][i])
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = src.material_override
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		src.free()

## One big thing, solid as it looks: arch0, ribs0, stack0, boulder0, log0.
func landmark(n: String, at: Vector3, turn := 0.0, size := 1.0) -> void:
	if not _has(n):
		return
	var m := _prop(n)
	var b := StaticBody3D.new()
	b.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size), at)
	var c := CollisionShape3D.new()
	var t := m.mesh.create_trimesh_shape()
	var f := t.get_faces()                    # a body cannot be scaled, its corners can
	for i in f.size():
		f[i] = b.basis * f[i]
	t.set_faces(f)
	c.shape = t
	m.transform = Transform3D(b.basis, Vector3.ZERO)
	b.basis = Basis.IDENTITY
	b.add_child(c)
	if quiet:
		m.free()
	else:
		b.add_child(m)
	add_child(b)

## Drifting specks in the light.
func _motes() -> void:
	var motes := CPUParticles3D.new()
	motes.amount = 160
	motes.lifetime = 9
	motes.preprocess = 9
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(26, 6, 26)
	motes.position = Vector3(0, 5, -6)
	motes.gravity = Vector3(.05, -.04, 0)
	motes.initial_velocity_max = .25
	motes.scale_amount_min = .4
	var q := QuadMesh.new()
	q.size = Vector2(.035, .035)
	var qm := _glow(Color("#fff2c0"), .75)
	q.material = qm
	motes.mesh = q
	add_child(motes)
