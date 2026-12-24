class_name Film
extends Node
## A short scene played in the real place and seen by its own camera: black bars, words on a ticket, Kit out of the player's hands.
## Any new key or click goes on to the next picture; kept down, it ends the film. What a film gives (_done) it also gives when skipped.
## Each film says its pictures in _shots(), who stands where in _stage(), and may draw over them in _over().

const BAR := .115           # share of the height taken by each black bar
const LEAVE := .8           # keep a key down this long to end it all

var world: World
var shots: Array = []       # seconds, eye from, looking at, eye to, looking at, [[when, who, what]]
var shot := -1
var t := 0.0
var still := false          # the world stands while it runs
var deaf := .8              # whoever is running or fighting does not skip it by accident

var _camera: Camera3D
var _view: Control
var _held := -1.0           # how long the key has been down, or -1
var _back := Vector3.ZERO   # where Kit was, and facing where
var _back_yaw := 0.0

func _shots() -> Array:
	return []

func _stage(_i: int) -> void:
	pass

func _over(_z: Vector2) -> void:
	pass

func _done() -> void:
	pass

func _ready() -> void:
	world = get_parent()
	shots = _shots()
	var h := world.hero
	_back = h.global_position
	_back_yaw = h.yaw
	h.set_physics_process(false)
	h.target = null
	h.invuln = 99.0
	world.cam.set_process_unhandled_input(false)
	world.hud.film = self
	if still:
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 400
	add_child(_camera)
	_camera.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_view = Control.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	layer.add_child(_view)
	next()

func next() -> void:
	shot += 1
	t = 0.0
	if shot >= shots.size():
		finish()
		return
	_home()
	_stage(shot)
	_aim()

func _home() -> void:
	put(_back, _back_yaw, "idle" if world.hero.is_on_floor() else "fall")

## Stands Kit somewhere, in the first or (at = 1) the last pose of a clip.
func put(at: Vector3, yaw: float, clip: String, pose := 0.0) -> void:
	var h := world.hero
	h.global_position = at
	h.yaw = yaw
	h.rotation.y = yaw
	h.reset_physics_interpolation()
	h.body.play(clip, 0.0, 1.0, true, h.body.length(clip) * pose)

func finish() -> void:
	shot = shots.size()
	set_process(false)
	var h := world.hero
	_home()
	world.cam.snap()
	world.cam.camera.make_current()
	world.cam.set_process_unhandled_input(true)
	await get_tree().physics_frame      # the key that ended the film is not a jump
	await get_tree().physics_frame
	h.set_physics_process(true)
	h.invuln = .5
	world.hud.film = null
	if still:
		get_tree().paused = false
	_done()
	queue_free()

func _process(dt: float) -> void:
	t += dt
	deaf -= dt
	if _held >= 0.0:
		_held += dt
		if _held >= LEAVE:
			finish()
			return
	if t >= shots[shot][0]:
		next()
	else:
		_aim()
	_view.queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton) or e.is_echo() or shot >= shots.size():
		return
	get_viewport().set_input_as_handled()
	if not e.is_pressed():
		_held = -1.0
	elif deaf <= 0.0:
		_held = 0.0
		next()

func _aim() -> void:
	var s: Array = shots[shot]
	var u := clampf(t / s[0], 0.0, 1.0)
	var k := smoothstep(0.0, 1.0, u) * .6 + u * .4
	_camera.fov = 58.0
	_camera.global_transform = Transform3D(Basis(), s[1].lerp(s[3], k)).looking_at(s[2].lerp(s[4], k))

# ---------- bars, words ----------

func line() -> Array:
	var now: Array = []
	for l: Array in shots[shot][5]:
		if t >= l[0]:
			now = l
	return now

func bar(z: Vector2) -> float:
	return z.y * BAR

func _draw_view() -> void:
	if shot >= shots.size() or world.hud._menu and shot == 0:     # the wave stands behind the title ticket
		return
	var c := _view
	var hud: Control = world.hud
	var z := c.size
	_over(z)
	var b := bar(z)
	c.draw_rect(Rect2(0, 0, z.x, b), Color.BLACK)
	c.draw_rect(Rect2(0, z.y - b, z.x, b), Color.BLACK)
	var l := line()
	if l:
		var wide := 860.0
		var high: float = hud.plain.get_multiline_string_size(l[2], HORIZONTAL_ALIGNMENT_LEFT, wide - 60, 28).y
		var top := 52.0 if l[1] else 18.0       # room for the name
		var r := Rect2((z.x - wide) / 2, z.y - 34 - high - top, wide, high + top + 20)     # low, on the black bar, off the people
		hud._ticket(c, r)
		c.draw_string(hud.type, r.position + Vector2(30, 36), l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, hud.RED)
		c.draw_multiline_string(hud.plain, r.position + Vector2(30, top + 24), l[2], HORIZONTAL_ALIGNMENT_LEFT, wide - 60, 28, 3, hud.INK)
	c.draw_string(hud.type, Vector2(z.x - 450, z.y - 28), "Any key: next      Hold: skip the film", HORIZONTAL_ALIGNMENT_RIGHT, 430, 18, Color(hud.PAPER, .55))
	if _held > .15:
		c.draw_rect(Rect2(z.x - 230, z.y - 16, 200 * minf(1.0, _held / LEAVE), 4), hud.PAPER)
