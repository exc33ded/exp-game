class_name KitWall
extends KitPart
## Running along a wall that rope-runners have painted (group "wallrun"), and leaping off it.

const LONG := .90           # seconds on the wall
const SPEED := 7.0          # no card changes it
const LEAP := 9.5
const AWAY := 4.6           # and as much along the wall: 6.5 m/s at 45 degrees
const NEAR := 1.05          # catches a wall this far from the middle of Kit, and draws them to it
const LATE := .12           # a leap still counts this long after the run is over

var side := 0.0             # +1: the wall is on Kit's left
var late := 9.0             # time since the run ended by itself
var _used: Array = []       # one run on each wall until Kit has stood somewhere
var _n := Vector3.ZERO
var _along := Vector3.ZERO
var _step := 0.0

func rested() -> void:
	_used.clear()

func _touch(dir: Vector3, far: float) -> Dictionary:
	var from := k.global_position + Vector3.UP * .9
	var h := k.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * far, 1))
	return h if h and h.collider.is_in_group("wallrun") and absf(h.normal.y) < .2 else {}

## Near the top of a jump, moving along a painted wall and not straight at it.
func find() -> bool:
	var flat := Vector3(k.velocity.x, 0, k.velocity.z)
	if k.velocity.y > 2.5 or k.velocity.y < -9.0 or flat.length() < 3.5 or k.wish().length() < .3:
		return false
	var f := flat.normalized()
	for s: float in [1.0, -1.0]:
		var h := _touch(Vector3.UP.cross(f) * s, NEAR)
		if h.is_empty() or h.collider in _used or f.dot(h.normal) < -.72 or f.dot(h.normal) > .25:
			continue
		_n = Vector3(h.normal.x, 0, h.normal.z).normalized()
		_along = (f - _n * f.dot(_n)).normalized()
		_used.append(h.collider)
		side = s
		return true
	return false

func start() -> void:
	k.velocity.y = clampf(k.velocity.y, 1.6, 2.5)
	k.go("wallrun")
	k._stop_drinking()
	k._jumping = false
	k._dash_air = true
	_step = 0.0
	k.floor_snap_length = 0.0
	k.body.play(k.body.pick("wallrun_l" if side > 0.0 else "wallrun_r"), .09)
	k.Game_sound("grab")

func step(dt: float) -> void:
	var up := k.velocity.y - 5.0 * dt
	k.velocity = _along * SPEED - _n * 4.0 + Vector3.UP * up
	k.move_and_slide()
	var fast := Vector3(k.velocity.x, 0, k.velocity.z).dot(_along)
	k.velocity.y = up
	k.yaw = lerp_angle(k.yaw, atan2(_along.x, _along.z), 1.0 - exp(-18.0 * dt))
	k.body.lean = lerpf(k.body.lean, .42 * side, 1.0 - exp(-14.0 * dt))
	k.body.plant = 0.0
	k.body.look_at_point = k.global_position + _along * 6.0 + Vector3.UP * 1.6
	_step -= dt
	if _step <= 0.0:
		_step = .23
		k.Game_sound("step")
		k.world.puff(k.global_position - _n * .25, 3)
	if k._buffer <= k.BUFFER and k.t > .06:
		leap()
	elif k.t >= LONG or fast < 3.0 or k.is_on_floor() or k.wish().dot(_along) < -.3 or _touch(-_n, NEAR + .1).is_empty():
		k.velocity = _along * SPEED + Vector3.UP * minf(up, 0.0)
		k._coyote = 9.0
		k._peak = k.global_position.y
		late = 0.0
		k.go("move")
		k._air_clip = "fall"

func leap() -> void:
	late = 9.0
	k._buffer = 9.0
	k.go("move")
	k.velocity = (_along + _n) * AWAY + Vector3.UP * LEAP
	k.yaw = atan2(k.velocity.x, k.velocity.z)
	k._jumping = false          # a leap off a wall is always a full one
	k._coyote = 9.0
	k._peak = k.global_position.y
	k._air_clip = "air_jump"
	k.body.play(k.body.pick("air_jump"), .06, 1.0, true)
	k.world.puff(k.global_position - _n * .25 + Vector3.UP * .3, 8)
	k.Game_sound("jump")
