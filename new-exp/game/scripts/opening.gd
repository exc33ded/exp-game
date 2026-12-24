class_name Opening
extends Film
## The film before a new game: Longberth itself, ending behind Kit where play begins (docs/lore.md section 10).

# seconds, eye from, looking at, eye to, looking at, [[when, who, what]]
const SHOTS := [
	[6.0, Vector3(0, 60, -20), Vector3(0, 60, -120), Vector3(0, 60, -20), Vector3(0, 60, -120), [[1.2, "A girl's voice", "Hold my hand. Don't look at it. Look at me."]]],
	[9.5, Vector3(34, 92, -8), Vector3(6, 84, -120), Vector3(24, 24, -34), Vector3(-4, 22, -120), [[1.0, "", "Three hundred years ago the sea came back for Corrin Harbour, as one wave. It was stopped as it was about to fall."], [6.6, "", "It is still there."]]],
	[8.0, Vector3(46, 26, -44), Vector3(4, 8, -4), Vector3(30, 13, -31), Vector3(2, 6, -4), [[.6, "", "People live underneath it now. In Longberth nobody has ever felt a drop of water fall from it."], [5.8, "", "Until this morning."]]],
	[6.5, Vector3(15.9, 10.9, 2.5), Vector3(18.3, 9.2, .1), Vector3(16.6, 10.3, 1.8), Vector3(18.4, 9.1, 0), [[.5, "", "Kit Sallow, rope-runner. Found under the wave as a child, with half a ticket in one hand."]]],
	[8.0, Vector3(3.4, 5.9, .9), Vector3(-1.0, 5.2, 4.2), Vector3(2.3, 5.6, 1.7), Vector3(-1.2, 5.3, 4.3), [[.5, "Osk Tarrant", "Nobody panic. It is a drip."], [3.0, "Pim Ferrow", "It's never dripped before."], [5.4, "Osk Tarrant", "Then it is a new drip."]]],
	[8.0, Vector3(-14.0, 9.9, 2.2), Vector3(-14.8, 9.1, 6.0), Vector3(-14.3, 9.8, 2.7), Vector3(-14.9, 9.2, 6.0), [[.5, "Kit", "Where's the light?"], [2.5, "Hesper Quill", "That's the thing. It left."], [5.0, "Kit", "Dorrit went out there three days ago."]]],
	[6.5, Vector3(2.2, 5.9, 5.6), Vector3(4.4, 3.8, 8.2), Vector3(2.7, 5.7, 6.0), Vector3(4.3, 3.7, 8.3), [[.5, "", "Nobody answers. Dorrit's bed is made. Her spare rope is still here."], [4.2, "Marrin Oake", "She owes me for a hook."]]],
	[6.0, Vector3(8.6, 10.6, -4.6), Vector3(13.5, 9.3, 0), Vector3(9.4, 10.2, -4.2), Vector3(13.5, 9.3, 0), []],
]

var _flash := 0.0
var _drop: MeshInstance3D

func _shots() -> Array:
	return SHOTS

func _ready() -> void:
	deaf = 0.0
	super()
	world.cam.pitch = -.18
	world.cam.yaw = wrapf(_back_yaw + PI, -PI, PI)

func _stage(i: int) -> void:
	match i:
		0:
			world.sound("bell", SHOTS[0][1], .5, -4.0)
		1:
			_flash = 1.0
		3:
			put(Vector3(18.4, 9.0, .62), PI, "die", 1.0)
			_fall_drop(Vector3(18.42, 9.35, -.55))
		5:
			put(Vector3(-15.6, 8.0, 5.6), PI - .2, "idle")

func _done() -> void:
	Game.story.opening = true
	Game.store()

## The drop that wakes Kit.
func _fall_drop(to: Vector3) -> void:
	if world.quiet:
		return
	_drop = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = .035
	m.height = .12
	m.material = world._glow(Color("#c9f6f0"))
	_drop.mesh = m
	_drop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_drop.position = to + Vector3.UP * 9.0
	add_child(_drop)
	var tw := _drop.create_tween()
	tw.tween_property(_drop, "position", to, 1.1).set_delay(2.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		world.sound("splash", to, 1.9, -8.0)
		_drop.queue_free())

func _process(dt: float) -> void:
	_flash = move_toward(_flash, 0.0, dt / 1.6)
	super(dt)

func _aim() -> void:
	super()
	var u := clampf(t / shots[shot][0], 0.0, 1.0)
	if shot == SHOTS.size() - 1:        # comes round behind Kit and becomes the player's own view
		var w := world.cam.camera.global_transform
		var v := smoothstep(.30, 1.0, u)
		var mid := _back + Vector3.UP * 1.5
		var a := _camera.global_position - mid
		var b := w.origin - mid
		var out := Vector3(a.x, 0, a.z).normalized().slerp(Vector3(b.x, 0, b.z).normalized(), v) * lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), v)
		var at := mid + out + Vector3.UP * lerpf(a.y, b.y, v)
		var turned := Transform3D(Basis(), at).looking_at(mid).basis.get_rotation_quaternion()
		_camera.global_transform = Transform3D(Basis(turned.slerp(w.basis.get_rotation_quaternion(), v)), at)
		_camera.fov = lerpf(58.0, world.cam.camera.fov, v)

func bar(z: Vector2) -> float:
	return super(z) * (1.0 - smoothstep(.75, 1.0, t / shots[shot][0]) if shot == SHOTS.size() - 1 else 1.0)

func _over(z: Vector2) -> void:
	var hud: Control = world.hud
	if shot == 0:
		_view.draw_rect(Rect2(Vector2.ZERO, z), Color.BLACK)
	elif _flash > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, z), Color(1, 1, 1, _flash))
	if shot == SHOTS.size() - 1:
		var a := smoothstep(.2, 1.0, t) * (1.0 - smoothstep(4.0, 5.2, t))
		_view.draw_string_outline(hud.bold, Vector2(0, z.y * .30), "Beneath the Held Sea", HORIZONTAL_ALIGNMENT_CENTER, z.x, 92, 16, Color(hud.INK, a * .8))
		_view.draw_string(hud.bold, Vector2(0, z.y * .30), "Beneath the Held Sea", HORIZONTAL_ALIGNMENT_CENTER, z.x, 92, Color(hud.PAPER, a))
