extends Control
## Ferry-ticket interface: health, broth, rewind stamps, level-up cards and the pause ticket.

const PAPER := Color("#ecdcb6")
const INK := Color("#2c231a")
const RED := Color("#b93a26")
const BLUE := Color("#22597a")
const PICTURE := Color("#1d4058")
const KIND_ICON := {"Defence": "door", "Attack": "blade", "Movement": "boot", "Healing": "flask", "Hook": "hook", "Rewind": "clock"}

var world: Node3D
var bold: Font = load("res://fonts/ZillaSlab-Bold.ttf")
var plain: Font = load("res://fonts/ZillaSlab-Medium.ttf")
var type: Font = load("res://fonts/SpecialElite-Regular.ttf")

var _shown_hp := 100.0
var _hurt := 0.0
var _cards: Control
var _menu: Control
var _live: Control
var _tint: ColorRect
var _hook_at: Node3D
var _bars := {}            # enemy: the health its bar still shows
const KEYS_SHOWN := [["dash", "roll, hold to sprint"], ["light", "strike"], ["heavy", "heavy blow"], ["parry", "parry a gold sign"], ["hook", "throw the rope"], ["rewind", "hold: take it back"], ["ring", "hand bell: the way answers"]]
static var show_keys := false   # the list of keys, switched on in the pause menu
var film: Film             # a scene, while it runs
var clocks_from := -9999   # when the clocks appeared, one by one
var _learned := {}         # move: how often it was used
var _hit_ago := 99.0       # seconds since Kit was hurt
var _refuse := 0.0         # the clocks shake red: no charge left
var _full := 3             # whole clocks at the last look
var _filled := 0.0         # a clock has just filled

func learned(what: String) -> void:
	_learned[what] = _learned.get(what, 0) + 1

var _note := ""
var _note_t := 0.0
var _note_col := INK

## A short line that goes away by itself: what a fall cost, why a move was refused.
func notice(text: String, time := 2.5, col := INK) -> void:
	_note = text
	_note_col = col
	_note_t = time

var hands_off := false     # tests and pictures leave the player's mouse alone

func _ready() -> void:
	hands_off = world.quiet or not OS.get_cmdline_user_args().is_empty()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_tint = ColorRect.new()
	_tint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_tint.mouse_filter = MOUSE_FILTER_IGNORE
	_tint.color = Color(0, 0, 0, 0)
	add_child(_tint)
	_live = Control.new()
	_live.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_live.mouse_filter = MOUSE_FILTER_IGNORE
	_live.draw.connect(_draw_live)
	add_child(_live)
	Game.offer_ready.connect(show_cards)
	world.hero.hurt_taken.connect(func():
		_hurt = 1.0
		_hit_ago = 0.0)
	world.hero.acted.connect(func(what: String, _d: Vector3): _learned[what] = _learned.get(what, 0) + 1)
	if not hands_off:
		if not Game.started:   # a waiting card is shown when the player presses Play
			Game.started = true
			show_menu(true)

