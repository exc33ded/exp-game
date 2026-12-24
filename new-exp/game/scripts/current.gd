class_name Current
extends Node3D
## The guiding current: water that draws towards the next post on World.route(). Faint threads always run a little way ahead
## of Kit; they run strong after the hand bell, and when Kit has not got on for a while. No arrow: things simply drift that way.

const AHEAD := 24.0          # how far in front of Kit it shows
const STRAY := 20.0          # without progress for this long it helps by itself
const STRONG := 7.0          # how long it stays strong
const THREADS := 24
const TAIL := 30             # points in a thread
const FISH := 7

var world: World
var strength := 0.0          # 0 faint, 1 strong
var shown := 0.0             # 0 while there is a fight
var _line: Array = []        # World.stream()
var _sums: Array[float] = [] # distance along it to each point
var _best := 0.0             # how far along Kit has been
var _idle := 0.0
var _surge := 0.0
var _threads: Array = []     # {s: how far along, side, up, fast, off: where it left Kit's line, pts}
var _mesh: ImmediateMesh
var _fish: MultiMesh
var _t := 0.0

func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	for i in THREADS:
		_threads.append({"s": -INF, "pts": []})
	if world.quiet:
		return
	var m := MeshInstance3D.new()
	_mesh = ImmediateMesh.new()
	m.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	if world._has("fish0"):
		var f := world._prop("fish0")
		_fish = MultiMesh.new()
		_fish.transform_format = MultiMesh.TRANSFORM_3D
		_fish.mesh = f.mesh
		_fish.instance_count = FISH
		var fm := MultiMeshInstance3D.new()
		fm.multimesh = _fish
		fm.material_override = f.material_override
		add_child(fm)
		f.free()

# ---------- the line ----------

func _measure() -> void:
	var l := world.stream()
	if l == _line:
		return
	_line = l
	_sums = [0.0]
	for i in range(1, l.size()):
		_sums.append(_sums[i - 1] + l[i].distance_to(l[i - 1]))
	_best = along(world.hero.global_position)

func length() -> float:
	return _sums[-1] if _sums else 0.0

## How far along the line the place nearest to p is.
func along(p: Vector3) -> float:
	var best := 0.0
	var near := INF
	for i in _line.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(p, _line[i], _line[i + 1])
		var d := q.distance_to(p)
		if d < near - .01:
			near = d
			best = _sums[i] + q.distance_to(_line[i])
	return best

func point(s: float) -> Vector3:
	var i := clampi(_sums.bsearch(s) - 1, 0, _line.size() - 2)
	return _line[i].lerp(_line[i + 1], clampf((s - _sums[i]) / maxf(.001, _sums[i + 1] - _sums[i]), 0, 1))

## The way the water moves at Kit, on the flat; nothing at the last post.
func heading() -> Vector3:
	if _line.size() < 2:
		var to: Vector3 = world.hero.call_.next()
		return Vector3.ZERO if to == Vector3.INF else _flat(to - world.hero.global_position)
	var s := along(world.hero.global_position)
	return Vector3.ZERO if s > length() - 1.5 else _flat(point(minf(length(), s + 5.0)) - world.hero.global_position)

func _flat(d: Vector3) -> Vector3:
	return Vector3(d.x, 0, d.z).normalized()

# ---------- when ----------

func surge() -> void:
	_surge = STRONG
	_idle = 0.0

func _fight() -> bool:
	return world.foes.any(func(e: Enemy): return e.alive() and (e.called or e._aware))

func _physics_process(dt: float) -> void:
	if _line.is_empty() or Engine.get_physics_frames() % 20 == 0:     # it may grow, once a bell has been rung
		_measure()
	var h := world.hero
	var fight := _fight()
	var s := along(h.global_position)
	if s > _best + 1.5 or fight or world.speech or length() < 1.0 or s > length() - 6.0:
		_best = maxf(_best, s)
		_idle = 0.0
	else:
		_idle += dt
		if _idle > STRAY:
			surge()
	if s < _best - 30.0:         # went back on purpose, or died: count from here
		_best = s
	_surge = maxf(0.0, _surge - dt)
	strength = move_toward(strength, 1.0 if _surge > 0.0 else 0.0, dt * 1.2)
	shown = move_toward(shown, 0.0 if fight or h.state == "dead" else 1.0, dt * 2.0)
	if world.quiet:
		return
	_t += dt
	world.mats.plant.set_shader_parameter("bend", heading() * shown * lerpf(.10 + .05 * sin(_t * .9), .9 + .15 * sin(_t * 2.3), strength))
	for i in THREADS:
		_drift(_threads[i], i, s, dt)

