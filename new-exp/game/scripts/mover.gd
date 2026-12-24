extends AnimatableBody3D
## A platform whose place depends only on its own clock, so the rewind can turn the clock back.

var a := Vector3.ZERO
var b := Vector3.ZERO
var period := 6.0
var clock := 0.0

func _ready() -> void:
	add_to_group("mover")
	sync_to_physics = false
	shift(0.0)

func _physics_process(dt: float) -> void:
	shift(dt)

func shift(dt: float) -> void:
	clock += dt
	position = a.lerp(b, .5 - .5 * cos(clock * TAU / period))
