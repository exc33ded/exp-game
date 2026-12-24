class_name Bridge
extends StaticBody3D
## A rope bridge that gives way under whoever is slow. A run is too slow; a sprint just catches the far edge: fall, rewind, try again.
## Everything depends on one clock, so the rewind puts it together again.

const GIVE := .85          # seconds from the first step to the fall
const LONG := 10.0

var u := -1.0
var hero: Kit
var _planks: Array[Node3D] = []
var _shape: CollisionShape3D

func _ready() -> void:
	add_to_group("mover")
	for c in get_children():
		if c is CollisionShape3D:
			_shape = c

func add_plank(m: Node3D) -> void:
	m.set_meta("at", m.position)
	_planks.append(m)
	add_child(m)

func broken() -> bool:
	return u >= GIVE

func _physics_process(dt: float) -> void:
	if u < 0.0:
		var d := to_local(hero.global_position)
		if absf(d.x) < 1.4 and absf(d.z) < LONG / 2 - .2 and d.y > -.3 and d.y < .4:
			u = 0.0
			hero.world.sound("guard", global_position, .7)
	else:
		shift(dt)
		if u >= GIVE and u - dt < GIVE:
			hero.world.sound("break", global_position, .8)
			hero.world.puff(global_position, 14)

func shift(dt: float) -> void:
	if u < 0.0:
		return
	u += dt
	_shape.disabled = u >= GIVE
	for i in _planks.size():
		var at: Vector3 = _planks[i].get_meta("at")
		var f := maxf(0.0, u - GIVE - .025 * absf(i - _planks.size() * .5))
		var shiver := sin(u * 60.0 + i) * .02 * clampf(u, 0, 1) if u < GIVE else 0.0
		_planks[i].position = at + Vector3(0, shiver - minf(13.0 * f * f, 4.6 + (i % 3) * .06), 0)
		_planks[i].rotation = Vector3(sin(i * 2.3), sin(i * 5.1) * .5, sin(i * 3.7)) * minf(f * 1.6, .9) * Vector3(.35, 1, .35)
	if u < 0.0:
		u = -1.0
