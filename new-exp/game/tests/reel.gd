extends "res://tests/run.gd"
## Plays the game for a video:  godot --write-movie out.avi --fixed-fps 60 --path . -- reel <move|fight|wrecksclimb|villagewalk|forestwalk>, or res://tests/white.tscn -- reel <white|whitefight>     (tests/reel.sh films all of them)
## The view turns as a hand on the mouse would; Kit is steered in any direction, whichever way the view points.

func _ready() -> void:
	w = get_parent()
	k = w.hero
	Game.save_path = "user://reel.json"
	Game.reset()
	Game.story = {"sword": true, "rewind": true, "hook": true, "ring_told": true, "ring_won": true}
	Game.level = 5                # far enough from the next level: no cards in between
	Game.glint = 40
	Game.mouse_steers = true
	seed(7)
	Enemy.specials = true
	_make_sign()
	await call("_" + OS.get_cmdline_user_args()[1])
	up()
	await ticks(50)
	get_tree().quit()

func go(dir: Vector3) -> void:
	var b := Basis(Vector3.UP, w.cam.yaw)
	var q := {"fwd": -dir.dot(b.z), "back": dir.dot(b.z), "right": dir.dot(b.x), "left": -dir.dot(b.x)}
	for a: String in q:
		if q[a] > .05:
			Input.action_press(a, minf(1.0, q[a]))
		else:
			Input.action_release(a)

func view(to: Vector3, rate := 3.0, pitch := -.14) -> void:
	w.cam.yaw = lerp_angle(w.cam.yaw, atan2(to.x, to.z) + PI, 1.0 - exp(-rate / 60.0))
	w.cam.pitch = lerpf(w.cam.pitch, pitch, 1.0 - exp(-rate / 60.0))

func press(a: String, n := 3) -> void:       # without waiting
	Input.action_press(a)
	get_tree().create_timer(n / 60.0).timeout.connect(func(): Input.action_release(a))

func walk(to: Vector3, secs := 8.0, jump_at := 0.0) -> bool:
	var jumped := jump_at <= 0.0
	for i in int(secs * 60):
		var d := to - k.global_position
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() < .5 and absf(d.y) < .9:
			return true
		go(flat.normalized())
		view(flat)
		if not jumped and flat.length() < jump_at and k.is_on_floor():
			jumped = true
			press("jump", 20)
		if k.state == "hang" and k.t > .25:
			press("jump")
		await ticks(1)
	print("REEL: did not get to %.1v, is at %.1v" % [to, k.global_position])
	return false

func _throw(ring: Vector3) -> bool:
	for i in 70:
		var d: Vector3 = ring - w.cam.eye()
		view(d, 9.0, clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-60), deg_to_rad(35)))
		await ticks(1)
		var n := k.hook.find()
		if i > 14 and n and n.global_position.distance_to(ring) < .1:
			break
	press("hook")
	await ticks(3)
	if k.state != "hook":
		print("REEL: no throw at %.1v from %.1v" % [ring, k.global_position])
		return false
	while k.state == "hook":
		await ticks(1)
	return true

func _land_on(to: Vector3) -> bool:
	for i in 200:
		var d := to - k.global_position
		d.y = 0
		go(d.normalized() * minf(1.0, d.length()))
		view(d, 4.0)
		await ticks(1)
		if k.state == "hang" and k.t > .25:
			press("jump")
		if k.is_on_floor() and k.state == "move" and i > 6:
			break
	up()
	return absf(k.global_position.y - to.y) < .8

# ---------- movement ----------

func _move() -> void:
	await stand(Vector3(0, .1, 11), PI)
	_open("")
	await ticks(50)
	await walk(Vector3(1.2, 0, 3))                    # a run
	await walk(Vector3(6, 0, -8))
	press("dash", 200)                                # a roll that goes over into a sprint
	await walk(Vector3(5, 0, -19))
	await walk(Vector3(-6, 0, -20))
	up()
	await walk(Vector3(-8, 0, -11))
	press("jump", 20)
	await ticks(14)
	await walk(Vector3(-2, 0, -4))
	press("roll")
	await ticks(34)
	press("jump", 20)
	await ticks(20)
	press("dash")                                     # a somersault in the air
	await walk(Vector3(2, 0, 2.5))
	up()
	await ticks(45)
	# the same from the side
	for way: float in [1.0, -1.0]:
		await stand(Vector3(-9.0 * way, .1, -13), PI / 2 * way)
		w.cam.yaw = 0.0
		w.cam.pitch = -.06
		w.cam.snap()
		await ticks(35)
		for i in 150:
			go(Vector3.RIGHT * way)
			if i == 45:
				press("jump", 20)
			if i == 95:
				press("dash", 60 if way < 0.0 else 3)
			await ticks(1)
		up()
		await ticks(35)
	k.body.set_armed(true)
	await stand(Vector3(0, .1, -13), PI / 2)
	k.body.set_armed(true)
	w.cam.yaw = 0.0
	w.cam.pitch = -.06
	w.cam.snap()
	for i in 130:                # three light blows and a heavy one
		if i in [10, 32, 54]:
			press("light")
		if i == 95:
			press("heavy")
		await ticks(1)
	await ticks(50)

