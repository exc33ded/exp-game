class_name OrbitCam
extends Node3D
## Orbit camera with wall collision and lock-on (docs/systems.md section 3).

var hero: Kit
var yaw := 0.0
var pitch := -.20
var looked := 0.0          # how far the view was turned while running
var camera: Camera3D

const LENGTH := 4.5
var _cast := PhysicsShapeQueryParameters3D.new()   # SpringArm3D measures a tick late, so a fast flick would show the inside of a wall
var _dist := 4.5
var _pivot := Vector3.ZERO
var _shake := 0.0
var _unseen := 0.0
var _flick := 0.0
var _flick_wait := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var s := SphereShape3D.new()
	s.radius = .25
	_cast.shape = s
	_cast.collision_mask = 1
	camera = Camera3D.new()
	camera.top_level = true
	camera.fov = 70
	camera.near = .08
	camera.far = 260
	add_child(camera)
	camera.make_current()
	snap()

func eye() -> Vector3:
	return camera.global_position

func look() -> Vector3:
	return -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).z

func snap() -> void:
	if hero:
		_pivot = hero.global_position + Vector3.UP * 1.5

func shake(a: float) -> void:
	_shake = maxf(_shake, a)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		var m: Vector2 = e.screen_relative * .0022 * Game.sensitivity
		if hero.target:
			_flick += m.x
			if absf(_flick) > .12 and _flick_wait <= 0.0:
				_next_target(signf(_flick))
				_flick = 0.0
				_flick_wait = .4
			return
		yaw = wrapf(yaw - m.x, -PI, PI)
		if hero.velocity.length() > 5.0:
			looked += absf(m.x)
		pitch = clampf(pitch - m.y, deg_to_rad(-60), deg_to_rad(35))

func toggle_lock() -> void:
	if hero.target:
		hero.target = null
		return
	var best := 9.0
	for e: Node3D in get_tree().get_nodes_in_group("enemy"):
		if not e.alive() or e.global_position.distance_to(hero.global_position) > 18.0:
			continue
		var a := look().angle_to(e.global_position + Vector3.UP - eye())
		if a < minf(best, 1.1):
			best = a
			hero.target = e

func _next_target(side: float) -> void:
	var right := Basis(Vector3.UP, yaw).x
	var here := (hero.target.global_position - eye()).normalized().dot(right)
	var best := 9.0
	var pick: Node3D
	for e: Node3D in get_tree().get_nodes_in_group("enemy"):
		if e == hero.target or not e.alive() or e.global_position.distance_to(hero.global_position) > 18.0:
			continue
		var d := ((e.global_position - eye()).normalized().dot(right) - here) * side
		if d > 0.0 and d < best:
			best = d
			pick = e
	if pick:
		hero.target = pick

func _process(dt: float) -> void:
	if hero == null:
		return
	_flick_wait -= dt
	_flick = move_toward(_flick, 0.0, dt * .5)
	var at := hero.get_global_transform_interpolated().origin + Vector3.UP * (1.5 if hero.state != "swim" else 1.15)
	if hero.state in ["hang", "climb"]:  # keep the start of the arm clear of the wall and its lip
		at += Vector3.UP * .5 - hero.forward() * .45
	if at.distance_to(_pivot) > 12.0:
		_pivot = at
	var air := not hero.is_on_floor() and hero.state == "move"
	var k := 1.0 - exp(-12.0 * dt)
	_pivot = Vector3(lerpf(_pivot.x, at.x, k), lerpf(_pivot.y, at.y, 1.0 - exp(-(5.0 if air and absf(at.y - _pivot.y) < 1.6 else 12.0) * dt)), lerpf(_pivot.z, at.z, k))
	var foe := hero.target
	if foe:
		if not is_instance_valid(foe) or not foe.alive() or foe.global_position.distance_to(hero.global_position) > 22.0:
			hero.target = null
		elif not get_tree().paused:
			var q := PhysicsRayQueryParameters3D.create(_pivot, foe.global_position + Vector3.UP, 1)
			_unseen = _unseen + dt if get_world_3d().direct_space_state.intersect_ray(q) else 0.0
			if _unseen > 1.5:
				hero.target = null
			var d := foe.global_position + Vector3.UP * .9 - _pivot
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * dt))
			pitch = lerp_angle(pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()) - .22, -.9, .5), 1.0 - exp(-8.0 * dt))
	global_position = _pivot
	var want := _dist
	if not get_tree().paused:  # physics cannot be asked while the tree is paused
		_cast.transform = Transform3D(Basis(), _pivot)
		_cast.motion = Basis.from_euler(Vector3(pitch, yaw, 0)).z * LENGTH
		want = get_world_3d().direct_space_state.cast_motion(_cast)[0] * LENGTH
	_dist = want if want < _dist else lerpf(_dist, want, 1.0 - exp(-6.0 * dt))
	_shake = move_toward(_shake, 0.0, dt * 1.6)
	var now := Time.get_ticks_msec() * .001
	var b := Basis.from_euler(Vector3(pitch + _shake * .10 * sin(now * 61.0), yaw + _shake * .10 * sin(now * 47.0), 0))
	camera.global_transform = Transform3D(b, _pivot + b.z * _dist)
	camera.fov = lerpf(camera.fov, 76.0 if hero.sprinting else 70.0, 1.0 - exp(-5.0 * dt))
	hero.body.visible = _dist > .75
	RenderingServer.global_shader_parameter_set("in_the_way", maxf(0.0, _dist - .9) if camera.current else 0.0)