func _process(dt: float) -> void:
	# while nothing is open the mouse turns the view, however the game got here
	if not hands_off and _menu == null and _cards == null and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var h: Kit = world.hero
	_shown_hp = move_toward(_shown_hp, h.health, dt * 60.0)
	_hurt = move_toward(_hurt, 0.0, dt * 2.5)
	_note_t -= dt
	_refuse = move_toward(_refuse, 0.0, dt * 1.6)
	_filled = move_toward(_filled, 0.0, dt * 1.2)
	_hit_ago = 99.0 if Game.rewinding else _hit_ago + (0.0 if get_tree().paused else dt)
	var whole := floori(h.charges + .0001)
	if whole > _full:
		_filled = 1.0
	_full = whole
	var c := Color(RED, _hurt * .22)
	if Game.rewinding:
		c = Color(.25, .45, .55, .20)
	elif h._dying > 0.0:
		c = Color(.12, .02, .02, .55)
	elif h.cam and h.cam.eye().y < world.water_at(h.cam.eye()):
		c = Color(.02, .30, .34, .28)
	_tint.color = c
	if Engine.get_process_frames() % 4 == 0:
		_hook_at = h.hook.find() if not get_tree().paused and h.state in ["move", "hook"] else null
	_live.visible = _menu == null and _cards == null and film == null
	_live.queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if _cards and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_3:
			_take(e.physical_keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_ESCAPE and not (film and film.still) and _cards == null and not Game.rewinding and world.hero._dying <= 0.0:
			if _menu:
				_resume()
			else:
				show_menu(false)
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not (film and film.still) and _menu == null and _cards == null and is_inside_tree() and not hands_off and not Game.rewinding and world.hero and world.hero._dying <= 0.0:
		show_menu(false)

# ---------- drawing ----------

## A torn ticket: scalloped left edge, square right edge.
func _ticket(c: Control, r: Rect2, col := PAPER) -> void:
	var p := PackedVector2Array()
	var n := maxi(3, int(r.size.y / 13))
	var s := r.size.y / n
	for i in n:
		for k in 5:
			var a := -PI / 2 + PI * k / 4
			p.append(Vector2(r.position.x + cos(a) * s * .32, r.position.y + s * (i + .5) + sin(a) * s * .36))
	p.append(r.end)
	p.append(Vector2(r.end.x, r.position.y))
	var sh := PackedVector2Array()
	for v in p:
		sh.append(v + Vector2(4, 6))
	c.draw_colored_polygon(sh, Color(0, 0, 0, .28))
	c.draw_colored_polygon(p, col)

func _dash_line(c: Control, a: Vector2, b: Vector2) -> void:
	c.draw_dashed_line(a, b, Color("#a8946a"), 2.5, 8.0)

func _draw_live() -> void:
	var c := _live
	var h: Kit = world.hero
	var size_ := c.size
	# health ticket
	c.draw_set_transform(Vector2(40, size_.y - 186), deg_to_rad(-1.6))
	_ticket(c, Rect2(0, 0, 432, 142))
	c.draw_string(type, Vector2(24, 30), "Passage for one", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
	c.draw_string(type, Vector2(280, 30), "%d of %d" % [ceili(h.health), roundi(Game.stat("max_health"))], HORIZONTAL_ALIGNMENT_RIGHT, 132, 19, INK)
	_dash_line(c, Vector2(20, 41), Vector2(414, 41))
	var top := Game.stat("max_health")
	for i in 10:
		var r := Rect2(24 + i * 39.2, 54, 33, 33)
		c.draw_rect(r, Color("#d3bf90"))
		var full := clampf(h.health / top * 10.0 - i, 0, 1)
		var old := clampf(_shown_hp / top * 10.0 - i, 0, 1)
		if old > full:
			c.draw_rect(Rect2(r.position, Vector2(r.size.x * old, r.size.y)), Color("#e79a55"))
		if full > 0.0:
			c.draw_rect(Rect2(r.position, Vector2(r.size.x * full, r.size.y)), RED)
		if full <= 0.0:  # punched
			c.draw_circle(r.get_center(), 9, Color(INK, .75))
	# stamina: a strip that is used up by blows, rolling, sprinting, parrying and the rope
	var breath := h.stamina / Kit.STAMINA
	var green := Color("#2f7d5b") if not h.winded else Color("#c07a1c")
	c.draw_string(type, Vector2(24, 116), "Winded" if h.winded else "Stamina", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, RED if h.tired > 0.0 else INK)
	var strip := Rect2(112, 101, 298, 18)
	c.draw_rect(strip, Color("#d3bf90"))
	c.draw_rect(Rect2(strip.position, Vector2(strip.size.x * breath, strip.size.y)), green)
	if h.tired > 0.0:
		c.draw_rect(strip.grow(3), Color(RED, h.tired), false, 4)
	# broth and rewind stamps
	c.draw_set_transform(Vector2(492, size_.y - 143), deg_to_rad(1.4))
	var has := Game.owns("rewind")
	_ticket(c, Rect2(0, 0, 300, 98) if has else Rect2(172, 0, 128, 98))
	var open := h.rewind.rest()      # what is left of the charge in use: its clock empties as time runs back
	for i in clampi((Time.get_ticks_msec() - clocks_from) / 450, 0, 3) if has else 0:
		var at := Vector2(44 + i * 50 + sin(_refuse * 40.0) * 6.0 * _refuse, 33)
		var used := open > 0.0 and i == _full
		var k := open if used else clampf(h.charges - i + (1.0 if open > 0.0 and i > _full else 0.0), 0, 1)
		var col := RED if _refuse > 0.0 else Color("#d08a12") if used else BLUE
		if _filled > 0.0 and i == _full - 1:
			c.draw_circle(at, 20 + 8 * _filled, Color(Color("#e8b030"), _filled))
		c.draw_arc(at, 20, 0, TAU, 32, Color(col, .35), 3, true)
		if k > 0.0:
			c.draw_arc(at, 20, -PI / 2, -PI / 2 + TAU * k, 32, col, 4, true)
		if k >= 1.0:
			c.draw_line(at, at + Vector2(0, -13), col, 3.5, true)
			c.draw_line(at, at + Vector2(9, 4), col, 3.5, true)
	if has:
		_cap(c, Vector2(24, 62), Lesson.key("rewind"), 24)
		c.draw_string(type, Vector2(56, 81), "rewind" if h.charges >= 3.0 else "next in %d s" % wait_for_charge(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, RED if _refuse > 0.0 else INK)
	if has:
		c.draw_line(Vector2(184, 14), Vector2(184, 84), Color("#a8946a"), 2.5)
	var full := Color(INK, 1.0 if h.broth else .35)
	_icon(c, "flask", Vector2(218, 34), 32, full)
	c.draw_string(bold, Vector2(238, 44), "x%d" % h.broth, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, full)
	_cap(c, Vector2(200, 62), Lesson.key("broth"), 24)
	c.draw_string(type, Vector2(232, 81), "broth", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, full)
	# level and glint
	c.draw_set_transform(Vector2(size_.x - 300, 34), deg_to_rad(1.2))
	_ticket(c, Rect2(0, 0, 262, 76))
	c.draw_string(bold, Vector2(24, 36), "Level %d" % Game.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, INK)
	c.draw_string(type, Vector2(130, 34), "%d / %d" % [Game.glint, Game.cost()], HORIZONTAL_ALIGNMENT_RIGHT, 112, 18, INK)
	c.draw_rect(Rect2(24, 50, 218, 10), Color("#d3bf90"))
	c.draw_rect(Rect2(24, 50, 218 * clampf(float(Game.glint) / Game.cost(), 0, 1), 10), Color("#d99a1e"))
	# what to do next
	c.draw_set_transform(Vector2(40, 34), deg_to_rad(-1.2))
	var line: String = world.lesson.goal() if world.lesson.goal() else world.goal()
	var w := maxf(300, bold.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 50)
	_ticket(c, Rect2(0, 0, w, 78))
	c.draw_string(type, Vector2(24, 29), world.place(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	c.draw_string(bold, Vector2(24, 60), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, INK)
	# the lesson, or the list of keys
	var rows := KEYS_SHOWN.filter(func(k): return (k[0] != "hook" or world.rope) and (k[0] != "rewind" or has) and (k[0] not in ["light", "heavy", "parry"] or Game.owns("sword"))) if show_keys else []
	if world.lesson.now or world.lesson.praise_t > 0.0:
		_lesson(c, world.lesson)
	elif rows:
		c.draw_set_transform(Vector2(size_.x - 458, size_.y - 66 - 31 * rows.size()), deg_to_rad(-.8))
		_ticket(c, Rect2(0, 0, 420, 24 + 31 * rows.size()))
		for i in rows.size():
			c.draw_string(bold, Vector2(24, 34 + 31 * i), Lesson.key(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, RED)
			c.draw_string(plain, Vector2(24 + bold.get_string_size(Lesson.key(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 12, 34 + 31 * i), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	c.draw_set_transform(Vector2.ZERO)
	for e: Enemy in world.foes:
		if is_instance_valid(e):
			_foe(c, h, e)
	for f: NetFloat in get_tree().get_nodes_in_group("practice"):
		if f.state in ["windup", "tell"] and not h.cam.camera.is_position_behind(f.global_position):
			_sign(c, h.cam.camera.unproject_position(f.global_position + Vector3.UP * .8), f.state == "tell", 1.0)
	# prompts
	var say := ""
	if h._dying > 0.0:
		say = "R   Hold: take it back" if h.rewind.ready_now() else no_charge()
	elif world.prompt() != "":
		say = world.prompt()
	elif h.state == "hang":
		say = "Space  climb      S  let go"
	elif h.state == "swim":
		say = "C  dive      Shift  push      Space  up"
	elif could_rewind() and Game.story.get("rewinds", 0) < 3:
		say = "R   Hold: take it back"
	elif (Game.captions or not Game.sound) and h.call_.caption:
		say = h.call_.caption
	if world.lesson.holding:
		say = ""
	if world.speech:
		var r := Rect2(size_.x / 2 - 430, 128, 860, 124)
		_ticket(c, r)
		c.draw_string(type, r.position + Vector2(30, 34), world.speech[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, RED)
		c.draw_multiline_string(plain, r.position + Vector2(30, 70), world.speech[1], HORIZONTAL_ALIGNMENT_LEFT, 800, 27, 2, INK)
		c.draw_string(bold, r.position + Vector2(700, 34), say, HORIZONTAL_ALIGNMENT_RIGHT, 130, 21, INK)
		say = ""
	if say:
		var sw := bold.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		_ticket(c, Rect2(size_.x / 2 - sw / 2 - 28, size_.y - 264, sw + 56, 58))
		c.draw_string(bold, Vector2(size_.x / 2 - sw / 2, size_.y - 225), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, INK)
	if _note_t > 0.0:
		var nw := bold.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		_ticket(c, Rect2(size_.x / 2 - nw / 2 - 26, 268, nw + 52, 54))
		c.draw_string(bold, Vector2(size_.x / 2 - nw / 2, 304), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, _note_col)
	var cam: OrbitCam = h.cam
	for e: Enemy in Game.attackers:  # a warning you cannot see is not a warning
		if is_instance_valid(e) and e.state in ["windup", "tell"]:
			_edge(c, cam, e.global_position + Vector3.UP * e.mid())
	if h.target and is_instance_valid(h.target):
		_mark(c, cam, h.target.global_position + Vector3.UP * h.target.mid(), RED, true)
	if _hook_at and is_instance_valid(_hook_at) and h.state == "move":
		_mark(c, cam, h.hook.point(_hook_at), Color("#ffd257"), false)
	else:
		c.draw_circle(size_ / 2, 3, Color(1, 1, 1, .5))
	if Game.rewinding:
		_rewind_strip(c, h)
	if world.lesson.holding:
		_big(c, world.lesson.holding)

# ---------- the rewind, in numbers ----------

func wait_for_charge() -> int:
	var h: Kit = world.hero
	return ceili((floorf(h.charges) + 1.0 - h.charges) * Game.stat("recharge") - .001)

func no_charge() -> String:
	return "No rewind left: next one in %d s" % wait_for_charge()

func refuse() -> void:
	_refuse = 1.0
	notice(no_charge(), 2.5, RED)

## Something has just happened that a rewind would undo.
func could_rewind() -> bool:
	var h: Kit = world.hero
	if h.state == "dead" or Game.rewinding or not h.rewind.ready_now():
		return false
	return h._dying > 0.0 or _hit_ago < 3.0 or h.state == "move" and not h.is_on_floor() and h.velocity.y < -10.0 and h._peak - h.global_position.y > 3.0

func _rewind_strip(c: Control, h: Kit) -> void:
	var r := Rect2(c.size.x / 2 - 230, 150, 460, 104)
	_ticket(c, r)
	c.draw_string(bold, r.position + Vector2(28, 44), "%.1f s back" % h.rewind.back(), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, BLUE)
	c.draw_string(bold, r.position + Vector2(190, 44), h.rewind.result(), HORIZONTAL_ALIGNMENT_RIGHT, 242, 23, Color("#2f7d5b") if h.rewind.gained() >= 1 else RED)
	c.draw_rect(Rect2(r.position + Vector2(28, 64), Vector2(404, 18)), Color("#d3bf90"))
	c.draw_rect(Rect2(r.position + Vector2(28, 64), Vector2(404 * h.rewind.rest(), 18)), Color("#d08a12"))

# ---------- lessons ----------

## A key as it looks on the keyboard. Returns how wide it is.
func _cap(c: Control, at: Vector2, name_: String, high: float) -> float:
	var fs := int(high * (.55 if high > 30 else .72))
	var w := maxf(high, bold.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + high * .5)
	var r := Rect2(at, Vector2(w, high))
	c.draw_rect(Rect2(at + Vector2(0, high * .10), r.size), INK)
	c.draw_rect(r, Color("#fff6dc"))
	c.draw_rect(r, INK, false, maxf(2.0, high * .05))
	c.draw_string(bold, at + Vector2(0, high * .70), name_, HORIZONTAL_ALIGNMENT_CENTER, w, fs, INK)
	return w

func _lesson(c: Control, l: Lesson) -> void:
	var done := l.praise_t > 0.0
	var id := l.praise if done else l.now
	var d: Array = Lesson.ALL[id]
	var why := Lesson.why(id)
	var wide := 452.0
	var high := 122.0 + plain.get_multiline_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, wide - 50, 19).y
	c.draw_set_transform(Vector2(c.size.x - wide - 40, c.size.y - 46 - high), deg_to_rad(-.8))
	_ticket(c, Rect2(0, 0, wide, high))
	c.draw_string(bold, Vector2(26, 38), d[0], HORIZONTAL_ALIGNMENT_LEFT, wide - 50, 27, INK)
	var x := 26.0
	for a: String in d[1]:
		x += _cap(c, Vector2(x, 52), Lesson.key(a), 40) + 8
	if d[3] > 1:
		for i: int in d[3]:
			c.draw_circle(Vector2(x + 24 + i * 32, 73), 10, Color("#2f7d5b") if done or i < l.count else Color("#d3bf90"))
	c.draw_multiline_string(plain, Vector2(26, 122), why, HORIZONTAL_ALIGNMENT_LEFT, wide - 50, 19, 3, INK)
	if done:       # stamped
		c.draw_set_transform(Vector2(c.size.x - 142, c.size.y + 22 - high), deg_to_rad(-10))
		c.draw_rect(Rect2(-68, -28, 136, 46), Color(PAPER, .9))
		c.draw_rect(Rect2(-68, -28, 136, 46), Color("#2f7d5b"), false, 4)
		c.draw_string(type, Vector2(-68, 5), "Learned", HORIZONTAL_ALIGNMENT_CENTER, 136, 27, Color("#2f7d5b"))

## The world waits: one key, as large as it can be said.
func _big(c: Control, what: String) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(.03, .09, .10, .38))
	var red := what == "dodge"
	var say: String = {"dodge": "Roll!", "parry": "Parry!", "rewind": "Hold"}[what]
	var k := Lesson.key({"dodge": "dash"}.get(what, what))
	var kw := maxf(110.0, bold.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x + 55)
	var why: String = {"dodge": "Red sign: get out of the way", "parry": "Gold sign: turn the blow aside", "rewind": "Take the fall back, then sprint across"}[what]
	var w := maxf(kw + 30 + bold.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x, plain.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x)
	var at := Vector2(c.size.x / 2 - w / 2, c.size.y * .055)
	_ticket(c, Rect2(at - Vector2(50, 26), Vector2(w + 90, 206)))
	_cap(c, at + Vector2(0, 2 + 4 * sin(Time.get_ticks_msec() * .008)), k, 110)
	c.draw_string(bold, at + Vector2(kw + 30, 84), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, RED if red else BLUE if what == "rewind" else Color("#a8740c"))
	c.draw_string(plain, at + Vector2(0, 160), why, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, INK)

## Health and guard over an enemy's head, and the sign for the attack that is coming:
## gold with the parry key = can be parried, red ! with the roll key = cannot, get out of the way.
func _foe(c: Control, h: Kit, e: Enemy) -> void:
	var far := e.global_position.distance_to(h.global_position)
	var cam: OrbitCam = h.cam
	var p: Vector3 = e.get_global_transform_interpolated().origin + Vector3.UP * (e.k.tall + .35)
	if far > 26.0 or cam.camera.is_position_behind(p):
		return
	var at := cam.camera.unproject_position(p)
	var s := clampf(9.0 / maxf(2.0, cam.eye().distance_to(p)), .55, 1.15)
	var full: float = e.k.hp
	var was: float = move_toward(_bars.get(e.get_instance_id(), e.hp), e.hp, get_process_delta_time() * (full * .7 if e.hurt_t > .35 else 0.0))
	_bars[e.get_instance_id()] = was
	var w := (84.0 + full * .5) * s
	var r := Rect2(at.x - w / 2, at.y - 9 * s, w, 11 * s)
	c.draw_rect(r.grow(3 * s), INK)
	c.draw_rect(r, Color("#d3bf90"))
	c.draw_rect(Rect2(r.position, Vector2(w * was / full, r.size.y)), Color("#e79a55"))
	c.draw_rect(Rect2(r.position, Vector2(w * e.hp / full, r.size.y)), RED)
	if e.k.guard > 0.0:  # the door
		var g := Rect2(r.position + Vector2(0, r.size.y + 5 * s), Vector2(w, 6 * s))
		c.draw_rect(g.grow(2.5 * s), INK)
		c.draw_rect(Rect2(g.position, Vector2(w * maxf(0.0, e.guard) / e.k.guard, g.size.y)), Color("#6fa8c4"))
	if e == h.target or far < 9.0:
		var n := e.title()
		var ns := int(19 * s) + 4
		var wide := bold.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
		c.draw_string_outline(bold, Vector2(at.x - wide / 2, r.position.y - 9 * s), n, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, 7, INK)
		c.draw_string(bold, Vector2(at.x - wide / 2, r.position.y - 9 * s), n, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, PAPER)
	if e.state in ["windup", "hold", "tell"]:
		_sign(c, Vector2(at.x, at.y - 62 * s), e.state == "tell", s)

func _sign(c: Control, m: Vector2, red: bool, s: float) -> void:
	var z := 25.0 * s * (1.0 + .10 * sin(Time.get_ticks_msec() * .02))
	for q: Array in [[z + 5, INK], [z, RED if red else Color("#e8b030")]]:
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -q[0]), m + Vector2(q[0], 0), m + Vector2(0, q[0]), m + Vector2(-q[0], 0)]), q[1])
	var sign := "!" if red else Lesson.key("parry")
	var fs := int(28 * s)
	c.draw_string(bold, m + Vector2(-bold.get_string_size(sign, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, fs * .34), sign, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PAPER if red else INK)
	if red:
		_cap(c, m + Vector2(z + 10, -13 * s - 3), Lesson.key("dash"), 26 * s + 6)

## Red arrow at the edge of the screen towards an attacker that is out of view.
func _edge(c: Control, cam: OrbitCam, p: Vector3) -> void:
	var at := cam.camera.unproject_position(p)
	var behind := cam.camera.is_position_behind(p)
	if not behind and Rect2(Vector2.ZERO, c.size).grow(-30).has_point(at):
		return
	var l := cam.camera.global_transform.affine_inverse() * p
	var d := Vector2(l.x, -l.y).normalized() if not behind else Vector2(l.x, maxf(absf(l.y), .5)).normalized()
	var half := c.size / 2 - Vector2(70, 70)
	var tip := c.size / 2 + d * minf(half.x / maxf(absf(d.x), .001), half.y / maxf(absf(d.y), .001))
	var side := d.orthogonal()
	var arrow := PackedVector2Array([tip + d * 34, tip + side * 26 - d * 12, tip - d * 2, tip - side * 26 - d * 12])
	c.draw_colored_polygon(arrow, RED)
	arrow.append(arrow[0])
	c.draw_polyline(arrow, PAPER, 4, true)

func _mark(c: Control, cam: OrbitCam, p: Vector3, col: Color, lock: bool) -> void:
	if cam.camera.is_position_behind(p):
		return
	var at := cam.camera.unproject_position(p)
	c.draw_arc(at, 17, 0, TAU, 28, Color(INK, .8), 7, true)
	c.draw_arc(at, 17, 0, TAU, 28, col, 3.5, true)
	if lock:
		c.draw_circle(at, 4, col)
	else:
		c.draw_string_outline(bold, at + Vector2(24, 9), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, INK)
		c.draw_string(bold, at + Vector2(24, 9), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)

func _icon(c: Control, n: String, at: Vector2, s: float, col: Color) -> void:
	var k := s / 32.0
	var P := func(a: Array) -> PackedVector2Array:
		var r := PackedVector2Array()
		for i in range(0, a.size(), 2):
			r.append(at + Vector2(a[i], a[i + 1]) * k)
		return r
	var w := maxf(2.0, 2.2 * k)
	match n:
		"door":
			c.draw_polyline(P.call([-9, 14, -9, -9, -5, -14, 5, -14, 9, -9, 9, 14, -9, 14]), col, w, true)
			c.draw_line(at + Vector2(0, -14) * k, at + Vector2(0, 14) * k, col, w * .7, true)
			c.draw_circle(at + Vector2(4.5, 1) * k, 1.8 * k, col)
		"blade":
			c.draw_colored_polygon(P.call([-7, 6, 8, -13, 13, -14, 11, -8, -4, 9]), col)
			c.draw_line(at + Vector2(-11, 2) * k, at + Vector2(-1, 12) * k, col, w * 1.3, true)
			c.draw_line(at + Vector2(-6, 8) * k, at + Vector2(-13, 14) * k, col, w * 1.6, true)
		"boot":
			c.draw_colored_polygon(P.call([-7, -14, 3, -14, 3, 2, 12, 6, 13, 12, -7, 12]), col)
			for i in 3:
				c.draw_line(at + Vector2(-15, -8 + i * 8) * k, at + Vector2(-10, -8 + i * 8) * k, col, w, true)
		"flask":
			c.draw_colored_polygon(P.call([-3, -14, 3, -14, 3, -6, 8, 1, 8, 12, 5, 14, -5, 14, -8, 12, -8, 1, -3, -6]), col)
		"hook":
			c.draw_arc(at + Vector2(0, 5) * k, 8.5 * k, 0, PI, 20, col, w * 1.5, true)
			c.draw_line(at + Vector2(0, 13) * k, at + Vector2(0, -8) * k, col, w * 1.5, true)
			c.draw_arc(at + Vector2(0, -11) * k, 3.5 * k, 0, TAU, 16, col, w, true)
			c.draw_line(at + Vector2(-8.5, 5) * k, at + Vector2(-11.5, 8) * k, col, w, true)
			c.draw_line(at + Vector2(8.5, 5) * k, at + Vector2(11.5, 8) * k, col, w, true)
		"clock":
			c.draw_arc(at, 13 * k, -PI * .35, PI * 1.45, 32, col, w * 1.3, true)
			c.draw_colored_polygon(P.call([-2, -17, -2, -8, -9, -12]), col)
			c.draw_line(at, at + Vector2(0, -8) * k, col, w, true)
			c.draw_line(at, at + Vector2(6, 3) * k, col, w, true)

# ---------- level-up ----------

func show_cards() -> void:
	if world.quiet or Game.offer.is_empty() or _cards:
		return
	await get_tree().create_timer(.7).timeout  # let the last blow land first
	while Game.rewinding or world.hero._dying > 0.0 or _menu:
		await get_tree().process_frame
	if _cards or Game.offer.is_empty():
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.sound("card", world.hero.global_position)
	_cards = ColorRect.new()
	_cards.color = Color(.08, .15, .165, .78)
	_cards.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_cards)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 34)
	_cards.add_child(v)
	v.add_child(_text("Level %d: take in one moment" % Game.level, bold, 50, PAPER))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 46)
	v.add_child(row)
	for i in Game.offer.size():
		row.add_child(_card(i, Game.offer[i]))
	v.add_child(_text("Every moment gives something and takes something. Your choice stays; copies stack.", plain, 25, PAPER))
	(row.get_child(0) as Control).grab_focus()

func _text(s: String, f: Font, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

func _card(i: int, id: String) -> Button:
	var d: Array = Game.CARDS[id]
	var b := Button.new()
	b.custom_minimum_size = Vector2(340, 520)
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pivot_offset = Vector2(170, 260)
	b.rotation_degrees = [-2.0, .8, 2.2][i]
	b.pressed.connect(_take.bind(i))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE * 1.045, .10))
	b.focus_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, .10))
	b.draw.connect(func():
		_ticket(b, Rect2(0, 0, 340, 520))
		if b.has_focus():
			b.draw_rect(Rect2(8, 8, 324, 504), RED, false, 5)
		b.draw_string(type, Vector2(24, 35), "Admit one", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
		b.draw_string(type, Vector2(180, 35), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_RIGHT, 136, 19, INK)
		_dash_line(b, Vector2(16, 48), Vector2(324, 48))
		b.draw_rect(Rect2(24, 64, 292, 150), PICTURE)
		_icon(b, KIND_ICON[d[1]], Vector2(170, 139), 104, PAPER)
		var y := 252.0
		b.draw_multiline_string(bold, Vector2(24, y), d[0], HORIZONTAL_ALIGNMENT_LEFT, 292, 34, 2, INK)
		y += 34.0 * bold.get_multiline_string_size(d[0], HORIZONTAL_ALIGNMENT_LEFT, 292, 34).y / 40.0
		var have := Game.n(id)
		b.draw_string(plain, Vector2(24, y), d[1] + ("   you have %d of %d" % [have, d[3]] if have else ""), HORIZONTAL_ALIGNMENT_LEFT, 292, 20, Color("#6a4c26"))
		b.draw_multiline_string(type, Vector2(24, y + 32), d[2], HORIZONTAL_ALIGNMENT_LEFT, 292, 19, 2, INK)
		b.draw_line(Vector2(24, 378), Vector2(316, 378), INK, 3)
		b.draw_multiline_string(bold, Vector2(24, 406), d[4], HORIZONTAL_ALIGNMENT_LEFT, 292, 21, 2, BLUE)
		b.draw_rect(Rect2(18, 440, 304, 68), Color(RED, .16))      # what it takes
		b.draw_string(type, Vector2(26, 458), "but", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#a32f1d"))
		b.draw_multiline_string(bold, Vector2(26, 478), d[5], HORIZONTAL_ALIGNMENT_LEFT, 288, 21, 2, Color("#a32f1d")))
	return b

func _take(i: int) -> void:
	if _cards == null or i >= Game.offer.size():
		return
	world.sound("card", world.hero.global_position)
	var before: float = Game.stat("max_health")
	_cards.queue_free()
	_cards = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.pick(Game.offer[i])
	var h: Kit = world.hero
	h.health = minf(h.health * Game.stat("max_health") / before, Game.stat("max_health"))
	h.health_changed.emit()

# ---------- pause ----------

func show_menu(first: bool) -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = ColorRect.new()
	_menu.color = Color(.05, .16, .17, .55)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_menu)
	var hold := CenterContainer.new()
	hold.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.add_child(hold)
	var t := Control.new()
	t.custom_minimum_size = Vector2(900, 690)
	t.pivot_offset = Vector2(450, 345)
	t.rotation_degrees = -.8
	hold.add_child(t)
	t.draw.connect(func():
		_ticket(t, Rect2(0, 0, 900, 690))
		t.draw_string(type, Vector2(50, 60), "Longberth Ferry Office", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
		t.draw_string(type, Vector2(600, 60), "Half ticket 4471", HORIZONTAL_ALIGNMENT_RIGHT, 250, 22, INK)
		_dash_line(t, Vector2(40, 80), Vector2(860, 80))
		t.draw_string(bold, Vector2(50, 152), "Beneath the Held Sea", HORIZONTAL_ALIGNMENT_LEFT, -1, 62, INK)
		t.draw_string(plain, Vector2(52, 190), world.place(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
		var rows := [["WASD, arrows", "Run, swim"], ["Space", "Jump, climb"], ["Shift", "Roll; hold to sprint"], ["C", "Roll, dive"], ["F", "Throw the hook"], ["R (hold)", "Rewind"],
			["Left mouse", "Sword, three in a row"], ["Right mouse", "Heavy blow"], [Lesson.key("parry"), "Parry (gold sign)"], ["Middle mouse", "Lock on"], ["X", "Draw or put away"], ["1  /  E", "Broth  /  talk, ring"], ["G", "Hand bell"], ["T", "Travel, at a bell"]]
		for i in rows.size():
			var at := Vector2(52 + 410 * (i / 7), 238 + 37 * (i % 7))
			t.draw_string(bold, at, rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, RED)
			t.draw_string(plain, at + Vector2(165, 0), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK)
		t.draw_string(plain, Vector2(52, 512), "Mouse speed", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK))
	var s := HSlider.new()
	s.position = Vector2(200, 492)
	s.size = Vector2(300, 28)
	s.min_value = .25
	s.max_value = 3.0
	s.step = .05
	s.value = Game.sensitivity
	s.value_changed.connect(func(v): Game.sensitivity = v)
	s.drag_ended.connect(func(_v): Game.keep())
	t.add_child(s)
	var steer := CheckButton.new()
	steer.text = "Mouse also steers the run"
	steer.position = Vector2(530, 484)
	steer.button_pressed = Game.mouse_steers
	steer.add_theme_font_override("font", plain)
	steer.add_theme_font_size_override("font_size", 22)
	for n in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		steer.add_theme_color_override(n, INK)
	steer.toggled.connect(func(on): Game.mouse_steers = on)
	t.add_child(steer)
	var cap: CheckButton = steer.duplicate(0)
	cap.text = "Say where bells answer"
	cap.position.y += 32
	cap.button_pressed = Game.captions
	cap.toggled.connect(func(on): Game.captions = on)
	t.add_child(cap)
	var list: CheckButton = steer.duplicate(0)
	list.text = "Show the keys while playing"
	list.position.y += 64
	list.button_pressed = show_keys
	list.toggled.connect(func(on): show_keys = on)
	t.add_child(list)
	var loud: CheckButton = steer.duplicate(0)
	loud.text = "Sound: on" if Game.sound else "Sound: off"
	loud.position = Vector2(48, 548)
	loud.button_pressed = Game.sound
	loud.toggled.connect(func(on):
		Game.sound = on
		loud.text = "Sound: on" if on else "Sound: off")
	t.add_child(loud)
	for b: CheckButton in [steer, cap, loud]:
		b.toggled.connect(func(_on): Game.keep())
	var play := _button("Play" if first else "Continue", RED)
	play.position = Vector2(50, 604)
	play.pressed.connect(_resume)
	t.add_child(play)
	var fresh := _button("Start over", BLUE)
	fresh.position = Vector2(275, 604)
	fresh.pressed.connect(func():
		if fresh.text == "Start over":  # erases levels and cards, so ask once
			fresh.text = "Erase it all?"
			return
		Game.new_game()
		Game.place = "longberth"
		Game.store()
		get_tree().paused = false
		get_tree().change_scene_to_file(Game.PLACES[Game.place]))
	t.add_child(fresh)
	if not first and film == null and world.has_method("film"):
		var see := _button("See the opening", Color("#2f7d5b"))
		see.position = Vector2(500, 604)
		see.pressed.connect(func():
			_resume()
			world.film())
		t.add_child(see)
	if not OS.has_feature("web"):
		var q := _button("Quit", INK)
		q.position = Vector2(755, 604)
		q.custom_minimum_size.x = 95
		q.pressed.connect(get_tree().quit)
		t.add_child(q)
	play.grab_focus()

func _button(s: String, col: Color) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(210, 58)
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 28)
	for n in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(n, PAPER)
	for n in ["normal", "hover", "pressed", "focus"]:
		var x := StyleBoxFlat.new()
		x.bg_color = col.lightened(.12) if n == "hover" else col
		if n == "focus":
			x.draw_center = false
			x.border_color = Color("#d99a1e")
			x.set_border_width_all(4)
			x.set_expand_margin_all(5)
		b.add_theme_stylebox_override(n, x)
	return b

func _resume() -> void:
	if _menu == null:
		return
	_menu.queue_free()
	_menu = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.offer:
		show_cards()
