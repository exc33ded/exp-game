extends Walker
## Drowned Sailor: a skeleton with a cutlass. Special: a long leap.

func _init() -> void:
	_far_special = "leap"

func _launch() -> void:
	_anim("chop")
	velocity.y = 8.1

## .54 s in the air.
func _special(dt: float, _flat: Vector3, _dist: float) -> void:
	var go := _goal - global_position
	go.y = 0
	velocity = Vector3(go.x, 0, go.z) / maxf(.54 - t, dt) + Vector3.UP * (velocity.y - 30.0 * dt) if t < .54 else Vector3(0, velocity.y - 30.0 * dt, 0)
	move_and_slide()
	if t > .2 and is_on_floor():
		_blast(SPECIAL.leap[2])
		world.ring(global_position, SPECIAL.leap[2])
		world.sound("slam", global_position)
		_kick_v.x += 3.0
		_to("recover")