# ---------- the climb ----------

func _wrecksclimb() -> void:
	w.near = 0.0
	w._take_hook()
	await stand(Vector3(2.4, 3.1, -21.0), PI / 2 + PI)
	_open("The Hanging Wrecks")
	get_tree().create_timer(3.0).timeout.connect(say.bind("", ""))
	await ticks(30)
	await walk(Vector3(-2.0, 3, -22), 6)
	up()
	await _throw(w.RINGS[0])
	await _land_on(Vector3(-11, 8, -22))
	await walk(Vector3(-13.2, 8, -24.4), 4)
	for i in [1, 2, 3]:
		await _throw(w.RINGS[i])
	await _land_on(Vector3(-17.5, 13, -54.5))
	await walk(Vector3(-3.5, 13, -56.0), 8)
	await _run_along(1.0, -56.7, -1.0, Vector3(9.5, 13, -55.6))
	await _run_along(14.0, -54.3, .62, Vector3(24, 17.6, -55.6))
	await walk(Vector3(20, 17.6, -61), 6)
	await walk(Vector3(22.6, 17.6, -60.0), 5)
	up()
	# off the edge on purpose, and taken back
	var home := k.global_position
	Input.action_press("jump")
	await ticks(10)
	Input.action_release("jump")
	for i in 38:
		go(Vector3(.6, 0, 1).normalized())
		await ticks(1)
	up()
	Input.action_press("rewind")
	await ticks(75)
	Input.action_release("rewind")
	await ticks(30)
	if k.global_position.distance_to(home) > 3.0:
		await walk(Vector3(22.6, 17.6, -60.0), 5)
	up()
	await _throw(w.LAST[0])
	await _throw(w.LAST[1])
	await _land_on(Vector3(24, 25, -37))
	await walk(Vector3(24, 25, -35.2), 4)
	up()
	await ticks(60)

func _run_along(edge: float, z: float, leap_at: float, to: Vector3) -> bool:
	await walk(Vector3(edge - 2.2, k.global_position.y, z), 5.0)
	var ran := false
	var jumped := false
	for i in 260:
		go(Vector3.RIGHT)
		view(Vector3.RIGHT, 7.0)
		await ticks(1)
		if not jumped and k.global_position.x > edge - .15:
			jumped = true
			Input.action_press("jump")
		if k.state == "wallrun":
			if not ran:
				Input.action_release("jump")
			ran = true
			if leap_at > 0.0 and k.t > leap_at:
				press("jump", 12)
				break
		elif ran:
			break
	Input.action_release("jump") if not ran else null
	return await _land_on(to) and ran

# ---------- the fights ----------

func _fight() -> void:
	await stand(Vector3(0, .1, -9), PI)
	k.body.set_armed(true)
	_open("The Muster Basin")
	get_tree().create_timer(3.0).timeout.connect(say.bind("", ""))
	await ticks(30)
	for i: int in [1, 3, 6]:       # two sailors; the shield; a shield and a ray
		w.wave = i
		w._call_watch()
		await _brawl(45.0)
		up()
		k.target = null
		await ticks(80)
		if k.health < 70.0 and k.broth > 0:
			press("broth")
			await ticks(90)
		await walk(Vector3(0, 0, -9), 5)
		up()

var _mix := 0
var _answered: Enemy         # the attack under way has had its answer
var _side := 1.0

