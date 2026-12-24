class_name KitLedge
extends KitPart
## Catching an edge, hanging from it and climbing up.

var held := {}  # the edge in the hands: n = normal, on = its body, edge = the point on it
var _push := 0.0  # time spent pressing towards the ledge

func find(reach_up: float) -> bool:
	var space := k.get_world_3d().direct_space_state
	var w := k.wish()
	var f := w.normalized() if w.length() > .2 else k.forward()
	if f.dot(k.forward()) < .2:
		return false
	for out: float in [k.LEDGE_OUT, .42]:
		var from := k.global_position + f * out + Vector3.UP * (reach_up + .001)
		var down := PhysicsRayQueryParameters3D.create(from, k.global_position + f * out + Vector3.UP * .9, 1)
		var top := space.intersect_ray(down)
		if top.is_empty() or top.normal.y < .8:
			continue
		var y: float = top.position.y
		var over := PhysicsRayQueryParameters3D.create(Vector3(k.global_position.x, y + .12, k.global_position.z), Vector3(from.x, y + .12, from.z), 1)
		if not space.intersect_ray(over).is_empty():
			continue
		var at := Vector3(k.global_position.x, y - .08, k.global_position.z)
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + f * (out + .1), 1))
		if wall.is_empty() or absf(wall.normal.y) > .35:
			continue
		var n: Vector3 = Vector3(wall.normal.x, 0, wall.normal.z).normalized()
		if n.dot(f) > -.6:
			continue
		var c: Node3D = wall.collider
		held = {"n": n, "on": c, "edge": c.global_transform.affine_inverse() * Vector3(wall.position.x, y, wall.position.z)}
		return true
	return false

func spot() -> Vector3:
	var e: Vector3 = held.on.global_transform * held.edge
	return e + held.n * KitBody.LEDGE.y - Vector3.UP * KitBody.LEDGE.x

func grab() -> void:
	k.go("hang")
	_push = 0.0
	k._buffer = 9.0
	k._dash_air = true
	k._air_hit = true
	k._air_jumps = 0
	k.wall.rested()
	k._dir = k.global_position
	k.velocity = Vector3.ZERO
	k.yaw = atan2(-held.n.x, -held.n.z)
	k.body.lean = 0.0
	k.body.pitch = 0.0
	k.body.plant = 0.0
	k.body.look_at_point = Vector3.INF
	k.body.play("ledge_hang", .09)
	k.Game_sound("grab")

func hang(_dt: float) -> void:
	if not is_instance_valid(held.on):
		k.go("move")
		return
	k.global_position = k._dir.lerp(spot(), smoothstep(0.0, 1.0, k.t / .09))
	k.body.plant = 0.0
	_push = _push + _dt if k.wish().dot(held.n) < -.6 else 0.0
	if (k._buffer <= k.BUFFER or _push > .28) and k.t > .06:
		if _find_room():
			k._buffer = 9.0
			k.go("climb")
			k.body.play("ledge_climb", .05, 1.24, true)
			return
	if k.t > .12 and k.wish().dot(held.n) > .5:
		k._regrab = .35
		k._peak = k.global_position.y
		k.velocity = held.n * 1.5
		k.go("move")
		k._air_clip = "fall"

## Somewhere to stand on top: straight ahead, else a little along the edge. Moves the hands there.
func _find_room() -> bool:
	var space := k.get_world_3d().direct_space_state
	var along: Vector3 = held.n.cross(Vector3.UP)
	var q := PhysicsShapeQueryParameters3D.new()
	var slim := CapsuleShape3D.new()  # a hair thinner than Kit, so that a post beside them does not count
	slim.radius = k.RADIUS - .05
	slim.height = k.TALL - .05
	q.shape = slim
	q.collision_mask = 1 | 8
	var edge: Vector3 = held.on.global_transform * held.edge
	for side: float in [0.0, .2, -.2, .4, -.4, .6, -.6]:
		var e: Vector3 = edge + along * side
		var on: Vector3 = e - held.n * .62
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(on + Vector3.UP * .5, on + Vector3.DOWN * .3, 1))
		if side == 0.0 and top.is_empty():  # a narrow beam: the middle of the feet is enough
			on = e - held.n * .3
			top = space.intersect_ray(PhysicsRayQueryParameters3D.create(on + Vector3.UP * .5, on + Vector3.DOWN * .3, 1))
		if top.is_empty():
			continue
		q.transform = Transform3D(Basis.IDENTITY, Vector3(e.x, top.position.y, e.z) - held.n * .62 + Vector3.UP * (k.TALL / 2 + .06))
		if space.intersect_shape(q, 1).is_empty():
			held.edge = held.on.global_transform.affine_inverse() * e
			return true
	return false

func climb(_dt: float) -> void:
	var p := clampf(k.t * 1.24 / k.body.length("ledge_climb"), 0.0, 1.0)
	var r := KitBody.climb_root(p)
	k.global_position = spot() + Vector3.UP * r.x - held.n * r.y
	k.velocity = Vector3.ZERO
	if p >= 1.0:
		k._peak = k.global_position.y
		k._coyote = 0.0
		k.go("move")
		k.floor_snap_length = .32
		k.body.plant = .3
