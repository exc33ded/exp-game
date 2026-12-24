class_name KitCall
extends KitPart
## The hand bell. Kit rings, and the next yellow rope post on the way answers: a far bell sounds from there, the kelp
## bends that way and the post glints. The way is World.route(), so the answer never points through a cliff.

const EVERY := 3.0

var wait := 0.0
var bell: Node3D            # in the left hand while it rings
var target := Vector3.INF   # the post that answered last
var caption := ""           # for those who play without sound (Game.captions)

func ready() -> void:
	var s := Shape.new()
	s.lathe(Vector3.ZERO, [.012, .045, .016, .02, .013, -.055], Color("#6b4527"), 8)
	s.lathe(Vector3(0, -.155, 0), [.056, 0, .050, .012, .036, .05, .030, .08, .012, .10], Color("#d9a441"), 14)
	s.lathe(Vector3(0, -.165, 0), [.0, 0, .013, .008, .013, .02, 0, .03], Color("#7a5a22"), 6)
	var sk := k.body.sk
	var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n)).origin
	var up: Vector3 = (at.call("index_01_l") - at.call("pinky_01_l")).normalized()
	var ahead: Vector3 = (at.call("middle_01_l") - at.call("hand_l")).normalized()
	var palm: Vector3 = (at.call("thumb_03_l") - at.call("middle_01_l")).slide(up).slide(ahead).normalized()
	bell = BoneAttachment3D.new()
	(bell as BoneAttachment3D).bone_name = "hand_l"
	sk.add_child(bell)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = .4
	m.metallic = .3
	var mesh := s.done(m)
	mesh.transform = sk.get_bone_global_rest(sk.find_bone("hand_l")).affine_inverse() * Transform3D(Basis(ahead.cross(up).normalized(), up, ahead).orthonormalized(), at.call("middle_01_l") + palm * .028)
	bell.add_child(mesh)
	bell.visible = false

func step(dt: float) -> void:
	wait = maxf(0.0, wait - dt)
	var u: Dictionary = k.body.upper
	bell.visible = u.name == "ring" and u.t > .22 and u.t < 1.30
	if wait < .2:
		caption = ""

func ring() -> void:
	if wait > 0.0:
		return
	wait = EVERY
	k._stop_drinking()
	k.body.play_upper("ring")
	k.world.hud.learned("ring")
	target = next()
	var w: World = k.world
	for i in 3:
		k.get_tree().create_timer(.55 + .13 * i, false).timeout.connect(func(): w.sound("bell", k.global_position, 2.3, -9.0))
	if target != Vector3.INF:
		k.get_tree().create_timer(1.15, false).timeout.connect(_answer)

## The post after the stretch of the way that Kit is on.
func next() -> Vector3:
	var r: Array = k.world.route()
	if r.is_empty():
		return Vector3.INF
	var best := 0
	var near := INF
	for i in r.size() - 1:
		var d := Geometry3D.get_closest_point_to_segment(k.global_position, r[i], r[i + 1]).distance_to(k.global_position)
		if d < near - .01:
			near = d
			best = i + 1
	while best < r.size() - 1 and r[best].distance_to(k.global_position) < 5.0:
		best += 1
	return r[best]

func _answer() -> void:
	var d := target - k.global_position
	var flat := Vector3(d.x, 0, d.z).normalized()
	k.world.answer(target, flat)
	var a := rad_to_deg(angle_difference(k.cam.yaw + PI, atan2(flat.x, flat.z)))   # left is positive
	caption = "Bell: " + ("ahead" if absf(a) < 22 else "behind" if absf(a) > 158 else ("ahead, " if absf(a) < 68 else "behind, " if absf(a) > 112 else "") + ("left" if a > 0 else "right"))