## Somebody who has learnt the signs: parries gold, rolls out of red, and strikes in between.
func _brawl(secs: float) -> void:
	for i in int(secs * 60):
		if w.foes.is_empty():
			return
		var near: Enemy = w.foes[0]
		for e: Enemy in w.foes:
			if e.global_position.distance_to(k.global_position) < near.global_position.distance_to(k.global_position):
				near = e
		if not is_instance_valid(k.target) or not k.target.alive() or k.target != near and i % 90 == 0:
			k.target = near
		_turn(near)
		await ticks(1)
	print("REEL: a fight took too long, %d left" % w.foes.size())

func _turn(e: Enemy) -> void:
	if _answered and (not is_instance_valid(_answered) or _answered.state not in Enemy.STRIKING):
		_answered = null
	for o: Enemy in w.foes:
		var far := o.global_position.distance_to(k.global_position)
		var across := (o.global_position - k.global_position).cross(Vector3.UP).normalized()
		if o.state not in Enemy.STRIKING or _answered == o:
			continue
		if o.state in ["tell", "special"]:
			var due: float = {"leap": .30, "charge": .12, "spin": .02, "burst": -.12, "slam": .05}[o.special]
			if far < 8.0 and (o.state == "special" and o.t >= due or o.state == "tell" and due < 0.0 and o.t >= Enemy.SPECIAL[o.special][0] + due):
				_answered = o
				_side = -_side
				go(across * _side if o.special not in ["spin", "burst"] else -(o.global_position - k.global_position).normalized())
				press("roll")
				return
		else:
			var fly: float = {"oilskin": .09, "doorman": .09, "urchin": (far - .9) / 12.0, "kiteray": (far - 1.2) / 14.0}[o.kind]
			var ago: float = o.t if o.state == "windup" else o.k.windup + o.t
			if (far < 3.4 or o.kind in ["urchin", "kiteray"]) and ago >= o.k.windup + fly - .08:
				_answered = o
				press("parry")
				return
			if far < 3.4 and k.state == "move":      # wait for it
				go(Vector3.ZERO)
				return
	var d := e.global_position - k.global_position
	var high := d.y > 1.6
	d.y = 0
	go(d.normalized() if d.length() > 1.7 and not high else d.cross(Vector3.UP).normalized() * .5 if high else Vector3.ZERO)
	if calm or d.length() > 2.3 or high or k.stamina < 5.0:
		return
	if k.state == "move" or k.state == "attack" and k.t > k.sword.blow[4] - .1:
		if k._want_t > .3:
			_mix += 1
			press("heavy" if e.state in ["stagger", "brace"] and _mix % 2 == 0 or _mix % 5 == 0 else "light")

var calm := false            # only answers, does not strike

# ---------- signs over the picture ----------

var _sign: Control
var _key := ""
var _what := ""
var _veil: ColorRect
var _title := ""

func _make_sign() -> void:
	var l := CanvasLayer.new()
	l.layer = 60
	w.add_child(l)
	_veil = ColorRect.new()
	_veil.color = Color("#f3f6f7")
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.modulate.a = 1.0
	l.add_child(_veil)
	_sign = Control.new()
	_sign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sign.draw.connect(_draw_sign)
	l.add_child(_sign)