## Moves one thread on; a new one starts beside Kit when it has run its way.
func _drift(q: Dictionary, i: int, s: float, dt: float) -> void:
	var last := length()
	var goal := minf(last, s + AHEAD)
	if last < 1.0 or s > last - 2.0:
		q.pts = []
		return
	if q.s > goal or q.s < s - 6.0:
		if q.pts.size() > 1 and q.s > goal and q.s < goal + 8.0:      # let the tail catch up
			q.pts.pop_front()
			return
		q.pts = []
		if randf() > dt * lerpf(.5, 5.0, strength):
			return
		q.s = s + randf_range(-1.0, 5.0)
		q.side = randf_range(-2.0, 2.0)
		q.up = randf_range(.25, 1.5) if i % 3 else randf_range(1.4, 2.6)
		q.fast = randf_range(4.0, 6.0)
		q.wave = randf() * TAU
		q.off = (world.hero.global_position - point(s)).limit_length(7.0)
		q.off.y = 0.0
		q.from = q.s
		q.y = INF
	q.s += q.fast * lerpf(1.0, 1.9, strength) * dt
	var p := point(q.s)
	var d := _flat(point(minf(last, q.s + 1.0)) - point(maxf(0.0, q.s - 1.0)))
	p += q.off * (1.0 - smoothstep(0.0, 7.0, q.s - q.from)) + d.cross(Vector3.UP) * q.side * (.75 + .5 * sin(q.s * .35 + q.wave))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 2.5, 1))
	var y: float = (hit.position.y if hit else p.y) + q.up
	q.y = y if q.y == INF else lerpf(q.y, y, 1.0 - exp(-dt * 5.0))
	p.y = q.y + .18 * sin(q.s * .8 + q.wave)
	q.pts.append(p)
	if q.pts.size() > TAIL:
		q.pts.pop_front()

# ---------- look ----------

func _process(_dt: float) -> void:
	if world.quiet:
		return
	_mesh.clear_surfaces()
	var eye := world.cam.eye()
	var ready_ := _threads.filter(func(q): return q.pts.size() > 2)
	if ready_ and shown > .02:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Dictionary in ready_:
			var n: int = q.pts.size()
			var was := []
			for j in n:
				var p: Vector3 = q.pts[j]
				var d: Vector3 = q.pts[mini(n - 1, j + 1)] - q.pts[maxi(0, j - 1)]
				var u := float(j) / (n - 1)
				var w := d.cross(p - eye).normalized() * sin(PI * minf(1.0, u * .75 + .02)) * lerpf(.028, .085, strength)
				var a := shown * lerpf(.38, .95, strength) * u * (1.0 - smoothstep(.93, 1.0, u)) * smoothstep(1.2, 3.0, p.distance_to(eye))
				var now := [p - w, p + w, Color(1.0, .97, .80, a)]
				if was:
					for c: Array in [[was, 0], [was, 1], [now, 1], [was, 0], [now, 1], [now, 0]]:
						_mesh.surface_set_color(c[0][2])
						_mesh.surface_add_vertex(c[0][c[1]])
				was = now
		_mesh.surface_end()
	if _fish:            # a few fish go along, more when it runs strong
		for i in FISH:
			var q: Dictionary = _threads[i * 2]
			var n: int = q.pts.size()
			var size := shown * (1.0 if i < 2 else strength) * smoothstep(3.0, TAIL, n)
			var at := Transform3D(Basis.from_scale(Vector3.ONE * .001), world.hero.global_position)
			if n > 3 and size > .05:
				var d: Vector3 = q.pts[n - 1] - q.pts[n - 3]
				if d.length() > .01 and absf(d.normalized().y) < .98:
					at = Transform3D(Basis.looking_at(d).rotated(Vector3.UP, .22 * sin(_t * 14.0 + i)).scaled(Vector3.ONE * size), q.pts[n - 1])
			_fish.set_instance_transform(i, at)
