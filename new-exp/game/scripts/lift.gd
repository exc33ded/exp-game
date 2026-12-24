class_name KelpLift
extends AnimatableBody3D
## Kelp lift: a raft of gas bladders tied down by its stalk. Cut the stalk and it rises with whatever stands on it,
## waits, and sinks back. Its height depends only on its own clock, so the rewind can turn it back.

const RISE := 3.0
const HOLD := 5.0           # so 8 s after the cut it is on its way back
const SINK := 3.0

var high := 6.3             # how far it goes up
var u := -1.0               # seconds since the cut; below 0 it is tied down
var foot := Vector3.ZERO
var _tether: Node3D

func _ready() -> void:
	add_to_group("mover")
	sync_to_physics = false
	foot = position
	shift(0.0)

func _physics_process(dt: float) -> void:
	shift(dt)

func tied() -> bool:
	return u < 0.0 or u > RISE + HOLD + SINK

func cut() -> bool:
	if not tied():
		return false
	u = 0.0
	return true

func shift(dt: float) -> void:
	if u >= 0.0:
		u += dt
		if u < 0.0 or u > RISE + HOLD + SINK + 6.0:   # kept a while longer, in case Kit rewinds
			u = -1.0
	var h := 0.0
	if u >= 0.0:
		h = high * smoothstep(0.0, RISE, u) * (1.0 - smoothstep(RISE + HOLD, RISE + HOLD + SINK, u))
	position = foot + Vector3.UP * h
	if _tether:
		_tether.visible = tied()
