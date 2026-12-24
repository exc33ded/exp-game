extends Node3D
## A Bilge Urchin's spine. A parry sends it back.

var v := Vector3.ZERO
var dmg := 3.4
var hero: Kit
var world: Node3D
var back := false
var from: Node
var _t := 0.0

func _ready() -> void:
	add_to_group("spine")
	if v:
		look_at(global_position + v, Vector3.UP if absf(v.normalized().y) < .99 else Vector3.RIGHT)

func _physics_process(dt: float) -> void:
	_t += dt
	var to := global_position + v * dt
	if _t > 1.6 or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 1)).is_empty():
		world.sparks(global_position, 4, Color("#e9b7c8"))
		queue_free()
		return
	global_position = to
	if back:
		for e: Enemy in get_tree().get_nodes_in_group("enemy"):
			if e.alive() and e.global_position.distance_to(global_position) < 1.0:
				e.take_hit(14.0, 5.0, global_position - v, .3, true)
				queue_free()
				return
	elif global_position.distance_to(hero.global_position + Vector3.UP * clampf(global_position.y - hero.global_position.y, .2, hero._cap.height - .1)) < .45:
		# the three spines are one volley, so being hit by the first must not shield Kit from the rest
		if hero.volley == from and hero.invuln > .2 and hero.state in ["hurt", "move"]:
			hero.health = maxf(1.0, hero.health - dmg * Game.stat("taken"))
			hero.health_changed.emit()
			queue_free()
			return
		match hero.take_hit(dmg, global_position - v):
			"parried":
				back = true
				v = -v * 1.5
				look_at(global_position + v)
			"hit":
				hero.volley = from
				if is_instance_valid(from):
					from._worked = true
				queue_free()
