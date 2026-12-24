class_name KitHook
extends KitPart
## The rope: finding a target, the throw, the pull, and drawing the rope.

var _stuck := 0.0
var wait := 0.0  # until an enemy can be hooked again
var _thrown := 0.0  # time since the hook left the hand
var _rope: MeshInstance3D

func ready() -> void:
	_rope = MeshInstance3D.new()
	_rope.mesh = ImmediateMesh.new()
	_rope.top_level = true
	_rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d9b56a")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rope.material_override = m
	k.add_child(_rope)
	k.body.hook_on_belt(k.world.rope)

func find() -> Node3D:
	if k.cam == null or not k.world.rope:
		return null
	var from: Vector3 = k.cam.eye()
	var look: Vector3 = k.cam.look()
	var best: Node3D
	var best_a := deg_to_rad(20)
	for n: Node3D in k.get_tree().get_nodes_in_group("hook"):
		if n.has_method("hookable") and not n.hookable():
			continue
		var p := point(n)
		if p.distance_to(k.global_position + Vector3.UP) > Game.stat("hook_range") or p.distance_to(k.global_position + Vector3.UP) < 1.8:
			continue
		var a := look.angle_to(p - from)
		if a < best_a:
			var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP * 1.3, p, 1)
			var hit := k.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or hit.position.distance_to(p) < .5:
				best = n
				best_a = a
	return best

func point(n: Node3D) -> Vector3:
	return n.global_position + (Vector3.UP * .9 if n.is_in_group("enemy") else Vector3.ZERO)

func start() -> bool:
	k.hook_target = find()
	if k.hook_target == null or k.hook_target.is_in_group("enemy") and wait > 0.0 or not k.spend("hook"):
		k.hook_target = null
		return false
	k._stop_drinking()
	k.go("hook")
	k.acted.emit("hook", k.forward())
	var d := point(k.hook_target) - k.global_position
	k.yaw = atan2(d.x, d.z)
	_stuck = 0.0
	_thrown = 0.0
	k.body.play(k.body.pick("hook_throw"), .05, 1.35, true, .06)
	k.Game_sound("throw")
	return true

func step(dt: float) -> void:
	if not is_instance_valid(k.hook_target) or k.t > 2.0:
		k.go("move")
		return
	var p := point(k.hook_target)
	var goal := p - Vector3.UP * (1.75 if not k.hook_target.is_in_group("enemy") else .9)
	var d := goal - k.global_position
	k.body.plant = 0.0 if k.t > .2 else k.body.plant
	k.body.look_at_point = p
	if k.t < .20:  # the throw itself; the hook leaves the hand at .16
		k.velocity = k.velocity.move_toward(Vector3.ZERO, 40.0 * dt)
		k.move_and_slide()
		return
	_thrown += dt
	var fly := p.distance_to(k.global_position) / 90.0
	if _thrown < fly:
		return
	if not k.body.base.name.begins_with("hook_pull"):
		k.body.play(k.body.pick("hook_pull"), .10)
		k.Game_sound("catch")
	var speed: float = Game.stat("hook_pull")
	k.velocity = d.normalized() * minf(speed, d.length() / dt)
	var before := k.global_position
	k.move_and_slide()
	_stuck = _stuck + dt if k.global_position.distance_to(before) < speed * dt * .25 else 0.0
	var foe := k.hook_target.is_in_group("enemy")
	if d.length() < (1.5 if foe else .9) or _stuck > .12:
		var out := Vector3(d.x, 0, d.z).normalized() * 4.0
		if foe:
			wait = Game.stat("hook_wait")
			if Game.stat("hook_damage") > 0.0:
				k.hook_target.take_hit(Game.stat("hook_damage"), 0, k.global_position, 0.0, false)
			out = Vector3.ZERO
		k.velocity = out + Vector3.UP * (4.0 if foe else 8.0)
		k._dash_air = true
		k._air_hit = true
		k._air_jumps = 0
		k.wall.rested()
		k._coyote = 9.0
		k._jumping = false
		k._peak = k.global_position.y
		k._air_clip = ""
		end()
		k.state = "move"
		k.t = 0.0
		k.floor_snap_length = 0.0
		k.body.play(k.body.pick("air_jump" if not foe else "rise"), .08, 1.0, true)
		k._air_clip = "air_jump" if not foe else "rise"

func end() -> void:
	k.hook_target = null
	k.body.hook_on_belt(k.world.rope)
	(_rope.mesh as ImmediateMesh).clear_surfaces()

func draw() -> void:
	k.body.hook_on_belt(false)
	var im: ImmediateMesh = _rope.mesh
	im.clear_surfaces()
	_rope.global_transform = Transform3D.IDENTITY
	var a := k.body.hand("l")
	var p := point(k.hook_target)
	var far := clampf((_thrown + .04) * 90.0 / maxf(1.0, p.distance_to(a)), 0.0, 1.0)
	var b := a.lerp(p, far)
	var side := (b - a).cross(Vector3.UP).normalized()
	if side.length() < .5:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := a
	for i in range(1, 15):
		var u := i / 14.0
		var c := a.lerp(b, u) + side * sin(u * 16.0 - k.t * 40.0) * .18 * (1.0 - far) * u + Vector3.UP * -.25 * sin(u * PI) * (1.0 - minf(1.0, _thrown * 3.0))
		for w: Vector3 in [side * .018, side.cross((b - a).normalized()) * .018]:
			for v: Vector3 in [last - w, last + w, c + w, last - w, c + w, c - w]:
				im.surface_add_vertex(v)
		last = c
	for q in 3:  # the barbs
		var r := (side * cos(q * TAU / 3) + side.cross((b - a).normalized()) * sin(q * TAU / 3)) * .10
		var n := (b - a).normalized() * .10
		for v: Vector3 in [b, b + n * .3, b + r - n]:
			im.surface_add_vertex(v)
	im.surface_end()