func _draw_sign() -> void:
	var bold: Font = load("res://fonts/ZillaSlab-Bold.ttf")
	var mid := _sign.size.x / 2
	if _title:
		_sign.draw_string(bold, Vector2(0, _sign.size.y / 2), _title, HORIZONTAL_ALIGNMENT_CENTER, _sign.size.x, 84, Color("#23424a"))
		_sign.draw_string(bold, Vector2(0, _sign.size.y / 2 + 62), _what, HORIZONTAL_ALIGNMENT_CENTER, _sign.size.x, 36, Color("#d2701d"))
		return
	if not _what:
		return
	var a := bold.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 36 if _key else 0.0
	var b := bold.get_string_size(_what, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var x := mid - (a + b + 20) / 2
	_sign.draw_rect(Rect2(x - 22, 24, a + b + 64, 76), Color("#23424a"))
	if _key:
		_sign.draw_rect(Rect2(x, 36, a, 52), Color("#f7f3e6"))
		_sign.draw_string(bold, Vector2(x + 18, 75), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color("#23424a"))
	_sign.draw_string(bold, Vector2(x + a + (20 if _key else 10), 75), _what, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)

func say(key: String, what: String, title := "") -> void:
	_key = key
	_what = what
	_title = title
	_sign.queue_redraw()

func fade(to: float, n := 12) -> void:
	var from := _veil.modulate.a
	for i in n:
		_veil.modulate.a = lerpf(from, to, (i + 1.0) / n)
		await ticks(1)

## A new shot: Kit stands here, the view looks that way.
func shot(at: Vector3, look: Vector3, key: String, what: String, pitch := -.12, armed := false) -> void:
	up()
	await fade(1.0, 8)
	for e in w.foes.duplicate():
		e.free()
	w.foes.clear()
	Game.attackers.clear()
	k.target = null
	k.stamina = 100.0
	k.winded = false
	k.charges = 3.0
	w.hud._note_t = 0.0      # nothing left over from the shot before
	w.hud._hit_ago = 99.0
	await stand(at, PI / 2)
	k.body.set_armed(armed)
	w.cam.yaw = atan2(look.x, look.z) + PI
	w.cam.pitch = pitch
	w.cam.snap()
	say(key, what)
	await ticks(6)
	await fade(0.0, 10)
	await ticks(14)

## Runs along +x until `x`, seen from the side the view was set to.
func run_to(x: float, secs := 6.0) -> bool:
	for i in int(secs * 60):
		if k.global_position.x >= x:
			return true
		go(Vector3.RIGHT)
		await ticks(1)
	print("REEL: did not get to x = %.1f, is at %.1v %s" % [x, k.global_position, k.state])
	return false

const SIDE := Vector3(.25, 0, -1)

func _white_foe(kind: String, far: float) -> Enemy:
	var e: Enemy = w.spawn(kind, k.global_position + Vector3.RIGHT * far)
	e.yaw = -PI / 2
	e._next = 99.0
	return e

func _white_wait(test: Callable, secs: float, what: String) -> bool:
	for i in int(secs * 60):
		if test.call():
			return true
		await ticks(1)
	print("REEL: waited in vain for " + what)
	return false

func _white_strike(e: Enemy, what: String, n: int, gap: int) -> void:
	for i in n:
		if not is_instance_valid(e) or not e.alive():
			return
		press(what)
		await ticks(gap)

func _white() -> void:
	Game.level = 5
	k.invuln = 0.0
	say("", "Gameplay demo", "Beneath the Held Sea")
	await ticks(130)
	say("", "")
	# getting about
	await shot(Vector3(-14, .1, 0), SIDE, "WASD", "Run")
	await run_to(-2)
	say("Shift", "Hold to sprint")
	Input.action_press("dash")
	await run_to(20)
	await shot(Vector3(-10, .1, 40), SIDE, "Space", "Jump")
	for x: float in [-5.0, .2, 6.0]:
		await run_to(x)
		press("jump", 24)
		await ticks(6)
	await run_to(10)
	await ticks(20)
	await shot(Vector3(-9, .1, 120), SIDE, "Shift or C", "Roll")
	await run_to(-2.2)
	press("roll")
	await run_to(7)
	await shot(Vector3(-10, 3.1, 80), SIDE, "Space, then Shift", "Somersault in the air")
	await run_to(-1.2)
	press("jump", 24)
	await ticks(26)
	press("dash")
	await run_to(12)
	await shot(Vector3(-6, .1, 160), SIDE, "Space", "Grab an edge and climb up", -.05)
	for top: float in [3.4, 6.6]:
		await run_to(-1.4 if top < 5.0 else 4.6)
		press("jump", 24)
		for i in 160:
			go(Vector3.RIGHT)
			await ticks(1)
			if k.state == "hang" and k.t > .3:
				press("jump")
			if k.is_on_floor() and k.state == "move" and k.global_position.y > top - .1:
				break
	up()
	await ticks(35)
	await shot(Vector3(-9, 4.1, 201.5), Vector3(.75, 0, .66), "Space", "Run along painted walls")
	await run_to(-.15)
	Input.action_press("jump")
	var ran := false
	for i in 200:
		go(Vector3.RIGHT)
		await ticks(1)
		if k.state == "wallrun":
			if not ran:
				Input.action_release("jump")
			ran = true
			if k.t > .8:
				press("jump", 14)
		elif ran and k.is_on_floor():
			break
	if not ran:
		print("REEL: no wall run")
	await run_to(14)
	await shot(Vector3(-3, 4.1, 240), Vector3.RIGHT, "F", "Throw the rope")
	for p: Vector3 in w.RINGS:
		await _throw(p)
	await _land_on(Vector3(32, 10, 240))
	await ticks(35)
	await shot(Vector3(-10, .1, 280), SIDE, "WASD", "Swim", -.25)
	await run_to(3, 10.0)
	say("C", "Dive")
	Input.action_press("roll")
	await run_to(8, 5.0)
	up()
	await fade(1.0)

func _whitefight() -> void:
	Game.level = 5
	Enemy.specials = false
	var at := Vector3(0, .1, 320)
	await shot(at, SIDE, "Left mouse", "Light blows", -.08, true)
	var e := _white_foe("oilskin", 1.7)
	await ticks(16)
	await _white_strike(e, "light", 3, 22)
	await ticks(40)
	await shot(at, SIDE, "Right mouse", "Heavy blow", -.08, true)
	e = _white_foe("oilskin", 1.8)
	await ticks(14)
	await _white_strike(e, "heavy", 1, 75)
	await shot(at, SIDE, "Q", "Gold sign: parry", -.08, true)
	e = _white_foe("oilskin", 3.0)
	calm = true
	var parried := func() -> bool:
		if is_instance_valid(e) and e.state != "stagger":
			_turn(e)
			if e.state not in Enemy.STRIKING:
				go(Vector3.ZERO)
		return is_instance_valid(e) and e.state == "stagger"
	await _white_wait(parried, 8.0, "a parry")
	up()
	await ticks(16)
	say("", "It leaves them open")
	await _white_strike(e, "light", 3, 23)
	await ticks(40)
	await shot(at, SIDE, "Shift", "Red sign: roll away", -.12, true)
	Enemy.specials = true
	e = _white_foe("oilskin", 5.0)
	var rolled := func() -> bool:
		e._next = 0.0 if e.state != "special" and _answered == null else 9.0
		if e.state in ["tell", "special"]:
			_turn(e)
		else:
			go(Vector3.ZERO)
		return k.state == "roll"
	await _white_wait(rolled, 8.0, "a red sign")
	await ticks(60)
	Enemy.specials = false
	await shot(at, Vector3.RIGHT, "F", "Rope yourself to an enemy", -.1, true)
	e = _white_foe("oilskin", 10.0)
	await ticks(20)
	press("hook")
	await ticks(4)
	if k.state != "hook":
		print("REEL: enemy not hooked")
	await _white_wait(func() -> bool: return k.state != "hook", 3.0, "the pull")
	await _white_strike(e, "light", 3, 22)
	await ticks(25)
	# setbacks
	await shot(Vector3(-9, 4.1, 360), SIDE, "Space", "A jump too far...")
	await run_to(-.2)
	press("jump", 24)
	await ticks(20)
	await _white_wait(func() -> bool: return k.is_on_floor(), 3.0, "the floor")
	up()
	await ticks(25)
	say("R", "Hold to take it back")
	Input.action_press("rewind")
	await ticks(80)
	Input.action_release("rewind")
	await ticks(30)
	await shot(at, SIDE, "R", "Rewind takes back wounds too", -.08, true)
	e = _white_foe("oilskin", 2.2)
	var was := k.health
	await _white_wait(func() -> bool: return k.health < was, 8.0, "a wound")
	await ticks(35)
	Input.action_press("rewind")
	await ticks(70)
	Input.action_release("rewind")
	await ticks(20)
	k.health = 45.0          # hurt from earlier fights
	await shot(at, SIDE, "1", "Drink broth to heal", -.08)
	k.health = 45.0
	press("broth")
	await ticks(130)
	say("", "")
	await fade(1.0, 15)
	say("", "The same moves, out in the world", "In the game")
	await ticks(60)

# ---------- places ----------

func _open(place: String) -> void:
	say("", place)
	await ticks(10)
	await fade(0.0, 20)

func _villagewalk() -> void:
	await stand(w.START, -PI / 2)
	_open("Longberth, the village")
	var r: Array = w.route()
	for i in range(1, r.size() - 1):
		if i == 3:
			say("", "")
		if not await walk(r[i], 6.0):
			break
	await fade(1.0)

func _forestwalk() -> void:
	await stand(_at_s(4.0) + Vector3.UP * .1, PI)
	_open("The Forest Edge")
	await _along(4, 20)
	say("", "")
	await _along(20, 30)
	k.body.set_armed(true)
	await _brawl(25.0)
	up()
	await ticks(50)
	await _along(32, 44)
	await fade(1.0)
