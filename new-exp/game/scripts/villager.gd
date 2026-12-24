class_name Villager
extends Node3D
## Somebody who lives in Longberth: stands or sits in one place, looks at Kit, and has something to say.

var id := ""
var called := ""
var lines: Array = []
var clip := "Idle_Loop"
var hero: Node3D
var talking := false
var said := 0               # how many lines Kit has heard

var _home := 0.0
var _ap: AnimationPlayer
var _still := false         # seated and kneeling people turn only their heads

class Look extends SkeletonModifier3D:
	var aim := Vector2.ZERO
	var near := 0.0
	var who: Villager
	func _process_modification_with_delta(dt: float) -> void:
		var sk := get_skeleton()
		var b := sk.find_bone("Head")
		var here := sk.global_transform * sk.get_bone_global_pose(b).origin
		var d: Vector3 = sk.global_transform.basis.inverse() * (who.hero.global_position + Vector3.UP * 1.55 - here)
		var want := Vector2(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		var on := d.length() < 7.0 * who.scale.x and absf(want.x) < 1.5
		near = move_toward(near, 1.0 if on else 0.0, dt * 2.0)
		if on:
			aim = aim.lerp(Vector2(clampf(want.x, -1.1, 1.1), clampf(want.y, -.5, .5)), 1.0 - exp(-dt * 6.0))
		var k := smoothstep(0.0, 1.0, near)
		for part: Array in [["neck_01", .35], ["Head", .65]]:
			var i := sk.find_bone(part[0])
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(Vector3.UP, aim.x * k * part[1]) * Basis(Vector3.RIGHT, -aim.y * k * part[1]) * g.basis
			sk.set_bone_global_pose(i, g)

func _ready() -> void:
	_home = rotation.y
	_still = clip.begins_with("Sit") or clip.begins_with("Fix")
	var m: Node3D = load("res://models/villagers/%s.scn" % id).instantiate()
	add_child(m)
	var sk: Skeleton3D = m.get_node("Skeleton3D")
	_ap = AnimationPlayer.new()
	m.add_child(_ap)
	_ap.add_animation_library("", load("res://models/villagers/clips.res"))
	_ap.playback_default_blend_time = .35
	_ap.play(clip)
	_ap.seek(randf() * 2.0)
	_ap.speed_scale = randf_range(.92, 1.06)
	if scale.x < .9:            # a child: a small body with a larger head
		sk.set_bone_pose_scale(sk.find_bone("Head"), Vector3.ONE * 1.24)
	var look := Look.new()
	look.who = self
	sk.add_child(look)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var b := StaticBody3D.new()
	b.collision_layer = 8     # Kit cannot walk through people; the camera can
	var s := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = .3
	c.height = 1.7
	s.shape = c
	s.position.y = .85
	b.add_child(s)
	add_child(b)

func _process(dt: float) -> void:
	var d := hero.global_position - global_position
	var to := atan2(d.x, d.z) if talking and not _still else _home
	rotation.y = lerp_angle(rotation.y, to, 1.0 - exp(-dt * 5.0))
	var want := clip
	if talking:
		want = "Sitting_Talking_Loop" if clip.begins_with("Sit") else "Idle_Talking_Loop" if not _still else clip
	if _ap.current_animation != want:
		_ap.play(want)

## The next thing to say, or nothing when the talk is over. The first time in order, later the last three again.
func next() -> String:
	if talking and (said == lines.size() or (said > lines.size() and (said - lines.size()) % 2 == 0)):
		talking = false
		if said == lines.size():
			said += 1
		return ""
	talking = true
	var i := said if said < lines.size() else maxi(0, lines.size() - 3) + (said / 2) % mini(3, lines.size())
	said += 1
	return lines[i]
