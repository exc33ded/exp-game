extends Node
## Headless checks against docs/systems.md section 13.
## godot --headless --fixed-fps 60 --path . -- test[:group]     groups: move fight rewind cards body swim camera ledges flyers special stamina smooth (at any --fixed-fps)

var w: Node3D
var k: Kit
var fails := 0
var pad := Vector3(0, 60, 300)   # an empty place to build courses

func _ready() -> void:
	w = get_parent()
	k = w.hero
	Game.save_path = "user://test_%d.json" % OS.get_process_id()
	Game.reset()
	seed(3)
	Enemy.specials = false
	var pick := OS.get_cmdline_user_args()[0].trim_prefix("test").trim_prefix(":")
	if "new" in pick:      # a new game: the sword and the rewind have to be earned
		Game.new_game()
	if "wreck" in pick and pick != "wrecksfights":
		w.near = 0.0
	await ticks(5)
	for g in (["village", "opening", "villagelessons", "villagenew"] if w.id == "longberth" else ["forest", "forestfights", "forestedges", "forestedges2", "forestcurrent", "forestlessons", "forestnew"] if w.id == "forest" else ["wreckhulls", "wreckclimb", "wreckbrawl", "wreckbrawl2", "wreckbrawl3", "wreckbrawl4", "wreckbrawl5", "wreckbrawl6", "wreckfalls", "wreckfalls2", "wrecks", "wreckstop", "wrecksfights", "wrecksedges", "wrecklesson"] if w.id == "wrecks" else ["move", "fight", "rewind", "rewindcost", "broth", "cards", "body", "swim", "camera", "ledges", "ledges2", "ledges3", "flyers", "special", "stamina", "smooth", "brain", "wear", "wallrun", "muster"]):
		if pick in ["", g]:
			await call("_" + g)
	for s in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Game.save_path + s):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path + s))
	print("RESULT %s: %s" % [pick, "all passed" if fails == 0 else "%d FAILED" % fails])
	get_tree().quit(fails)

func ok(what: String, good: bool, note: Variant = "") -> void:
	if not good:
		fails += 1
	print(("ok    " if good else "FAIL  ") + what + "   " + str(note))

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func block(at: Vector3, size: Vector3) -> StaticBody3D:
	return w._solid(at, size, null)

func free_all(a: Array) -> void:
	for n in a:
		n.queue_free()
	await ticks(2)

func up() -> void:
	for a in Game.KEYS:
		Input.action_release(a)

func tap(a: String) -> void:
	Input.action_press(a)
	await ticks(2)
	Input.action_release(a)

func stand(at: Vector3, yaw := 0.0) -> void:
	up()
	k.revive(at)
	k.yaw = yaw
	w.cam.yaw = yaw + PI   # camera behind Kit, so "fwd" runs the way Kit faces
	w.cam.pitch = 0.0
	w.cam.snap()
	k._idle_t = 9.0
	k.invuln = 0.0
	k.body.set_armed(false)
	await ticks(12)

## Runs off a pad and tries to reach another one. Returns true if Kit lands on it.
func cross(gap: float, dash: bool) -> bool:
	var p := pad
	# far pad is only 0.5 thick and sits over nothing, with a lip Kit cannot grab: tested by standing height
	var a := block(p + Vector3(0, -.25, -4), Vector3(6, .5, 8))
	var b := block(p + Vector3(0, -.25, gap + 4), Vector3(6, .5, 8))
	await stand(p + Vector3(0, .05, -6))
	k._regrab = 99.0
	Input.action_press("fwd")
	while k.global_position.z < p.z - .12:
		await ticks(1)
	Input.action_press("jump")
	var dashed := false
	var good := false
	for i in 140:
		await ticks(1)
		if dash and not dashed and k.velocity.y < 0.0:
			dashed = true
			Input.action_press("dash")
		if k.global_position.y < p.y - .6:
			break
		if k.is_on_floor() and k.global_position.z > p.z + gap - .4:
			good = true
			break
	up()
	k._regrab = 0.0
	await free_all([a, b])
	return good

func climb(high: float) -> bool:
	var a := block(pad + Vector3(0, -.25, 0), Vector3(6, .5, 8))
	var b := block(pad + Vector3(0, high / 2, 6), Vector3(6, high, 4))
	await stand(pad + Vector3(0, .05, 2.5))
	Input.action_press("fwd")
	Input.action_press("jump")
	var good := false
	for i in 90:
		await ticks(1)
		if k.state == "hang":
			Input.action_release("jump")
			await ticks(8)
			var hands := (k.body.hand("l") + k.body.hand("r")) / 2
			_hand_gap = absf(hands.y - (pad.y + high))
			Input.action_press("jump")
			await ticks(45)
			good = k.is_on_floor() and k.global_position.y > pad.y + high - .05
			break
	up()
	await free_all([a, b])
	return good

var _hand_gap := 9.0

func _move() -> void:
	var a := block(pad + Vector3(0, -.25, 0), Vector3(40, .5, 60))
	await stand(pad + Vector3(0, .05, -20))
	var y0 := k.global_position.y
	Input.action_press("jump")
	var top := 0.0
	var n := 0
	var air := 0
	for i in 60:
		await ticks(1)
		if k.global_position.y - y0 > top:
			top = k.global_position.y - y0
			n = i
		if not k.is_on_floor():
			air += 1
	up()
	ok("jump height 2.2 m", absf(top - 2.2) < .11, "%.3f m" % top)
	ok("airtime .716 s", absf(air / 60.0 - .716) < .035, "%.3f s" % (air / 60.0))
	await ticks(20)
	Input.action_press("jump")
	await ticks(4)
	Input.action_release("jump")
	top = 0.0
	for i in 50:
		await ticks(1)
		top = maxf(top, k.global_position.y - y0)
	ok("a tap jumps lower", top < 1.3, "%.2f m" % top)
	Input.action_press("fwd")
	await ticks(30)
	var z := k.global_position.z
	await ticks(60)
	ok("run 6.5 m/s", absf(k.global_position.z - z - 6.5) < .1, "%.2f" % (k.global_position.z - z))
	up()
	await stand(pad + Vector3(0, .05, -20))
	z = k.global_position.z
	Input.action_press("dash")
	await ticks(1)
	while k.state != "roll":
		await ticks(1)
	Input.action_release("dash")
	while k.state == "roll":
		await ticks(1)
	ok("Shift rolls 4.6 m", absf(k.global_position.z - z - 4.6) < .4, "%.2f m" % (k.global_position.z - z))
	up()
	await stand(pad + Vector3(0, .05, -20))
	z = k.global_position.z
	await tap("roll")
	var low := 9.0
	var head := 9.0
	while k.state == "roll":
		await ticks(1)
		low = minf(low, k._cap.height)
		head = minf(head, k.body.bone_at("head").y - k.global_position.y)
	ok("roll 4.6 m, low capsule", absf(k.global_position.z - z - 4.6) < .4 and low < 1.0, "%.2f m" % (k.global_position.z - z))
	ok("the head goes under in a roll", head < .5, "%.2f m above ground" % head)
	var roof := block(pad + Vector3(0, 1.05 + 1, -10), Vector3(6, 2, 7))
	await stand(pad + Vector3(0, .05, -14.5))
	Input.action_press("fwd")
	await ticks(1)
	await tap("roll")
	await ticks(110)
	ok("rolls through a 1.05 m tunnel", k.global_position.z > pad.z - 6.4 and k.state == "move", "z %.1f" % (k.global_position.z - pad.z))
	up()
	await free_all([roof, a])
	ok("4.4 m gap: a jump crosses", await cross(4.4, false))
	ok("5.2 m gap: a jump does not", not await cross(5.2, false))
	ok("9.0 m gap: jump and air roll cross", await cross(9.0, true))
	ok("9.6 m gap: they do not", not await cross(9.6, true))
	ok("4.2 m ledge is climbed", await climb(4.2))
	ok("hands meet the edge", _hand_gap < .06, "%.3f m" % _hand_gap)
	ok("4.6 m ledge is not", not await climb(4.6))
	# coyote time
	a = block(pad + Vector3(0, -.25, -4), Vector3(6, .5, 8))
	for late: int in [4, 9]:
		await stand(pad + Vector3(0, .05, -4))
		Input.action_press("fwd")
		while k.is_on_floor():
			await ticks(1)
		await ticks(late)
		Input.action_press("jump")
		await ticks(3)
		ok("jump %d ticks after the edge: %s" % [late, "yes" if late < 6 else "no"], (k.velocity.y > 3.0) == (late < 6), "vy %.1f" % k.velocity.y)
		up()
	await free_all([a])
	# the hook
	a = block(pad + Vector3(0, -.25, 0), Vector3(8, .5, 8))
	for far: float in [13.5, 14.5]:
		await stand(pad + Vector3(0, .05, 0))
		var h := Node3D.new()
		h.add_to_group("hook")
		w.add_child(h)
		var dir := Vector3(0, .5, .866)
		h.global_position = k.global_position + Vector3.UP + dir * far
		w.cam.pitch = .5
		await ticks(3)
		await tap("hook")
		var near := 99.0
		var hop := false
		for i in 90:
			await ticks(1)
			near = minf(near, k.global_position.distance_to(h.global_position))
			hop = hop or (near < 3.0 and k.velocity.y > 6.0)
		ok("hook at %.1f m: %s" % [far, "reached" if far < 14 else "ignored"], (near < 2.8 and hop) == (far < 14), "closest %.1f" % near)
		h.queue_free()
	await free_all([a])

func foe(kind: String, d: float) -> Enemy:
	var e: Enemy = w.spawn(kind, Vector3(0, 0, -14))
	e.set_physics_process(false)
	await ticks(1)
	e.global_position = k.global_position + k.forward() * d
	e.home = e.global_position
	e.yaw = k.yaw + PI
	return e

func clear() -> void:
	for e in w.foes.duplicate():
		e.free()
	w.foes.clear()
	Game.attackers.clear()
	Game.glint = 0
	Game.level = 1
	Game.offer = []

func _fight() -> void:
	var home := Vector3(0, .1, -10)
	await stand(home, PI)
	var e := await foe("doorman", 1.5)
	e.guard = 0.0
	e.hp = 1000.0
	k.body.set_armed(true)
	var seen: Array = []
	var last := e.hp
	Input.action_press("light")
	for i in 100:
		await ticks(1)
		Input.action_release("light")
		if i % 6 == 0:
			Input.action_press("light")
		if e.hp < last:
			seen.append(last - e.hp)
			last = e.hp
		if seen.size() == 3:
			break
	ok("light combo 10, 10, 16", seen == [10.0, 10.0, 16.0], seen)
	up()
	await stand(home, PI)
	k.body.set_armed(true)
	last = e.hp
	Input.action_press("heavy")
	var n := 0
	while e.hp == last and n < 90:
		await ticks(1)
		n += 1
	ok("heavy 28 at .45 s", absf(last - e.hp - 28.0) < .01 and absf(n / 60.0 - .45) < .06, "%.0f at %.2f s" % [last - e.hp, n / 60.0])
	up()
	clear()
	await stand(home, PI)
	Input.action_press("light")
	await ticks(3)
	ok("first attack draws the sword", k.sword.id == "draw" and not k.body.armed, k.sword.id)
	await ticks(24)
	ok("sword is in the hand", k.body.armed)
	up()
	# guard
	await stand(home, PI)
	e = await foe("doorman", 1.6)
	e.take_hit(28, 30, k.global_position, 0, true)
	ok("the door blocks from the front", e.hp == e.k.hp and e.guard == 10.0, e.guard)
	ok("but not from behind", e.take_hit(10, 5, e.global_position - e.forward(), 0, false) and e.hp == e.k.hp - 10.0)
	e.take_hit(28, 30, k.global_position, 0, true)
	ok("two heavies break the guard", e.state == "stagger", e.state)
	e.take_hit(10, 5, k.global_position, 0, false)
	ok("staggered: half as much again", e.hp == e.k.hp - 25.0, e.hp)
	clear()
	# every enemy lands its attack on someone who stands still, for its listed damage
	for kind: String in ["oilskin", "doorman", "urchin", "kiteray"]:
		await stand(home, PI)
		e = w.spawn(kind, Vector3(0, 0, -16))
		e._wait = 0.0
		var hp := k.health
		n = 0
		while k.health == hp and n < 700:
			await ticks(1)
			n += 1
		await ticks(25)
		ok("%s hits for %d" % [kind, Enemy.KIND[kind].dmg], absf(hp - k.health - Enemy.KIND[kind].dmg) < .6, "%.1f after %.1f s" % [hp - k.health, n / 60.0])
		clear()
	# each can be answered without being hurt
	for kind: String in ["oilskin", "doorman"]:
		await stand(home, PI)
		e = w.spawn(kind, Vector3(0, 0, -14))
		e._wait = 0.0
		n = 0
		while e.state != "attack" and n < 700:
			await ticks(1)
			n += 1
		await tap("parry")
		await ticks(14)
		ok("parry staggers the " + kind, e.state == "stagger" and k.health == 100.0, "%s %.0f" % [e.state, k.health])
		up()
		clear()
	await _parries(home)
	await stand(home, PI)
	e = w.spawn("urchin", Vector3(0, 0, -18))
	e._wait = 0.0
	n = 0
	while get_tree().get_nodes_in_group("spine").is_empty() and n < 500:
		await ticks(1)
		n += 1
	while n < 700 and get_tree().get_nodes_in_group("spine")[0].global_position.distance_to(k.global_position) > 1.9:
		await ticks(1)
		n += 1
	await tap("parry")
	await ticks(40)
	ok("a parried spine flies back for 14", absf(e.k.hp - 14.0 - e.hp) < .1, "%.0f left" % e.hp)
	clear()
	for kind: String in ["oilskin", "doorman", "urchin", "kiteray"]:
		await stand(home, PI)
		e = w.spawn(kind, Vector3(0, 0, -15))
		e._wait = 0.0
		n = 0
		while e.state != "attack" and n < 700:
			await ticks(1)
			n += 1
		if kind == "urchin":
			await ticks(12)
		Input.action_press("right")
		await tap("dash")
		await ticks(40)
		ok("rolling aside dodges the " + kind, k.health == 100.0, k.health)
		up()
		clear()
	# crowd rule
	await stand(home, PI)
	for i in 5:
		w.spawn("oilskin", Vector3(-6 + 3 * i, 0, -18))
	var most := 0
	for i in 500:
		await ticks(1)
		k.health = 100.0
		most = maxi(most, w.foes.filter(func(x): return x.state in ["windup", "attack"]).size())
	ok("at most two attack at once", most == 2, most)
	up()
	clear()
	for s in get_tree().get_nodes_in_group("spine"):
		s.queue_free()

func _rewind() -> void:
	var a := block(pad + Vector3(0, -.25, 0), Vector3(40, .5, 60))
	var m: AnimatableBody3D = load("res://scripts/mover.gd").new()
	m.a = pad + Vector3(15, .8, -10)
	m.b = pad + Vector3(15, .8, 10)
	w._box(m, Vector3(4, .5, 4), null)
	w.add_child(m)
	var bad := {"running": 0, "falling": 0, "platform": 0, "killing blow": 0}
	var jump := 0.0
	for how: String in bad:
		for i in 20:
			await stand(pad + Vector3(0, .05, -24))
			var was: Array = []
			if how == "platform":
				k.place(m.position + Vector3(0, .4, 0))
				await ticks(20)
			elif how == "falling":
				k.place(pad + Vector3(0, 14, -20))
			Input.action_press("fwd" if how != "platform" else "jump")
			await ticks(1)
			if how == "platform":
				Input.action_release("jump")
			for q in 40 + i:
				await ticks(1)
				was.append(k.global_position)
			if how == "killing blow":
				k.invuln = 0
				k.take_hit(999, k.global_position + Vector3.FORWARD, false)
				await ticks(6)
			var from := k.global_position
			var clock: float = m.clock
			Input.action_press("rewind")
			var prev := from
			for q in 14:
				await get_tree().physics_frame
				jump = maxf(jump, prev.distance_to(k.global_position))
				prev = k.global_position
			Input.action_release("rewind")
			Input.action_release("fwd")
			var guard := 0
			while Game.rewinding and guard < 60:
				await get_tree().physics_frame
				guard += 1
			var at := k.global_position
			var on_path := false
			for p: Vector3 in was:
				on_path = on_path or p.distance_to(at) < .25
			await ticks(3)
			var stuck := false
			var z := k.global_position
			if how != "platform":
				Input.action_press("back")
				await ticks(15)
				stuck = z.distance_to(k.global_position) < .3
				up()
			var clock_ok: bool = m.clock < clock + .1
			if get_tree().paused or k.health <= 0.0 or stuck or not on_path or not clock_ok or k.state == "dead":
				bad[how] += 1
				if bad[how] == 1:
					print("      first failure: ", how, " ", {"paused": get_tree().paused, "hp": k.health, "stuck": stuck, "on_path": on_path, "clock": clock_ok, "state": k.state})
	for how: String in bad:
		ok("20 rewinds, " + how, bad[how] == 0, "%d bad" % bad[how])
	ok("no jump while rewinding", jump < 1.0, "largest step %.2f m" % jump)
	await stand(pad + Vector3(0, .05, -24))
	await ticks(110)      # until the charge used last cannot be gone on with
	k.charges = 0.0
	await tap("rewind")
	ok("no charge, no rewind", not Game.rewinding)
	up()
	k.charges = 0.0
	k.invuln = 0
	k.take_hit(999, k.global_position + Vector3.FORWARD, false)
	for i in 100:
		await get_tree().physics_frame
	ok("without a charge the blow kills", k.state == "dead", k.state)
	for i in 130:
		await get_tree().physics_frame
	ok("and Kit wakes at the start", k.state == "move" and k.health == 100.0 and k.global_position.distance_to(w.START) < 1.0, k.state)
	await free_all([a, m])

## The parry as a beginner meets it, and how it ends when nothing comes.
func _parries(home: Vector3) -> void:
	for kind: String in ["oilskin", "doorman", "urchin", "kiteray"]:   # pressed when the gold sign has been up for .1 s or .4 s
		for wait in [6, 24]:
			await stand(home, PI)
			w.rank = 0
			var e: Enemy = w.spawn(kind, Vector3(0, 0, -14))
			e._wait = 0.0
			var n := 0
			while e.state != "windup" and n < 900:
				await ticks(1)
				n += 1
			await ticks(wait)
			await tap("parry")
			n = 0
			var caught := false
			while n < 180 and not caught:
				await ticks(1)
				n += 1
				caught = e.state == "stagger" or get_tree().get_nodes_in_group("spine").any(func(s): return s.back)
			ok("rank 0: a parry %.1f s after the sign stops the %s" % [wait / 60.0, kind], caught and k.health == 100.0, "%s, health %.0f" % [e.state, k.health])
			clear()
			for s in get_tree().get_nodes_in_group("spine"):
				s.free()
	# against experienced ones that is too early
	await stand(home, PI)
	w.adapt.forget(1.0)       # else it has heard of all the parries above, and feints
	w.rank = 4
	var o: Enemy = w.spawn("oilskin", Vector3(0, 0, -14))
	while o.state != "windup":
		await ticks(1)
	await ticks(6)
	await tap("parry")
	await ticks(50)
	ok("rank 4: the same parry comes too early", k.health < 100.0, k.health)
	w.rank = 0
	clear()
	await stand(home, PI)
	await tap("parry")
	await ticks(8)
	Input.action_press("back")
	await tap("dash")
	ok("a roll leads out of a parry that met nothing", k.state == "roll" and k.t < .1, "%s after %.2f s" % [k.state, k.t])
	up()
	await stand(home, PI)
	await tap("parry")
	await ticks(30)
	ok("and it ends by itself after .45 s", k.state == "move", k.state)
	for key: int in [KEY_Q, KEY_V]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ok_quiet(ev.is_action("parry"), "%s is a parry key" % OS.get_keycode_string(key))
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	ok("Q, V and the side button parry", side.is_action("parry"))

## Every hand that can be held, not a sample. Only the cards named here touch the numbers that are judged; that is checked
## first, so the others (rope, healing, rewind) need no turn of their own.
func _every_hand() -> void:
	const JUDGED := {"taken": 1.0, "max_health": 100.0, "speed": 1.0, "dealt": 1.0, "breath": 1.0, "stagger": 1.5}
	const MATTER := ["hold_door", "fishwife", "last_word", "armour", "barefoot", "second_helping", "late_boat", "riposte", "no_luggage"]
	for c: String in Game.CARDS:
		ok_quiet(Game.CARDS[c][5] != "", "%s has a drawback" % c)
		Game.cards = {c: Game.CARDS[c][3]}
		var touches := JUDGED.keys().any(func(s): return not is_equal_approx(Game.stat(s), JUDGED[s]))
		ok_quiet(touches == (c in MATTER), "%s: MATTER is out of date" % c)
	var worst := {"left": 999.0, "speed": 9.0, "taken": 9.0, "dealt": 9.0, "breath": 9.0}
	var most := {"dealt": 0.0, "staggered": 0.0, "tough": 0.0}
	var hands := 1
	for c: String in MATTER:
		hands *= Game.CARDS[c][3] + 1
	for i in hands:
		var q := i
		for c: String in MATTER:
			var cap: int = Game.CARDS[c][3] + 1
			Game.cards[c] = q % cap
			q /= cap
		var taken: float = Game.stat("taken")
		var top: float = Game.stat("max_health")
		var dealt: float = Game.stat("dealt")
		worst.left = minf(worst.left, top - 40.0 * taken)
		worst.speed = minf(worst.speed, Game.stat("speed"))
		worst.taken = minf(worst.taken, taken)
		worst.dealt = minf(worst.dealt, dealt)
		worst.breath = minf(worst.breath, Game.stat("breath"))
		most.dealt = maxf(most.dealt, dealt)
		most.staggered = maxf(most.staggered, dealt * Game.stat("stagger"))
		most.tough = maxf(most.tough, top / taken)
	print("      %d hands: least %s, most %s" % [hands, worst, most])
	ok("no hand dies to one blow of 40 from full health", worst.left > 0.0, "%.1f left" % worst.left)
	ok("no hand is slower than 0.857", worst.speed >= .857, worst.speed)
	ok("no hand takes less than half", worst.taken >= .5, worst.taken)
	ok("no hand is helpless", worst.dealt >= .65 and worst.breath >= .4, "deals %.2f, breath %.2f" % [worst.dealt, worst.breath])
	ok("no hand is a certain win", most.dealt < 2.9 and most.tough < 290.0, most)
	Game.reset()

## A press that cannot work says why and changes nothing.
func _broth() -> void:
	var kept := [Game.sensitivity, Game.captions, Game.sound]
	Game.sensitivity = 2.0
	Game.captions = true
	Game.sound = false
	Game.keep("user://test_settings.cfg")
	Game.sensitivity = 1.0
	Game.captions = false
	Game.sound = true
	Game.recall("user://test_settings.cfg")
	ok("the menu settings are kept, the sound too", Game.sensitivity == 2.0 and Game.captions and not Game.sound and AudioServer.is_bus_mute(0))
	DirAccess.remove_absolute("user://test_settings.cfg")
	Game.sensitivity = kept[0]
	Game.captions = kept[1]
	Game.sound = kept[2]
	var a := block(pad + Vector3(0, -.25, 0), Vector3(40, .5, 60))
	var refused := func(want: String) -> void:
		var hp := k.health
		var had := k.broth
		w.hud._note = ""
		await tap("broth")
		await ticks(2)
		ok("refused: " + want, want in w.hud._note and k.health == hp and k.broth == had and k._drinking <= 0.0, w.hud._note)
	await stand(pad + Vector3(0, .05, 0))
	await refused.call("already full")
	k.health = 50.0
	k.broth = 0
	await refused.call("No broth left")
	k.broth = 2
	k.place(pad + Vector3(0, 9, 0))
	await ticks(5)
	await refused.call("Land first")
	Game.story = {"l_look": true, "l_move": true}
	w.lesson.on = true
	await stand(pad + Vector3(0, .05, 0))
	k.health = 75.0
	k.broth = 2
	await ticks(5)
	ok("no lesson while Kit is well", w.lesson.now == "", w.lesson.now)
	k.health = 50.0
	await ticks(5)
	ok("hurt: the broth, with its true number", w.lesson.now == "broth" and "+40 health" in Lesson.why("broth"), Lesson.why("broth"))
	await tap("broth")
	await tap("broth")      # twice is not two portions
	ok("not learned before the swallow", not Lesson.known("broth"))
	await ticks(90)
	ok("drunk: one portion, 40 health, and it says so", k.broth == 1 and k.health == 90.0 and "+40 health" in w.hud._note, "%d, %.0f, %s" % [k.broth, k.health, w.hud._note])
	k.health = 50.0
	Game.restore()
	await ticks(90)
	ok("the lesson is remembered", Lesson.known("broth") and w.lesson.now == "", w.lesson.now)
	w.lesson.on = false
	await free_all([a])

## One charge buys one full length, however often R is pressed.
func _rewindcost() -> void:
	var a := block(pad + Vector3(0, -.25, 0), Vector3(40, .5, 60))
	var ready_ := func(secs: float) -> void:
		await stand(pad + Vector3(0, .05, 0))
		k.charges = 3.0
		await ticks(int(secs * 60))
	var quit := func() -> void:
		up()
		for i in 200:
			await get_tree().physics_frame
			if not Game.rewinding:
				break
	await ready_.call(4.0)
	for i in 10:
		Input.action_press("rewind")
		await ticks(3)
		Input.action_release("rewind")
		await ticks(4)
	await quit.call()
	ok("ten quick taps cost one charge", absf(k.charges - 2.0) < .1, "%.2f left" % k.charges)
	await ready_.call(8.0)
	Input.action_press("rewind")
	await ticks(360)
	await quit.call()
	ok("held for 6 s costs one charge", absf(k.charges - 2.0) < .2, "%.2f left" % k.charges)
	await ready_.call(4.0)
	for i in 2:
		Input.action_press("rewind")
		await ticks(20)
		await quit.call()
		await ticks(150)
	ok("two rewinds well apart cost two", absf(k.charges - 1.0) < .3, "%.2f left" % k.charges)
	# a hit is taken back whole, and the card's price is asked once a charge
	await ready_.call(2.0)
	var before := k.health
	k.take_hit(30, k.global_position + Vector3.FORWARD, false)
	await ticks(20)
	var hurt := k.health
	Input.action_press("rewind")
	await ticks(25)
	await quit.call()
	ok("health after a rewind is what it was before the hit", hurt < before - 20.0 and is_equal_approx(k.health, before) and "+30 health" in w.hud._note, "%.0f, %.0f, %.0f  %s" % [before, hurt, k.health, w.hud._note])
	Game.cards = {"look_back": 1}
	var cost := Game.stat("rewind_cost")
	await ready_.call(2.0)
	k.rewind.past.map(func(p): p.hp = 0.0)      # nothing comes back, so that the price can be seen
	before = k.health
	for i in 3:
		await tap("rewind")
		await quit.call()
		await ticks(4)
	ok("three taps ask the price once", cost > 0.0 and is_equal_approx(before - k.health, cost), "%.0f of %.0f" % [before - k.health, cost])
	Game.cards = {}
	# a whole length, and then a killing blow at once
	await ready_.call(4.0)
	Input.action_press("rewind")
	await ticks(100)
	await quit.call()
	var left := k.charges
	await tap("rewind")
	ok("nothing more to take back: no charge is spent", not Game.rewinding and k.charges >= left and "Nothing" in w.hud._note, w.hud._note)
	k.invuln = 0.0
	k.take_hit(999, k.global_position + Vector3.FORWARD, false)
	await ticks(3)
	await tap("rewind")
	await quit.call()
	ok("a killing blow right after it can be taken back", k.state == "move" and k.health > 0.0 and k.charges < left - .9, "%s %.2f left" % [k.state, k.charges])
	# empty
	await ready_.call(2.5)
	k.charges = .6
	var was := k.global_position
	await tap("rewind")
	ok("empty: nothing happens, and Kit is told when", not Game.rewinding and was.distance_to(k.global_position) < .01 and w.hud._refuse > .5 and "next one in 12 s" in w.hud._note, w.hud._note)
	var secs := 0
	while k.charges < 1.0:
		await ticks(6)
		secs += 6
	ok("and it is true", absf(secs / 60.0 - 12.0) < .3, "%.1f s" % (secs / 60.0))
	await get_tree().process_frame
	ok("the clock flashes as it fills", w.hud._filled > .5, w.hud._filled)
	await free_all([a])

func _cards() -> void:
	Game.reset()
	var want := {"hold_door": ["taken", .8145], "fishwife": ["dealt", 1.4641], "late_boat": ["speed", 1.1699], "flask": ["broth", 69.96], "rigger": ["hook_range", 18.634], "last_word": ["dealt", 1.953], "armour": ["speed", .857], "barefoot": ["max_health", 77.44], "cut_line": ["hook_damage", 18.75], "surgeon": ["leech", 3.92], "look_back": ["rewind_len", 5.859], "more_hand": ["recharge", 91.46], "riposte": ["stagger", 2.4], "no_luggage": ["effort", .5625], "second_helping": ["max_health", 144.0]}
	for c: String in want:
		Game.cards = {c: Game.CARDS[c][3]}
		var v: float = Game.stat(want[c][0])
		ok("%s at its cap" % c, absf(v - want[c][1]) < .01 * want[c][1], "%.3f" % v)
	_every_hand()
	Game.reset()
	ok("first offer has Hold the Door", "hold_door" in Game.make_offer(true))
	Game.cards = {"flask": 1}
	var hooks := 0
	var twice := 0
	var alike := 0
	for i in 1000:
		var o := Game.make_offer(false)
		hooks += o.filter(func(c): return Game.CARDS[c][1] == "Hook").size()
		var kinds := {}
		for c: String in o:
			kinds[Game.CARDS[c][1]] = true
		alike += int(kinds.size() < 3)
		twice += int(o.size() != 3 or o[0] == o[1] or o[1] == o[2] or o[0] == o[2])
	ok("1,000 offers without the hook: no hook cards, no doubles", hooks == 0 and twice == 0)
	ok("and always three different kinds", alike == 0, alike)
	Game.cards = {}
	for c: String in Game.CARDS:
		if Game.CARDS[c][1] != "Attack":
			Game.cards[c] = Game.CARDS[c][3]
	ok("unless only one kind is left", Game.make_offer(true).size() == 3)
	Game.reset()
	Game.add_glint(100000)
	var picks := 0
	while Game.offer and picks < 60:
		Game.pick(Game.offer[0])
		picks += 1
	ok("45 cards, then level 46 is the end", picks == 45 and Game.level == 46, "%d, level %d" % [picks, Game.level])
	Game.reset()
	Game.glint = 33
	Game.level = 4
	Game.cards = {"fishwife": 2, "armour": 1}
	Game.offer = ["flask", "rigger", "surgeon"]
	Game.store()
	Game.store()
	var before := [Game.level, Game.glint, Game.cards, Game.offer]
	Game.reset()
	Game.restore()
	ok("save round trip", [Game.level, Game.glint, Game.cards, Game.offer] == before)
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	Game.reset()
	ok("a damaged save falls back to the backup", Game.restore() and Game.level == 4)
	Game.store()
	ok("and does not overwrite the good backup", Game._read(Game.save_path + ".bak") != null)
	Game.reset()

func _body() -> void:
	var b := k.body
	# foot slide and settling, measured on the drawn skeleton in a real run
	var a := block(pad + Vector3(0, -.25, 0), Vector3(40, .5, 80))
	await stand(pad + Vector3(0, .05, -36))
	Input.action_press("fwd")
	await ticks(40)
	var worst := 0.0
	var low := 9.0
	var still := 0.0
	for i in 320:  # when the left foot carries the weight, in seconds of the clip
		var was := b.bone_at("ball_l")
		var from: float = b.base.t
		await get_tree().process_frame
		var p := b.bone_at("ball_l")
		low = minf(low, minf(p.y, b.bone_at("ball_r").y) - pad.y)
		if from > .036 and b.base.t > from and b.base.t < .105:
			worst = maxf(worst, Vector2(p.x - was.x, p.z - was.z).length())
			still += 1
	up()
	ok("feet do not slide in a run", worst < .035 and still > 20, "%.1f mm per frame, %d frames" % [worst * 1000, still])
	ok("feet do not sink", low > -.02, "%.3f m" % low)
	await _air_arms(b)
	# standing across a step: both feet end at the height of what is under them
	var step := block(pad + Vector3(.55, .1, 10), Vector3(1, .2, 6))
	await stand(pad + Vector3(0, .25, 10))
	await ticks(60)
	await get_tree().process_frame
	var gaps: Array = []
	for s in ["l", "r"]:
		var p := b.bone_at("ball_" + s)
		var ground: float = pad.y + (.2 if p.x > .05 else 0.0)
		gaps.append(snappedf(p.y - ground, .001))
	ok("each foot rests on its own height", gaps.all(func(g): return g > -.02 and g < .05), gaps)
	# drawing: the palm is on the hilt before the sword leaves the scabbard
	await stand(pad + Vector3(0, .05, -10))
	b.play_upper("draw")
	var when := 0.0
	var gap := 9.0
	while not b.armed and when < 2.0:
		await get_tree().process_frame
		when += 1 / 60.0
	await get_tree().process_frame
	ok("the sword changes hands at .33 s", absf(b.upper.t - .33) < .06, "%.2f s" % b.upper.t)
	var hip: Transform3D = b.sk.global_transform * b.sk.get_bone_global_pose(b._b.pelvis)
	gap = b.hand("r").distance_to(hip.origin)
	ok("the hand is at the hip then", gap < .45, "%.2f m from the pelvis" % gap)
	await ticks(60)
	await free_all([a, step])
	# bones keep their size over a long session (the head once grew without end)
	for i in 4000:
		b.look_at_point = k.global_position + Vector3(sin(i * .05), 1.6, 2)
		b.advance(1 / 60.0)
		b.pose(1 / 60.0)
	var big := 0.0
	for i in b.sk.get_bone_count():
		big = maxf(big, b.sk.get_bone_pose_scale(i).distance_to(Vector3.ONE))
	ok("bones keep their size over 4,000 frames", big < .001, big)
	# every clip can be played and leaves no broken bone
	var broken: Array = []
	for n: String in b.clips:
		b.play(n, 0.0, 1.0, true)
		for q in 6:
			b.base.t = b.length(n) * q / 6.0
			b.advance(0.0)
			b.pose(1 / 60.0)
			for r in b.out_rot:
				if not r.is_finite() or absf(r.length() - 1.0) > .01:
					broken.append(n)
	ok("%d clips, no broken bones" % b.clips.size(), broken.is_empty() and b.clips.size() == 57, broken)

## A jump and a long fall as they are drawn, springs and blending included: arms below the shoulders, never stiff.
func _air_arms(b: KitBody) -> void:
	for armed in [false, true]:
		await stand(pad + Vector3(0, .05, 0))
		b.set_armed(armed)
		await tap("jump")
		var top := {"arm": 0.0, "both": 0.0, "hand": -9.0, "elbow": 180.0, "jump": 0.0}
		var was := {}
		var fell := false
		for i in 260:
			await get_tree().process_frame
			k._quiet = 0.0  # or the sword is put away on the way down
			if i == 26:
				k.global_position.y += 45.0
				k.reset_physics_interpolation()
				k._peak = k.global_position.y
				was = {}
			fell = fell or k.velocity.y < -20.0
			if k.is_on_floor() and i > 30:
				break
			var up_: Array = []
			for s in ["l", "r"]:
				var o := b.bone_at("upperarm_" + s)
				var e := b.bone_at("lowerarm_" + s)
				var h := b.bone_at("hand_" + s)
				up_.append(rad_to_deg((e - o).angle_to(Vector3.DOWN)))
				top.hand = maxf(top.hand, h.y - o.y)
				top.elbow = minf(top.elbow, rad_to_deg((e - o).angle_to(h - e)))
				var at := h - b.bone_at("pelvis")
				if s in was:
					top.jump = maxf(top.jump, at.distance_to(was[s]))
				was[s] = at
			top.arm = maxf(top.arm, up_.max())
			top.both = maxf(top.both, up_.min())
		ok("arms hang below the shoulders in the air%s" % (", sword in hand" if armed else ""), fell and top.arm < 80.0 and top.both < 60.0 and top.hand < 0.0 and top.elbow > 8.0, top)
		await ticks(60)
	b.set_armed(false)

func _swim() -> void:
	await stand(Vector3(32, 1.5, 3))
	await ticks(330)
	ok("floats when dropped in", k.state == "swim" and absf(k.depth() - Kit.FLOAT_TREAD) < .12, "%s, %.2f m deep" % [k.state, k.depth()])
	ok("head above water", k.body.bone_at("head").y > w.WATER, "%.2f" % (k.body.bone_at("head").y - w.WATER))
	ok("treads water", k.body.base.name == "tread", k.body.base.name)
	w.cam.yaw = PI / 2   # swim west, towards the shore
	Input.action_press("fwd")
	await ticks(60)
	ok("crawls along the top", k.body.base.name == "crawl" and k.velocity.length() > 2.6, "%s %.1f m/s" % [k.body.base.name, k.velocity.length()])
	var hi := {}
	for i in 63:
		await ticks(1)
		for n in ["head", "pelvis", "hand_l", "ball_l"]:
			var y: float = k.body.bone_at(n).y - w.WATER
			hi[n] = [minf(y, hi[n][0]), maxf(y, hi[n][1])] if n in hi else [y, y]
	print("      heights over the water in a stroke ", hi)
	Input.action_release("fwd")
	await tap("roll")
	await ticks(40)
	ok("dives", k.swim.under and k.depth() > 1.9, "%.2f m" % k.depth())
	Input.action_press("fwd")
	Input.action_press("roll")
	await ticks(30)
	ok("breaststroke below", k.body.base.name == "breast", k.body.base.name)
	Input.action_release("roll")
	Input.action_press("jump")
	await ticks(150)
	Input.action_release("jump")
	await ticks(20)
	ok("comes up again", not k.swim.under or k.state == "move", k.depth())
	for i in 500:
		await ticks(1)
		if k.state == "move" and k.is_on_floor():
			break
	ok("walks out up the shore", k.state == "move" and k.is_on_floor(), "%s x %.1f" % [k.state, k.global_position.x])
	up()
	await stand(Vector3(39, -1.5, -5))
	w.cam.yaw = -PI / 2
	await ticks(30)
	Input.action_press("fwd")
	Input.action_press("jump")
	for i in 260:
		await ticks(1)
		if k.state == "move" and k.is_on_floor():
			break
	ok("climbs out on the jetty", k.global_position.y > w.WATER + .9, "%s y %.2f" % [k.state, k.global_position.y])
	up()

func _camera() -> void:
	# three rings in a row without touching the ground
	await stand(Vector3(-19, .1, -5))
	var got := 0
	for ring: Vector3 in [Vector3(-19, 12.2, -12), Vector3(-11, 13.0, -9), Vector3(-3, 12.0, -4)]:
		var from := k.global_position
		var d := ring - (from + Vector3.UP * 1.5)
		w.cam.yaw = atan2(-d.x, -d.z)
		w.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		w.cam.snap()
		await ticks(2)
		await tap("hook")
		for i in 90:
			await ticks(1)
			if k.state == "move" and k.global_position.distance_to(ring) < 3.2:
				got += 1
				break
	ok("chain of three hooks", got == 3 and not k.is_on_floor(), got)
	up()
	# the view never enters a wall: a narrow corridor, a low roof and the arena edge, from every side
	var walls := [block(pad + Vector3(0, -.25, 0), Vector3(8, .5, 20)), block(pad + Vector3(-1.1, 2, 0), Vector3(1, 4, 20)), block(pad + Vector3(1.1, 2, 0), Vector3(1, 4, 20)), block(pad + Vector3(0, 3, 6), Vector3(3, 1, 8))]
	var ball := SphereShape3D.new()
	ball.radius = .10
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	var bad := 0
	var n := 0
	for spot: Vector3 in [pad + Vector3(0, .05, 0), pad + Vector3(0, .05, 6), Vector3(-52, 3, -6), Vector3(-19, .1, 1.5)]:
		await stand(spot)
		await ticks(30)
		for i in 72:
			w.cam.yaw = TAU * i / 24.0
			w.cam.pitch = [-.9, -.2, .5][i / 24]
			await ticks(1)
			await get_tree().process_frame
			q.transform = Transform3D(Basis(), w.cam.eye())
			n += 1
			if not k.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				bad += 1
				print("      inside at ", spot, " yaw ", i % 24 * 15, " pitch ", w.cam.pitch, " arm ", w.cam._dist, " eye ", w.cam.eye())
	ok("the view stays out of walls", bad == 0, "%d of %d views inside" % [bad, n])
	await free_all(walls)

## Real arena, real approaches: every edge Kit can grab must be climbable, and a flying enemy must attack a moving player.
func _ledges2() -> void:
	await _ledges(1)

func _ledges3() -> void:
	await _ledges(2)

## Every edge of every box, in three parts side by side.
func _ledges(part := 0) -> void:
	var nr := -1
	var grabs := 0
	var stuck: Array = []
	for body: StaticBody3D in w.find_children("*", "StaticBody3D", true, false):
		for c: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			if not c.shape is BoxShape3D:
				continue
			var h: Vector3 = c.shape.size / 2
			if h.y > 6.0:
				continue
			nr += 1
			if nr % 3 != part:
				continue
			for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				for along: float in [-.98, -.8, 0.0, .8, .98]:
					var other := side.cross(Vector3.UP)
					var edge: Vector3 = c.global_transform * (side * h + other * (along * absf(other.dot(h))) + Vector3.UP * h.y)
					var out: Vector3 = (c.global_transform.basis * side).normalized()
					if absf(out.y) > .1:
						continue
					for turn: float in [-.6, 0.0, .6]:
						for how: String in ["Space", "holding W"]:
							up()
							k.place(edge + out * .42 - Vector3.UP * 1.75)
							var dir := -out.rotated(Vector3.UP, turn)
							k.yaw = atan2(dir.x, dir.z)
							w.cam.yaw = k.yaw + PI
							k._regrab = 0.0
							Input.action_press("fwd")
							var hung := false
							for i in 14:
								await ticks(1)
								if k.state == "hang":
									hung = true
									break
							if not hung:
								break
							grabs += 1
							var low: float = k.ledge.spot().y
							if how == "Space":
								up()
								await ticks(6)
								await tap("jump")
							var climbs := ""
							for i in 60:
								climbs += "%s%.1f,%.1f " % [k.state[0], k.global_position.x, k.global_position.y] if i % 6 == 0 else ""
								if k.state in ["hang", "climb"]:
									await ticks(1)
							up()
							if k.state in ["hang", "climb"] or k.global_position.y < low + 1.4:
								stuck.append([edge.snapped(Vector3.ONE * .1), out.snapped(Vector3.ONE * .1), turn, how, k.state, k.global_position.snapped(Vector3.ONE * .01), climbs])
	up()
	ok("every edge that can be grabbed can be climbed", stuck.is_empty(), "%d of %d stuck" % [stuck.size(), grabs])
	for x in stuck.slice(0, 14):
		print("      ", x)

func _flyers() -> void:
	for how: String in ["at the bell", "running in circles", "standing in the ring"]:
		clear()
		await stand(w.BELL + Vector3(0, .1, 1) if how == "at the bell" else Vector3(0, .1, -10), PI)
		w.spawn("kiteray", Vector3(0, 0, -16))
		w.spawn("kiteray", Vector3(-6, 0, -13))
		var dives := 0
		var hits := 0
		var was := {}
		for i in 1500:
			if how == "running in circles":
				k.stamina = 100.0
				Game.mouse_steers = true
				Input.action_press("fwd")
				w.cam.yaw += .025
			var hp := k.health
			await ticks(1)
			hits += int(k.health < hp)
			k.health = 100.0
			for e in w.foes:
				dives += int(e.state in ["attack", "special"] and was.get(e) not in ["attack", "special"])
				was[e] = e.state
		up()
		Game.mouse_steers = false
		ok("two kiterays attack someone " + how, dives >= 5 and hits >= 2, "%d dives, %d hits in 25 s" % [dives, hits])
	clear()

## Every special hurts whoever ignores it, cannot be parried, and can be avoided.
func _special() -> void:
	Enemy.specials = true
	for q: Array in [["oilskin", "leap", 5.5], ["doorman", "charge", 5.5], ["doorman", "spin", 1.8], ["urchin", "burst", 1.6], ["kiteray", "slam", 3.0]]:
		for how: String in ["ignored", "parried", "rolled away from"]:
			clear()
			await stand(Vector3(0, .1, -9), PI)
			var e: Enemy = w.spawn(q[0], Vector3(0, 0, -9 - q[2]))
			await ticks(3)
			e.yaw = 0.0 if q[1] != "spin" else PI
			e._behind = 9.0 if q[1] in ["spin", "burst"] else 0.0
			e.state = "circle" if q[0] == "kiteray" else "idle" if q[0] == "urchin" else "chase"
			e._next = 0.0
			ok_quiet(e._try_special(q[1]), "%s starts" % q[1])
			var warned := 0
			while e.state == "tell" and warned < 200:
				await ticks(1)
				warned += 1
			# parry and roll at the moment the blow is seen to start
			if q[1] in ["leap"]:
				await ticks(12)
			elif q[1] == "charge":
				await ticks(10)
			if how == "parried":
				await tap("parry")
			elif how == "rolled away from":
				Input.action_press("back" if q[1] in ["spin", "burst"] else "right")
				await tap("dash")
			await ticks(60)
			up()
			if how == "rolled away from":
				ok("%s: a roll gets away" % q[1], k.health == 100.0, k.health)
			else:
				ok("%s: %s, it hits for %d after %.2f s of warning" % [q[1], how, Enemy.SPECIAL[q[1]][1], warned / 60.0], absf(100.0 - k.health - Enemy.SPECIAL[q[1]][1]) < .1, 100.0 - k.health)
	# feet on the ground, whatever the legs are doing
	for kind: String in ["oilskin", "doorman"]:
		clear()
		await stand(Vector3(0, .1, -9), PI)
		var e: Enemy = w.spawn(kind, Vector3(0, 0, -15))
		Enemy.specials = false
		var high := {}
		var hips := []
		var slip := 0.0
		var last := {}
		for i in 420:
			k.health = 100.0
			await ticks(1)
			if i < 30:  # it drops in from 10 cm up
				continue
			var y := 9.0
			for s: String in ["L", "R"]:
				var at: Vector3 = e._sk.global_transform * e._sk.get_bone_global_pose(e._sk.find_bone("Foot." + s)).origin
				y = minf(y, at.y - e.global_position.y)
				if e._own_feet == 1.0 and e._feet[s].u >= 1.0 and last.has(s):
					slip = maxf(slip, Vector2(at.x - last[s].x, at.z - last[s].z).length())
				last[s] = at
			if e.state == "chase" and e._own_feet == 0.0:
				hips.append([i, (e._sk.global_transform * e._sk.get_bone_global_pose(e._sk.find_bone("Body")).origin).y - e.global_position.y])
			high[e.state] = maxf(high.get(e.state, 0.0), y)
		Enemy.specials = true
		ok("%s: the lower foot is on the ground" % kind, high.keys().all(func(q): return high[q] < (.20 if q == "chase" else .12)), high)  # a run has a moment in the air
		var jump := 0.0
		for i in range(1, hips.size()):
			if hips[i][0] == hips[i - 1][0] + 1:
				jump = maxf(jump, absf(hips[i][1] - hips[i - 1][1]))
		ok("%s: the hips glide in a run" % kind, hips.size() > 60 and jump < .03, "at most %.3f m in one tick, %d ticks" % [jump, hips.size()])
		print("      largest slip of a standing foot in one tick: %.3f m" % slip)
	# the Doorman keeps his face and chest behind his door
	clear()
	await stand(Vector3(0, .1, -9), PI)
	var m: Enemy = w.spawn("doorman", Vector3(0, 0, -15))
	var deep := {}
	for i in 1500:
		k.health = 100.0
		k.invuln = 1.0 if i % 500 < 400 else 0.0
		if i % 300 == 200:
			m.take_hit(1.0, 5.0, m.global_position + m.forward(), .4, false)
			m.hp = 80.0
			m.guard = 40.0
		await ticks(1)
		if i < 30 or not is_instance_valid(m) or m._door == null:
			continue
		var head: Transform3D = m._sk.global_transform * m._sk.get_bone_global_pose(m._sk.find_bone("Head"))
		var into: Transform3D = m._door.global_transform.affine_inverse()
		var name_: String = m.state + (" " + m.special if m.special else "")
		for q: Vector3 in m.FACE:
			var at := into * (head * q)
			if absf(at.x) < .51 and absf(at.y) < .86:
				deep[name_] = maxf(deep.get(name_, -9.0), snappedf(at.z + .05, .01))
	ok("the Doorman's face stays behind the door", deep.values().all(func(q): return q <= 0.0), deep)
	clear()
	# nobody can stand behind the door for free
	clear()
	await stand(Vector3(0, .1, -10), PI)
	var d: Enemy = w.spawn("doorman", Vector3(0, 0, -14))
	Game.mouse_steers = true
	var hurt := 0.0
	var back := 0
	for i in 900:
		k.health = 100.0
		k.stamina = 100.0
		var to := d.global_position - k.global_position
		to.y = 0
		w.cam.yaw = atan2(-to.x, -to.z)
		Input.action_press("right")
		if to.length() > 2.3:
			Input.action_press("fwd")
		else:
			Input.action_release("fwd")
		await ticks(1)
		back += int(rad_to_deg(d.forward().angle_to(-to)) > 60.0 and d.state in ["chase", "windup"])
		hurt += 100.0 - k.health
	up()
	Game.mouse_steers = false
	ok("running round a doorman does not get behind its door", back < 90, "%.1f of 15 s open, damage taken %.0f" % [back / 60.0, hurt])
	clear()

func ok_quiet(good: bool, what: String) -> void:
	if not good:
		ok(what, false)

func _stamina() -> void:
	var a := block(pad + Vector3(0, -.25, 0), Vector3(60, .5, 200))
	var start := pad + Vector3(0, .05, -90)
	await stand(start)
	await tap("dash")
	ok("Shift rolls", k.state == "roll", k.state)
	ok("a roll costs stamina", absf(k.stamina - 78.0) < .1, k.stamina)
	await stand(start)
	Input.action_press("fwd")
	Input.action_press("dash")
	await ticks(60)
	var z := k.global_position.z
	await ticks(60)
	ok("held Shift sprints at 9 m/s", absf(k.global_position.z - z - 9.0) < .2, "%.2f, clip %s" % [k.global_position.z - z, k.body.base.name])
	var s := k.stamina
	await ticks(60)
	ok("sprinting uses 14 a second", absf(s - k.stamina - 14.0) < .5, s - k.stamina)
	await ticks(300)
	ok("out of breath: back to running", not k.sprinting and k.velocity.length() < 6.7, "%.1f m/s, stamina %.0f" % [k.velocity.length(), k.stamina])
	up()
	await stand(start)
	await tap("parry")
	ok("a parry costs stamina", absf(k.stamina - 84.0) < .1, k.stamina)
	await ticks(150)
	ok("stamina comes back", k.stamina == 100.0, k.stamina)
	k._tire(100.0)
	await tap("parry")
	ok("no parry without breath", k.state == "move" and k.tired > 0.0, k.state)
	k.tired = 0.0
	await tap("light")
	ok("no blow without breath", k.state == "move" and k.tired > 0.0, k.state)
	for b: Array in [["light", 92.0], ["heavy", 80.0]]:
		await stand(start)
		k.body.set_armed(true)
		await tap(b[0])
		ok("a %s blow costs stamina" % b[0], k.state == "attack" and absf(k.stamina - b[1]) < .1, k.stamina)
	await stand(start)
	k.body.set_armed(true)
	var blows := [0]
	var count := func(what: String, _way: Vector3) -> void: blows[0] += int(what.begins_with("light"))
	k.acted.connect(count)
	for i in 300:                           # nothing but hammering the button
		if k.winded:
			break
		await tap("light")
	k.acted.disconnect(count)
	ok("hammering leaves Kit winded", k.winded and blows[0] == 13, blows)
	await ticks(75)
	ok("but not for long", not k.winded, k.stamina)
	await stand(start)
	k._tire(60.0)
	k.sword.on_parry()
	ok("a parry that lands gives breath back", absf(k.stamina - 70.0) < .1, k.stamina)
	await stand(start)
	var h := Node3D.new()
	h.add_to_group("hook")
	w.add_child(h)
	h.global_position = k.global_position + Vector3.UP + Vector3(0, .5, .866) * 13.0
	w.cam.pitch = .5
	await ticks(3)
	await tap("hook")
	ok("the rope costs stamina", absf(k.stamina - 85.0) < .1, k.stamina)
	h.queue_free()
	# looking and moving are separate
	await stand(start)
	Input.action_press("fwd")
	await ticks(20)
	var x := k.global_position.x
	z = k.global_position.z
	for i in 60:
		w.cam.yaw += .05
		await ticks(1)
	ok("turning the view does not bend the run", absf(k.global_position.x - x) < .05 and k.global_position.z - z > 6.0, "%.2f m aside, %.1f m on, view turned %.0f degrees" % [k.global_position.x - x, k.global_position.z - z, 180.0 / PI * 3.0])
	up()
	await ticks(20)
	var face := -(Vector3(sin(w.cam.yaw), 0, cos(w.cam.yaw)))
	var from := k.global_position
	Input.action_press("fwd")
	await ticks(40)
	ok("a new press goes where the player looks", (k.global_position - from).normalized().dot(face) > .97)
	up()
	# the bell
	await stand(w.BELL + Vector3(0, .1, 1))
	k.health = 40.0
	k.broth = 1
	w._bell_t = 9.0
	ok("the bell calls enemies", w.use(k) and w.foes.size() > 0)
	ok("and heals nothing", k.health == 40.0 and k.broth == 1, k.health)
	for e in w.foes.duplicate():
		e.take_hit(999, 999, e.global_position - e.forward(), 0, false)
	await ticks(2)
	ok("a won fight gives one broth", k.broth == 2, k.broth)
	await ticks(200)
	ok("the fallen come apart and go", w.find_children("*", "Enemy", true, false).is_empty())
	clear()
	await free_all([a])

# ---------- smoothness ----------

const WATCHED := ["hand_l", "hand_r", "foot_l", "foot_r", "head"]
var _track: Array = []

func _note() -> void:
	var row := []
	for b: String in WATCHED:
		row.append(k.body.global_basis.inverse() * (k.body.bone_at(b) - k.body.bone_at("pelvis")))
	_track.append(row)

## Sharpest and mean change of speed of hands, feet and head against the hips, in m/s^2, over some seconds.
func _jerks(seconds: float) -> Dictionary:
	_track.clear()
	var fps: float = Engine.get_physics_ticks_per_second() * _fine
	for i in int(seconds * fps):
		await get_tree().process_frame
		_note()
	var worst := {}
	var sum := 0.0
	for b in WATCHED.size():
		var m := 0.0
		for i in range(2, _track.size()):
			var a: float = (_track[i][b] - 2.0 * _track[i - 1][b] + _track[i - 2][b]).length() * fps * fps
			m = maxf(m, a)
			sum += a / WATCHED.size() / (_track.size() - 2)
		worst[WATCHED[b]] = roundi(m)
	return {"worst": worst, "mean": roundi(sum), "top": worst.values().max()}

var _fine := 1.0

func _smooth() -> void:
	var n := 0
	var from := Engine.get_physics_frames()
	while Engine.get_physics_frames() < from + 30:
		await get_tree().process_frame
		n += 1
	_fine = roundf(n / 30.0)
	print("      %d pictures a second" % (60 * _fine))
	await stand(Vector3(-30, .1, -5), PI / 2)
	k.body.look_at_point = Vector3.INF
	var steps := [["stand", [], []], ["start to run", ["fwd"], []], ["run", [], []], ["to a sprint", ["dash"], []], ["sprint", [], []], ["stop", [], ["fwd", "dash"]],
		["run again", ["fwd"], []], ["turn round", ["back"], ["fwd"]], ["jump", ["jump"], []], ["land", [], ["jump"]], ["stop again", [], ["back"]]]
	for q: Array in steps:
		k.stamina = 100.0
		for a: String in q[1]:
			Input.action_press(a)
		for a: String in q[2]:
			Input.action_release(a)
		if q[0] == "to a sprint":
			k.sprinting = true
		var r: Dictionary = await _jerks(.4 if q[0] == "jump" else .6)
		print("      %-13s sharpest %5d  mean %4d  %s  %s" % [q[0], r.top, r.mean, r.worst, k.body.base.name])
		if q[0] in ["run", "sprint"]:
			ok("%s: hands and head move evenly" % q[0], maxf(r.worst.hand_l, maxf(r.worst.hand_r, r.worst.head)) < (250 if q[0] == "run" else 450), r.worst)
		ok("%s: no jerk" % q[0], r.top < 1300, r.top)
	up()

# ---------- Longberth ----------

## Runs to a point the way a player would; jumps on request. True if Kit got there.
func walk(to: Vector3, secs := 8.0, jump_at := 0.0) -> bool:
	var jumped := jump_at <= 0.0
	for i in int(secs * 60):
		var d := to - k.global_position
		var flat := Vector2(d.x, d.z).length()
		if flat < .45 and absf(d.y) < .8:
			up()
			await ticks(4)
			return true
		w.cam.yaw = atan2(d.x, d.z) + PI
		Input.action_press("fwd")
		if not jumped and flat < jump_at and k.is_on_floor():
			jumped = true
			Input.action_press("jump")
		elif i % 20 == 19:
			Input.action_release("jump")
		await ticks(1)
	up()
	return false

## Over Pim's crates: a jump, a step across, then an edge to catch.
func _to_loft() -> bool:
	return await walk(Vector3(-18, 9.2, -6.4), 4, 2.2) and await walk(Vector3(-16, 9.2, -6.9), 4) and await walk(Vector3(-13.6, 11.6, -7), 5, 2.2)

func _press(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	Input.parse_input_event(e)

## Waits for a film to end, by watching it or by keeping a key down. Returns how long it took.
func _watch_film(skip: bool) -> float:
	var n := 0
	while w.hud.film and n < 1500:
		if skip and n == 55:
			_press(true)
		await ticks(1)
		n += 1
	if skip:
		_press(false)
	await get_tree().process_frame
	return n / 60.0

## The net float never goes through Kit, whatever the two of them do.
func _float_gap() -> void:
	var f: NetFloat = w._float
	var least := [9.0]
	var see := func() -> void: least[0] = minf(least[0], f.gap())
	get_tree().physics_frame.connect(see)
	var never := func(what: String) -> void:
		ok("the float does not go through Kit: " + what, least[0] > -.03, "%.3f m" % least[0])
		least[0] = 9.0
	var calm := func(x: float) -> void:
		up()
		f._to("recover")
		f._off = Vector2.ZERO
		f._speed = Vector2.ZERO
		f._swing = []
		await stand(w.FLOAT + Vector3(x, -1.3, 0), -PI / 2)
		k.health = 100.0
		least[0] = 9.0
	w.lesson.on = false
	for x: float in [1.6, 1.0]:
		await calm.call(x)
		for b: String in ["light", "light", "light", "heavy"]:
			await tap(b)
			await ticks(35 if b == "light" else 70)
		never.call("blows from %.1f m" % x)
	await calm.call(2.6)
	Input.action_press("fwd")
	w.cam.yaw = PI / 2
	await ticks(70)
	var passed: bool = k.global_position.x < w.FLOAT.x - .5
	ok("walking through its place pushes it aside", passed, "%.1v" % k.global_position)
	never.call("walking into it")
	for x: float in [.9, .7, .1]:
		await calm.call(x)
		Input.action_press("fwd")
		await tap("jump")
		await ticks(60)
		ok("a jump into it meets it", least[0] < .05, "%.2f m" % least[0])
		never.call("jumping from %.1f m" % x)
	# the swings, with the lesson's own waiting off so that nothing helps
	var swing := func(first: String, x: float, act: Callable) -> void:
		await calm.call(x)
		f.touched = -1.0
		f._sign_t = 0.0
		f._to(first)
		await act.call()
	for x: float in [1.0, 1.4, 1.9]:
		for q: Array in [["tell", 1.35], ["windup", .69]]:
			var from := Vector3.ZERO
			await swing.call(q[0], x, func(): await _until(func(): return f.touched >= 0.0, 120))
			from = k.global_position
			ok("standing at %.1f m: it bumps Kit when the sign says" % x, absf(f.touched - q[1]) < .05 and k.state == "move", "%.2f s for %.2f" % [f.touched, q[1]])
			await ticks(12)
			Input.action_press("back")
			await ticks(12)
			ok("no damage, and in control at once", k.health == 100.0 and k.state == "move" and k.velocity.length() > 2.0 and k.global_position.distance_to(from) < 1.5, "%.1f m/s" % k.velocity.length())
			await ticks(40)
			never.call("standing")
	for key: String in ["fwd", "back", "left", "right", ""]:
		await swing.call("tell", 1.4, func():
			await ticks(66)
			if key:
				Input.action_press(key)
			await tap("dash")
			await ticks(28))
		ok("a roll gets away untouched: " + (key if key else "no direction"), f.touched < 0.0 and least[0] > 0.0, "%.2f m" % least[0])
		await ticks(50)
		never.call("rolling")
	for x: float in [1.0, 1.4, 1.9]:
		await swing.call("windup", x, func():
			await ticks(36)
			await tap("parry")
			await ticks(5))
		ok("parried at %.1f m: it stops at the blade" % x, f.state == "stagger" and absf(f.touched - .69) < .05 and least[0] > .0, "%s, %.2f s, %.2f m" % [f.state, f.touched, least[0]])
		await ticks(50)
		never.call("parrying")
	get_tree().physics_frame.disconnect(see)
	# nothing else stands in its way
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	q.shape.radius = NetFloat.ROUND
	q.collision_mask = 1
	var free := true
	for i in 48:
		for r: float in [0.0, .8, 1.5, NetFloat.FAR]:
			q.transform.origin = f._place(Vector2.from_angle(TAU * i / 48) * r)
			free = free and k.get_world_3d().direct_space_state.intersect_shape(q).is_empty()
	ok("nothing solid within its reach", free)
	await calm.call(3.0)

## What a save owns.
func _owns(story: Dictionary, level := 1) -> Array:
	Game.reset()
	Game.level = level
	Game.story = story
	Game.store()
	Game.restore()
	return [Game.owns("sword"), Game.owns("rewind")]

func _villagenew() -> void:
	await ticks(30)
	var armed := func() -> bool: return k.body._mesh.sword_hip.visible or k.body._mesh.sword_hand.visible
	var strikes := func() -> bool:
		await stand(w.START, -PI / 2)
		await tap("light")
		await ticks(3)
		var hit: bool = k.state == "attack"
		await ticks(60)
		await tap("parry")
		var turned: bool = k.state == "parry"
		await ticks(60)
		return hit and turned if Game.owns("sword") else hit or turned
	ok("a new game: no sword on the hip, no blows, no parry", not armed.call() and not await strikes.call())
	k.charges = 3.0
	w.hud._note = ""
	await ticks(60)
	await tap("rewind")
	ok("and no rewind", not Game.rewinding and w.hud._note == "" and not w.hud.could_rewind())
	var kinds := {}
	for i in 300:
		for c: String in Game.make_offer(true):
			kinds[Game.CARDS[c][1]] = true
	ok("nor cards for it", "Rewind" not in kinds and "Hook" in kinds, kinds.keys())
	k.invuln = 0.0
	k.take_hit(999, k.global_position + Vector3.FORWARD, false)
	await ticks(3)
	ok("a killing blow kills, without a pause", k.state == "dead" and not get_tree().paused, k.state)
	await ticks(140)
	ok("and Kit is back at the checkpoint", k.state == "move" and k.health > 90.0)
	# the breach
	await stand(Vector3(4, .1, -5), PI)
	var out: bool = await walk(Vector3(6.5, 0, -13), 3)
	ok("the breach is shut, and Marrin says why", not out and k.global_position.z > -9.2 and w.speech.size() == 2 and "Marrin" in w.speech[0], "%.1v" % k.global_position)
	await stand(Vector3(4, .1, -4), PI)
	ok("her voice stops behind Kit", w.speech.is_empty(), "%.1v" % k.global_position)
	Game.story.signed = true
	ok("the way leads to Marrin", "Marrin" in w.goal() and w.route().any(func(p): return p.x < -12.0 and p.y == w.MID), w.goal())
	await stand(Vector3(-5.2, 4.1, 1.6), -PI / 2)
	ok("and can be walked", await walk(Vector3(-13.6, 4, 2.2)) and await walk(Vector3(-13.6, 4, -1.6)) and await walk(Vector3(-15.0, 4, -1.8)) and "Marrin" in w.prompt(), "%.1v %s" % [k.global_position, w.prompt()])
	var from := k.global_position
	await tap("use")
	var secs := await _watch_film(false)
	ok("the scene: 15 to 20 s, then Kit is where they were", secs > 15.0 and secs < 20.0 and k.global_position.distance_to(from) < .3 and k.is_physics_processing(), "%.0f s" % secs)
	ok("Kit has the sword and three broths", Game.owns("sword") and not Game.owns("rewind") and armed.call() and k.broth == 3)
	ok("it cuts and parries", await strikes.call())
	await stand(Vector3(4, .1, -5), PI)
	ok("the breach is open", await walk(Vector3(6.5, 0, -13)), "%.1v" % k.global_position)
	# the net float
	var l: Lesson = w.lesson
	Game.story.merge({"l_look": true, "l_move": true, "l_jump": true, "l_ledge": true, "l_roll": true})
	l.on = true
	await stand(w.FLOAT + Vector3(1.3, -1.2, 0), -PI / 2)
	await ticks(10)
	ok("at the net float: strike", l.now == "strike", l.now)
	for i in 3:
		await tap("light")
		await ticks(50)
	await _learned("strike", "on the float")
	await tap("heavy")
	await ticks(5)
	await _learned("heavy", "on the float")
	for q: Array in [["dodge", "dash"], ["parry", "parry"]]:
		await stand(w.FLOAT + Vector3(1.3, -1.2, 0), -PI / 2)
		ok("it swings back: " + q[0], await _until(func(): return l.holding == q[0], 900), w._float.state)
		Input.action_press(q[1])
		await _until(func(): return l.holding == "", 30)
		up()
		await ticks(30)
		await _learned(q[0], "without a scratch")
	ok("unhurt, and time runs", k.health == Game.stat("max_health") and Engine.time_scale == 1.0)
	await ticks(200)
	ok("then it only hangs there", w._float.state == "chase" and l.pupil == null, w._float.state)
	await _float_gap()
	l.on = false
	# skipped, and saves
	Game.new_game()
	k.body.set_armed(false)
	w._shut_breach()
	w.add_child(Gifts.Sword.new())
	secs = await _watch_film(true)
	ok("skipped: the sword all the same", secs < 4.0 and Game.owns("sword") and w._bar == null, "%.1f s" % secs)
	ok("older saves keep both", _owns({"coat": true}) == [true, true] and _owns({}, 3) == [true, true])
	ok("new ones keep what they have earned", _owns({"earns": true, "opening": true}) == [false, false] and _owns({"earns": true, "sword": true}) == [true, false] and _owns({"earns": true, "sword": true, "rewind": true}) == [true, true])

## The film: every picture by itself, one press on, or a held key out. Always ends with Kit where they were, in the player's hands.
func _opening() -> void:
	ok("no film in tests", w.hud.film == null and not Game.story.get("opening", false))
	var press := _press
	var free := func(what: String) -> void:
		await ticks(6)
		var from := k.global_position
		var good: bool = w.hud.film == null and k.is_physics_processing() and w.cam.camera.current and from.distance_to(w.START) < .4 and k.state == "move"
		Input.action_press("fwd")
		await ticks(40)
		up()
		ok(what, good and k.global_position.x < from.x - 1.0 and Game.story.get("opening", false), "%.1v %s" % [k.global_position, k.state])
	await stand(w.START, -PI / 2)
	var f: Opening = w.film()
	var seen := []
	var n := 0
	while is_instance_valid(f) and n < 5000:
		if f.shot < Opening.SHOTS.size() and f.shot not in seen:
			seen.append(f.shot)
		n += 1
		await ticks(1)
	ok("the film runs through", seen.size() == Opening.SHOTS.size() and n > 40 * 60 and n < 62 * 60, "%d pictures, %.0f s" % [seen.size(), n / 60.0])
	await free.call("and ends with Kit in the player's hands")
	Game.story = {}
	await stand(w.START, -PI / 2)
	f = w.film()
	var steps := []
	for i in 3:
		press.call(true)
		await ticks(3)
		steps.append(f.shot)
		press.call(false)
		await ticks(3)
	ok("one press, one picture", steps == [1, 2, 3], steps)
	press.call(true)
	await ticks(56)
	press.call(false)
	ok("a held key ends it", not is_instance_valid(f) or f.shot >= Opening.SHOTS.size())
	await free.call("and Kit is free, and did not jump")

func _learned(what: String, on: String) -> void:
	await ticks(3)
	ok("%s %s" % [what, on], Lesson.known(what) and w.lesson.now != what, w.lesson.now)

func _villagelessons() -> void:
	var l: Lesson = w.lesson
	ok("no lessons in tests", not l.on and l.now == "")
	l.on = true
	await stand(w.START, -PI / 2)
	await ticks(60)
	ok("first: look", l.now == "look" and "loft" in w.hud.world.lesson.goal(), l.now)
	for i in 40:
		w.cam.yaw += .04
		await ticks(1)
	await _learned("look", "by turning the view")
	ok("then: walk", l.now == "move", l.now)
	await walk(Vector3(9, 8, 3))
	await _learned("move", "by walking")
	await stand(Vector3(-20.4, 8.1, -5.6), PI / 2)
	ok("at the crates: jump", l.now == "jump", l.now)
	ok("Pim's loft is reached", await _to_loft(), "%.1v" % k.global_position)
	await _learned("jump", "over the crates")
	await _learned("ledge", "by catching the edge")
	ok("and the errand is Osk's again", "Osk" in w.goal() and l.goal() == "")
	await stand(Vector3(-3, 4.1, 2.6), PI)
	ok("on the market deck: roll", l.now == "roll", l.now)
	await tap("dash")
	await _learned("roll", "by rolling")
	var z := -24.0
	await stand(Vector3(w.way(z), w.height(w.way(z), z) + .1, z), PI)
	ok("outside: sprint", l.now == "sprint", l.now)
	Input.action_press("fwd")
	Input.action_press("dash")
	await ticks(100)
	up()
	await _learned("sprint", "by keeping the key held")
	Game.restore()
	await stand(w.START, -PI / 2)
	await ticks(30)
	ok("what is learned is saved and stays learned", l.now == "" and Lesson.known("ledge"), Game.story.keys())
	# someone who already does it is never told
	Game.story = {}
	l._turned = 0.0
	await stand(Vector3(-3, 4.1, 2.6), PI)
	await tap("dash")
	ok("a move already made is not taught", Lesson.known("roll") and l.now != "roll")
	ok("keys are read from the bindings", Lesson.key("parry") == "Q" and Lesson.key("light") == "Left mouse" and Lesson.key("dash") == "Shift", [Lesson.key("parry"), Lesson.key("light"), Lesson.key("dash")])
	var bell: String = k.call_.caption
	Game.sound = false
	ok("sound off is silent", AudioServer.is_bus_mute(0))
	Game.sound = true
	ok("and on again", not AudioServer.is_bus_mute(0), bell)

func _village() -> void:
	var B: Vector3 = w.BELL
	await ticks(30)
	ok("Kit wakes on the top deck", absf(k.global_position.y - 8.0) < .2 and k.is_on_floor(), "%.2v" % k.global_position)
	# the way out, on foot, without a jump
	var t0 := Engine.get_physics_frames()
	var route := [Vector3(9, 8, 2.2), Vector3(.2, 4, 2.2), Vector3(-3, 4, 2.6)]
	for p: Vector3 in route:
		ok("way down to %.0v" % p, await walk(p), "%.1v" % k.global_position)
	ok("told to sign out first", "Osk" in w.goal(), w.goal())
	for i in 5:
		await tap("use")
		await ticks(6)
	ok("Osk has signed Kit out", Game.story.get("signed", false) and "hull" in w.goal(), w.goal())
	for p: Vector3 in [Vector3(-5.2, 4, 1.6), Vector3(-5.2, 4, -5), Vector3(4, 0, -5), Vector3(6.5, 0, -13)]:
		ok("way out to %.0v" % p, await walk(p), "%.1v" % k.global_position)
	ok("the talk ended when Kit left", w.speech.is_empty())
	for z: float in [-20, -28, -36, -44, -50]:
		ok("path at %d" % z, await walk(Vector3(w.way(z), w.height(w.way(z), z), z)), "%.1v" % k.global_position)
	print("way out took %.0f s with the talk" % ((Engine.get_physics_frames() - t0) / 60.0))
	# round the top: gallery, bell, crates, loft
	await stand(Vector3(9.2, 8.1, 5), 0.0)
	for p: Vector3 in [Vector3(9.5, 8, 8.3), Vector3(-9.6, 8, 8.0), Vector3(-10.8, 8, 4.0), Vector3(-17.6, 8, -1.0)]:
		ok("round the gallery %.0v" % p, await walk(p), "%.1v" % k.global_position)
	ok("the bell can be rung", await walk(B + Vector3(1.4, 0, 0)) and "Ring" in w.prompt(), w.prompt())
	w._bell_t = 9.0
	await tap("use")
	await ticks(5)
	ok("ringing is remembered", "longberth" in Game.bells, Game.bells)
	Game.bells.append("kelpstand")
	ok("and offers the other bell", "Muster Basin" in w.prompt(), w.prompt())
	var climbed := 0
	for i in 5:
		await stand(Vector3(-20.4, 8.1, -5.6), PI / 2)
		if await _to_loft():
			climbed += 1
	ok("crates lead up to Pim", climbed == 5, "%d of 5  %.1v" % [climbed, k.global_position])
	# everyone can be reached and has a full talk
	for v: Villager in w.people:
		var f := v.global_transform.basis.z.normalized()
		await stand(v.global_position + f * 1.35 + Vector3.UP * .15, v.rotation.y + PI)
		await ticks(20)
		var heard := 0
		v.said = 0
		v.talking = false
		var near: bool = absf(k.global_position.y - v.global_position.y) < .8 and v.called in w.prompt()
		k.health = 40.0
		for i in 12:
			await tap("use")
			await ticks(3)
			if w.speech.is_empty():
				break
			heard += 1
		ok("talk with " + v.called, near and heard == v.lines.size(), "%s, %d of %d lines, health %.0f" % [w.prompt(), heard, v.lines.size(), k.health])
		await tap("use")
		ok("  and again later", w.speech.size() == 2)
		while w.speech:
			await tap("use")
			await ticks(2)
	# Mister Lowe's coat: whoever hears of it first gets the letter
	for who: String in ["constance", "man"]:
		Game.story = {"signed": true, "coat": true}
		for v: Villager in w.people:
			v.lines = w.PEOPLE[v.id][4]
			v.talking = false
		w._with = null
		w._coat_news()
		var v: Villager = w.people.filter(func(p): return p.id == who)[0]
		var pim: Villager = w.people.filter(func(p): return p.id == "pim")[0]
		await stand(v.global_position + v.global_transform.basis.z.normalized() * 1.35 + Vector3.UP * .15, v.rotation.y + PI)
		await ticks(10)
		for i in 4:
			await tap("use")
			await ticks(3)
		ok("the letter goes to " + v.called, Game.story.get("coat_to", "") == who and w.speech.is_empty() and "coat" in pim.lines[0], Game.story)
	# nobody falls through or gets out: run and jump in random directions from many places
	w._gone = true       # stay here even beyond the exit
	var out := 0
	var stuck := 0
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 40:
		var from: Vector3 = [Vector3(14, 8.1, 3), Vector3(-14, 8.1, 0), Vector3(-8, 4.1, 3), Vector3(5, .1, -3), Vector3(0, .1, -20), Vector3(-30, 6, 10), Vector3(36, 6, -30), Vector3(-20, 6, -46)][i % 8]
		await stand(from, r.randf() * TAU)
		Input.action_press("fwd")
		for j in 5:
			w.cam.yaw += r.randf_range(-.8, .8)
			await tap("jump")
			await ticks(36)
		var p := k.global_position
		var lowest: float = w.height(p.x, p.z) - .5
		if p.y < lowest or absf(p.x) > 52 or p.z > 32 or p.z < -62:
			out += 1
			print("   out at ", p, " from ", from)
		if k.state not in ["move", "hang", "climb", "roll"]:
			stuck += 1
	up()
	ok("no way through floor, hull or edges", out == 0, "%d of 40, odd states %d" % [out, stuck])

# ---------- what enemies know, and how they get about ----------

## An enemy at a place on the pad that has not been called by a bell: it has to find Kit by itself.
func _watcher(kind: String, at: Vector3, yaw: float) -> Enemy:
	var e: Enemy = w.spawn(kind, Vector3.ZERO)
	e.called = false
	e.leash = 22.0
	e.global_position = at
	e.home = at
	e.yaw = yaw
	e.reset_physics_interpolation()
	return e

func _gone_foes() -> void:
	for e: Enemy in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()
	Game.attackers.clear()
	await ticks(3)

func _brain() -> void:
	var floor_ := block(pad + Vector3(0, -.5, 0), Vector3(60, 1, 60))
	var wall := block(pad + Vector3(0, 1.5, 0), Vector3(10, 3, .6))
	var thin := block(pad + Vector3(14, 1.5, 0), Vector3(8, 3, .2))
	var place := Node3D.new()
	w.add_child(place)
	for b in [floor_, wall, thin]:
		b.reparent(place)
	w.navigate(place)
	await ticks(10)
	# 1. a wall between them: it must not know
	await stand(pad + Vector3(0, .1, 4), PI)
	var e := _watcher("oilskin", pad + Vector3(0, .1, -5), 0.0)
	await ticks(150)
	ok("does not see through a wall", e.state == "idle", e.state)
	await _gone_foes()
	# 2. in the open, but facing away: notices only from close by
	await stand(pad + Vector3(0, .1, 12), PI)
	e = _watcher("oilskin", pad + Vector3(0, .1, 22), 0.0)
	await ticks(120)
	ok("does not see what is behind it", e.state == "idle", e.state)
	k.place(e.global_position - Vector3(0, 0, 2.5))
	await ticks(60)
	ok("but hears Kit from close by", e.state != "idle", e.state)
	await _gone_foes()
	# 3. facing Kit: a short moment, then it comes
	await stand(pad + Vector3(0, .1, 12), PI)
	e = _watcher("oilskin", pad + Vector3(0, .1, 22), PI)
	var n := 0
	while e.state == "idle" and n < 120:
		await ticks(1)
		n += 1
	ok("sees Kit in front, after a moment", n >= 12 and n <= 40, "%.2f s" % (n / 60.0))
	# 4. Kit slips behind the wall: it goes to where it lost Kit, looks round, gives up
	await _gone_foes()
	await stand(pad + Vector3(0, .1, 3), PI)
	e = _watcher("oilskin", pad + Vector3(0, .1, 13), PI)
	await ticks(30)
	var states := {}
	n = 0
	while e.state != "return" and n < 900:
		await ticks(1)
		k.place(pad + Vector3(0, .1, -4))
		states[e.state] = true
		n += 1
	ok("loses Kit, searches, goes home", e.state == "return" and "search" in states and n > 120, "%s after %.1f s" % [e.state, n / 60.0])
	await _gone_foes()
	# 5. a wall in the way of one that was called: it walks round
	for kind: String in ["oilskin", "doorman"]:
		await stand(pad + Vector3(0, .1, 5), PI)
		e = _watcher(kind, pad + Vector3(0, .1, -5), 0.0)
		e.called = true
		e.leash = 70.0
		n = 0
		while e.global_position.distance_to(k.global_position) > 3.2 and n < 720:
			await ticks(1)
			k.health = 100.0
			n += 1
		ok(kind + " finds the way round a wall", n < 720, "%.1f s, %.1f m left" % [n / 60.0, e.global_position.distance_to(k.global_position)])
		await _gone_foes()
	# 6. no blow through a wall
	await stand(pad + Vector3(14, .1, .55), PI)
	e = _watcher("oilskin", pad + Vector3(14, .1, -.65), 0.0)
	k.health = 100.0
	for i in 3:
		e._to("attack")
		await ticks(30)
	ok("a blow does not go through a wall", k.health == 100.0, "health %.0f" % k.health)
	e.special = "leap"
	e._hit = false
	e._blast(3.0)
	ok("nor does a special", k.health == 100.0, "health %.0f" % k.health)
	await _gone_foes()
	# 7. on the edge of its sight it does not change its mind all the time
	await stand(pad + Vector3(20, .1, 10), PI)
	e = _watcher("oilskin", pad + Vector3(20, .1, -3), 0.0)
	var last := ""
	var turns := 0
	for i in 600:
		k.place(e.home + Vector3(0, 0, 13.0 + .8 * sin(i * .2)))
		await ticks(1)
		if (e.state == "idle") != (last == "idle"):
			turns += 1
		last = e.state
	ok("does not dither at the edge of its sight", turns <= 5, "%d changes in 10 s" % turns)
	await _gone_foes()
	free_all([place])
	# 8. the real arena: from anywhere on the sand to Kit
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var late := 0
	var longest := 0.0
	var kits := [Vector3(0, .1, -10), Vector3(-24, .1, 6.5), Vector3(-34, .1, -5), Vector3(10, .1, 20)]
	for i in 16:
		await stand(kits[i % 4], 0.0)
		var from := Vector3.ZERO
		while from == Vector3.ZERO or w.POOL.grow(2.0).has_point(Vector2(from.x, from.z)) or from.distance_to(k.global_position) > 30.0 \
				or not w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 9, from + Vector3.UP * (w.height(from.x, from.z) + .3), 9)).is_empty():
			from = Vector3(r.randf_range(-44, 14), 0, r.randf_range(-34, 24))
		var foe_: Enemy = w.spawn("oilskin", from)
		foe_._aware = true
		foe_._to("chase")
		var c := 0
		while foe_.global_position.distance_to(k.global_position) > 3.6 and c < 1500:
			await ticks(1)
			k.health = 100.0
			c += 1
		longest = maxf(longest, c / 60.0)
		if c >= 1500:
			late += 1
			print("   from %.1v to %.1v, stopped at %.1v" % [from, k.global_position, foe_.global_position])
		await _gone_foes()
	ok("reaches Kit from anywhere in the arena", late == 0, "%d of 16 did not, longest way %.1f s" % [late, longest])

# ---------- the forest edge ----------

func _at_s(s: float, lx := 0.0) -> Vector3:
	return w.on(s, lx)

## Walks along the way from one distance to another, in steps of 4 m.
func _along(from: float, to: float, lx := 0.0) -> bool:
	var s := from
	while s < to:
		s = minf(to, s + 4.0)
		if not await walk(_at_s(s, lx), 4.0):
			print("   stuck before s = %.0f at %.1v" % [s, k.global_position])
			return false
	return true

## Waits in real frames, since the world may stand still. True once the test holds.
func _until(test: Callable, frames: int) -> bool:
	for i in frames:
		if test.call():
			return true
		await get_tree().process_frame
	return false

func _forestnew() -> void:
	w._asleep = [false, false, false, false]
	Game.story.sword = true
	var over := func(jump: bool) -> void:      # as fast as Kit can
		w.bridge.u = -1.0
		w.bridge.shift(0.0)
		w.bridge._shape.disabled = false
		await stand(_at_s(99.0) + Vector3.UP * .1, PI)
		Input.action_press("fwd")
		Input.action_press("dash")
		for i in 400:
			await ticks(1)
			if jump and -k.global_position.z > 105.4:
				Input.action_press("jump")
			if w.hud.film or -k.global_position.z > 118.0:
				break
	await over.call(false)
	ok("the first time even a sprint falls, and time stops", w.hud.film != null and get_tree().paused and k.global_position.y > 5.5, "%.1v" % k.global_position)
	up()
	await get_tree().create_timer(1.0).timeout
	var arm: Vector3 = k.body.bone_at("hand_l") - k.body.bone_at("head")
	await get_tree().create_timer(1.0).timeout
	ok("Kit moves in it, tipped back, not one frozen picture", k.body.pitch < -.3 and arm.distance_to(k.body.bone_at("hand_l") - k.body.bone_at("head")) > .004, "%.3f" % arm.distance_to(k.body.bone_at("hand_l") - k.body.bone_at("head")))
	var secs := 2.0 + await _watch_film(false)
	ok("the scene: 10 to 15 s", secs > 10.0 and secs < 15.0 and not get_tree().paused, "%.0f s" % secs)
	ok("Kit can rewind, and hangs there until they do", Game.owns("rewind") and k.charges == 3.0 and w.lesson.holding == "rewind" and Engine.time_scale < .01)
	var y := k.global_position.y
	for i in 200:
		await get_tree().process_frame
	ok("still there", absf(k.global_position.y - y) < .1, "%.2f" % (k.global_position.y - y))
	Input.action_press("rewind")
	var was := k.global_position
	var leap := 0.0
	for i in 90:
		await get_tree().physics_frame
		leap = maxf(leap, was.distance_to(k.global_position))
		was = k.global_position
	up()
	ok("the way back is one movement, without a jump", leap < .8, "%.2f m in one tick" % leap)
	await ticks(10)
	ok("back on this side of a whole bridge", not w.bridge.broken() and k.global_position.y > 9.0 and -k.global_position.z < 107.0 and Engine.time_scale == 1.0 and k.charges < 2.2, "%.1v, %.1f" % [k.global_position, k.charges])
	await over.call(false)
	ok("now a sprint gets across", w.hud.film == null and -k.global_position.z > 117.5 and k.global_position.y > 9.0, "%.1v" % k.global_position)
	up()
	# with a jump; skipped; and nobody presses R
	Game.story.erase("rewind")
	await over.call(true)
	up()
	ok("a jump does not get over it either", w.hud.film != null, "%.1v" % k.global_position)
	secs = await _watch_film(true)
	ok("skipped: the rewind all the same", secs < 4.0 and Game.owns("rewind") and w.lesson.holding == "rewind", "%.1f s" % secs)
	w.lesson._held = Lesson.PATIENCE
	for i in 5:
		await get_tree().process_frame
	await ticks(120)
	ok("whoever does not press falls, and goes on", k.is_on_floor() and k.state == "move" and Engine.time_scale == 1.0 and k.global_position.y < 6.0, "%.1v" % k.global_position)
	# by the path below
	Game.story.erase("rewind")
	w.bridge.u = -1.0
	await stand(_at_s(97.0, -7.8) + Vector3.UP * .3, PI)
	for p: float in [104.0, 110.0]:
		await walk(_at_s(p, -7.8), 3)
		up()
		if w.hud.film:
			break
	ok("the path below leads to it too", w.hud.film != null, "%.1v" % k.global_position)
	await _watch_film(true)
	ok("and gives it", Game.owns("rewind") and get_tree().paused == false)
	w.lesson._let_go()

func _forestlessons() -> void:
	var l: Lesson = w.lesson
	Enemy.specials = true
	Game.story = {"l_look": true, "l_move": true, "l_roll": true, "l_sprint": true}
	l.on = true
	await stand(_at_s(6) + Vector3.UP * .1, PI)
	ok("in the forest: the hand bell", l.now == "ring", l.now)
	await tap("ring")
	await _learned("ring", "by ringing it")
	await stand(_at_s(28) + Vector3.UP * .1, PI)
	var e: Enemy = w.foes[0]
	e._aware = true
	ok("the first sailor teaches to strike", await _until(func(): return l.now == "strike", 300), l.now)
	var near := func() -> void:       # beside it, facing it
		var d: Vector3 = (k.global_position - e.global_position) * Vector3(1, 0, 1)
		k.global_position = e.global_position + d.normalized() * 1.4
		k.yaw = atan2(-d.x, -d.z)
		w.cam.yaw = k.yaw + PI
	for i in 8:
		near.call()
		await tap("light")
		await ticks(45)
		if Lesson.known("strike"):
			break
	await _learned("strike", "by three blows")
	ok("then the heavy blow", l.now == "heavy", l.now)
	near.call()
	await tap("heavy")
	await _learned("heavy", "by striking")
	await ticks(60)
	ok("it has not struck back, and lasts", e.alive() and k.health == 100.0 and e.hp >= 40.0, "hp %.0f, Kit %.0f" % [e.hp, k.health])
	# red: do nothing at first
	ok("the world holds its breath under the red sign", await _until(func(): return l.holding == "dodge", 1500), "%s %s" % [e.state, e.special])
	var hp := k.health
	for i in 200:
		await get_tree().process_frame
	ok("and waits", l.holding == "dodge" and k.health == hp and Engine.time_scale < .01)
	l._held = Lesson.PATIENCE       # the player never answers
	ok("but not for ever", await _until(func(): return l.holding == "" and Engine.time_scale == 1.0, 10))
	ok("then the blow falls", await _until(func(): return k.health < hp, 120), k.health)
	ok("and the lesson is still there", not Lesson.known("dodge") and "again" in w.hud._note, w.hud._note)
	ok("it comes again", await _until(func(): return l.holding == "dodge", 1500), e.state)
	hp = k.health
	Input.action_press("light")      # the wrong key swallows nothing
	for i in 5:
		await get_tree().process_frame
	Input.action_release("light")
	ok("the wrong key changes nothing", l.holding == "dodge")
	Input.action_press("dash")
	Input.action_press("left")
	for i in 40:
		await get_tree().process_frame
	up()
	ok("dodge learned by rolling, unhurt", Lesson.known("dodge") and k.health >= hp and Engine.time_scale == 1.0, "%.0f of %.0f" % [k.health, hp])
	# gold
	ok("and under the gold sign", await _until(func(): return l.holding == "parry", 1500), "%s %.1f" % [e.state, e.global_position.distance_to(k.global_position)])
	hp = k.health
	for i in 60:
		await get_tree().process_frame
	Input.action_press("parry")
	for i in 30:
		await get_tree().process_frame
	up()
	ok("parry learned by parrying, unhurt", Lesson.known("parry") and k.health >= hp and e.state == "stagger" and Engine.time_scale == 1.0, "%s, Kit %.0f" % [e.state, k.health])
	await ticks(5)
	ok("the teacher is an enemy like any other now", l.pupil == null)
	e.take_hit(500, 0, k.global_position, 0, false)
	await ticks(100)
	# time
	await stand(_at_s(20) + Vector3.UP * .1, PI)
	await ticks(60)
	k.take_hit(25, k.global_position + Vector3.FORWARD, false)
	await ticks(4)
	ok("a hit: the rewind", l.now == "rewind", l.now)
	Input.action_press("rewind")
	await ticks(20)
	up()
	await ticks(60)
	await _learned("rewind", "by going back")
	for q: Array in [[46.0, "jump"], [87.0, "ledge"]]:
		k.place(_at_s(q[0]) + Vector3.UP * .1)
		await ticks(5)
		ok("not learned yet, so taught here: " + q[1], l.now == q[1], l.now)
	l._hold("parry")
	w.remove_child(l)
	ok("leaving gives the time back", Engine.time_scale == 1.0)
	w.add_child(l)

## Runs at a gap and jumps at its edge, with a somersault in the air or without. True if Kit lands beyond it.
func _leap(edge: float, beyond: float, flip: bool) -> bool:
	await stand(_at_s(edge - 3.4) + Vector3.UP * .1, PI)
	Input.action_press("fwd")
	while -k.global_position.z < edge - .15:
		await ticks(1)
	Input.action_press("jump")
	await ticks(16)
	if flip:
		await tap("dash")
	for i in 90:
		await ticks(1)
		if k.is_on_floor() or k.state in ["hang", "climb"]:
			break
	up()
	return -k.global_position.z > beyond - .3 and k.global_position.y > -1.0

func _beat(i: int) -> void:
	for e: Enemy in w.foes.duplicate():
		if w._group[e] != i:
			continue
		e.guard = 0.0
		e.state = "chase"
		e.counter = ""
		while e.alive():
			e.take_hit(40.0, 0.0, k.global_position, 0.0, false)
	await ticks(3)

func _forest() -> void:
	await ticks(20)
	ok("Kit has no rope yet", not w.rope and k.hook.find() == null)
	# 1. the clearing: one sailor, in a coat, who has not noticed Kit
	ok("way to the clearing", await _along(0, 20), "%.1v" % k.global_position)
	ok("one sailor in a coat, still unaware", w.foes.size() == 1 and w.foes[0].is_in_group("coat") and w.foes[0].state == "idle", w.foes.map(func(e): return e.state))
	await _along(20, 35)
	for i in 240:
		await ticks(1)
		if w.foes[0].state != "idle":
			break
	ok("and then it comes", w.foes[0].state != "idle", w.foes[0].state)
	await _beat(0)
	ok("the coat lies there", w._coat != null)
	k.place(w._coat.global_position + Vector3(.5, .3, 0))
	await ticks(10)
	ok("and can be picked up", "coat" in w.prompt(), w.prompt())
	await tap("use")
	await ticks(3)
	ok("Kit reads the collar and the pocket", Game.story.get("coat", false) and w.speech.size() == 2)
	for i in 2:
		await tap("use")
		await ticks(3)
	ok("the talk ends", w.speech.is_empty())
	k.place(_at_s(33, -2.6) + Vector3.UP * .2)
	await ticks(10)
	await tap("use")
	var heard := 0
	while w.speech and heard < 20:
		heard += 1
		await ticks(3)
		await tap("use")
	ok("Dorrit's knot is remembered whole", heard == w.KNOT.size(), heard)
	# 2. the ditches
	ok("way to the first ditch", await _along(33, 49), "%.1v" % k.global_position)
	ok("3.0 m: a jump is enough", await _leap(52.0, 55.0, false), "%.1v" % k.global_position)
	ok("5.5 m: a jump is not enough", not await _leap(63.0, 68.5, false), "%.1v" % k.global_position)
	ok("5.5 m: with a somersault it is", await _leap(63.0, 68.5, true), "%.1v" % k.global_position)
	for q: Array in [[53.5, 50.0, 42.0, "first"], [66.0, 61.5, 55.6, "second"]]:
		await stand(_at_s(q[0], 1.0) + Vector3.UP * .2, 0.0)
		k.health = 100.0
		var out := await walk(_at_s(q[0], 6.8), 5) and await walk(_at_s(q[1], 6.8), 5) and await walk(_at_s(q[2], 6.8), 5)
		ok("a walk out of the %s ditch, back up" % q[3], out and k.global_position.y > -.6, "%.1v" % k.global_position)
	# 3. the lift
	await stand(_at_s(82.2) + Vector3.UP * .5, PI)
	ok("Kit stands on the raft and is told", "Cut" in w.prompt() and k.is_on_floor(), w.prompt())
	await tap("light")
	await ticks(150)
	ok("cut, it carries Kit up", k.global_position.y > 5.0, "%.2f" % k.global_position.y)
	await ticks(50)
	ok("onto the terrace", await walk(_at_s(87.5), 3) and k.global_position.y > 5.8, "%.1v" % k.global_position)
	await ticks(60 * 11)
	ok("the raft comes back by itself", w.lift.tied() and w.lift.position.y < .5, "%.2f" % w.lift.position.y)
	await stand(_at_s(82.2) + Vector3.UP * .5, PI)
	await tap("light")
	await ticks(70)
	var h := k.global_position.y
	Input.action_press("rewind")
	await ticks(90)
	Input.action_release("rewind")
	await ticks(20)
	ok("the rewind ties it down again", h > 1.5 and w.lift.tied() and k.global_position.y < .8, "%.2f to %.2f" % [h, k.global_position.y])
	# 4. the ledge
	await stand(_at_s(89.2) + Vector3.UP * .1, PI)
	Input.action_press("fwd")
	await ticks(8)
	Input.action_press("jump")
	for i in 150:
		await ticks(1)
		if k.state == "hang":
			await ticks(14)
			await tap("jump")
		if k.global_position.y > 9.2 and k.is_on_floor():
			break
	up()
	ok("up the 3.4 m ledge", k.global_position.y > 9.2, "%.1v %s" % [k.global_position, k.state])
	# 5. the bridge
	ok("way to the bridge", await _along(94, 102), "%.1v" % k.global_position)
	await stand(_at_s(103.0) + Vector3.UP * .1, PI)
	k.health = 90.0
	Input.action_press("fwd")
	for i in 200:
		await ticks(1)
		if k.global_position.y < 6.0 and k.is_on_floor():
			break
	ok("a run is too slow: it falls, and hurts nobody", w.bridge.broken() and k.global_position.y < 6.0 and k.health >= 90.0, "%.1v, health %.0f" % [k.global_position, k.health])
	up()
	await ticks(20)
	ok("Kit is told of the rewind", "R " in w.prompt(), w.prompt())
	k.charges = 3.0
	Input.action_press("rewind")
	for i in 100:
		await ticks(1)
		if not Game.rewinding and i > 5:
			break
	Input.action_release("rewind")
	await ticks(5)
	ok("the rewind mends it", not w.bridge.broken() and k.global_position.y > 9.0 and -k.global_position.z < 106.5, "%.1v clock %.2f" % [k.global_position, w.bridge.u])
	await stand(_at_s(101.0) + Vector3.UP * .1, PI)
	w.bridge.u = -1.0
	Input.action_press("fwd")
	Input.action_press("dash")
	for i in 200:
		await ticks(1)
		if -k.global_position.z > 117.0:
			break
	up()
	ok("a sprint gets across", -k.global_position.z > 116.5 and k.global_position.y > 9.0, "%.1v" % k.global_position)
	await stand(_at_s(111.0) + Vector3.UP * .2, PI)
	ok("or round below, up the far side", await walk(_at_s(112, 7.6), 5) and await walk(_at_s(118, 8.0), 4) and await walk(_at_s(126.5, 8.0), 5), "%.1v" % k.global_position)
	await stand(_at_s(111.0) + Vector3.UP * .2, PI)
	ok("and back up the near side", await walk(_at_s(110, -7.8), 5) and await walk(_at_s(104, -7.8), 4) and await walk(_at_s(95.6, -7.8), 5), "%.1v" % k.global_position)
	await stand(w._boot + Vector3(-.9, .2, 0), PI / 2)
	await tap("use")
	await ticks(3)
	ok("the letter in the boot", Game.story.get("letter1", false) and "Mam" in w.speech[1])

func _forestfights() -> void:
	await ticks(20)
	w.speech = []
	await stand(_at_s(20) + Vector3.UP * .2, PI)
	await ticks(5)
	var met: int = w._group.values().count(0)
	await _beat(0)
	for i in [1, 2, 3]:
		await stand(_at_s(w.GROUPS[i][0] - 16.0) + Vector3.UP * .1, PI)
		await ticks(5)
		met += w._group.values().count(i)
		if i == 2:
			k.take_hit(500.0, k.global_position + Vector3.FORWARD, false)
			await ticks(330)
			ok("death: back behind the last fight won", k.state != "dead" and absf(-k.global_position.z - w.GROUPS[1][0]) < 3.0 and w.done[1] and not w.done[2], "%.1v" % k.global_position)
			await ticks(5)
		await _beat(i)
		ok("fight %d is won" % (i + 1), w.done[i], w.done)
	ok("ten enemies in all", met == 10, met)
	ok("enough glint for the first card", Game.level >= 2 or Game.offer, "level %d" % Game.level)
	ok("no rope cards", Game.offer.all(func(c): return Game.CARDS[c][1] != "Hook"), Game.offer)
	await stand(_at_s(133) + Vector3.UP * .1, PI)
	ok("way on to the bell", await _along(133, 193), "%.1v" % k.global_position)
	# 7. bell and tea
	k.health = 40.0
	k.place(_at_s(194, .6) + Vector3.UP * .2)
	await ticks(10)
	ok("the line bell can be rung", "Ring" in w.prompt(), w.prompt())
	await tap("use")
	await ticks(5)
	ok("it is remembered and heals nothing", "forest" in Game.bells and k.health == 40.0, Game.bells)
	k.place(w._kettle + Vector3(0, .3, 1.2))
	await ticks(10)
	await tap("use")
	await ticks(5)
	ok("the tea does", k.health == 100.0 and "warm" in w.speech[1], k.health)
	w.speech = []
	ok("and wakes what was beaten, but not under Kit's nose", w.foes.is_empty() and not w.done[3])
	# 8. ring, and the way answers
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var wrong := 0
	for i in 20:
		var s := r.randf_range(0, 190)
		k.global_position = _at_s(s, r.randf_range(-3, 3)) + Vector3.UP
		var to: Vector3 = k.call_.next()
		var after: Array = w.POSTS.filter(func(p): return p > s - 5.5)
		if -to.z < s - .1 and s < 188 or -to.z > (after[2] if after.size() > 2 else 999):
			wrong += 1
			print("   from %.0f it points to %.0f" % [s, -to.z])
	ok("the next post answers, from 20 places", wrong == 0, "%d wrong" % wrong)
	await stand(_at_s(20) + Vector3.UP * .2, PI)
	k.call_.wait = 0.0
	await tap("ring")
	await ticks(90)
	ok("Kit rings, a bell answers", k.call_.caption.begins_with("Bell: ahead"), k.call_.caption)

## The guiding current: which way, how far, and when.
func _forestcurrent() -> void:
	w._asleep = [false, false, false, false]
	w._gone = true
	var c: Current = w.current
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var wrong := 0
	for i in 20:
		var s := r.randf_range(0, 188)
		k.global_position = _at_s(s, r.randf_range(-4, 4)) + Vector3.UP * .3
		var d := c.heading()
		var to: Vector3 = k.call_.next()
		if c.along(k.global_position + d * 3.0) < c.along(k.global_position) + 1.0 or to.z < k.global_position.z - 6.0 and d.dot(to - k.global_position) <= 0.0:
			wrong += 1
			print("   from s = %.0f it runs %.1v, the post is at %.0v" % [s, d, to])
	ok("the current runs to the next post, from 20 places", wrong == 0, "%d wrong" % wrong)
	var bad := 0
	var last := -99.0
	for i in int(c.length()):
		var p := c.point(i)
		var lx: float = p.x - w.way(-p.z)
		if -p.z <= last or lx < -w.room(-p.z, false) or lx > w.room(-p.z, true) or absf(p.y - w.level(-p.z)) > (3.5 if absf(-p.z - 88.0) > 5.0 else 6.5):     # the lift and the ledge are steps
			bad += 1
		last = -p.z
	ok("it only goes on, and never through a cliff", bad == 0 and c.length() > 190.0, "%d bad of %.0f m" % [bad, c.length()])
	await stand(_at_s(24) + Vector3.UP * .1, PI)
	ok("faint at first", c.strength == 0.0 and c.shown > .1, "%.2f, %.2f" % [c.strength, c.shown])
	k.call_.wait = 0.0
	await tap("ring")
	await ticks(150)
	ok("strong once the bell has answered", c.strength > .9, c.strength)
	await ticks(600)
	ok("and faint again", c.strength == 0.0, c.strength)
	await ticks(int(c.STRAY * 60) - 550)
	ok("strong for one who gets nowhere", c.strength > .5, c.strength)
	var e: Enemy = w.spawn("oilskin", _at_s(34) * Vector3(1, 0, 1))
	k.invuln = 99.0
	await ticks(60)
	ok("gone in a fight", c.shown == 0.0, c.shown)
	e.queue_free()
	w.foes.clear()
	Game.attackers.clear()
	k.place(_at_s(194) + Vector3.UP * .2)
	await ticks(3)
	ok("still at the last post", c.heading() == Vector3.ZERO, c.heading())
	Game.bells = ["forest"]
	await ticks(25)
	ok("and on, once the bell has been rung", c.heading().z < -.5, c.heading())
	w._gone = false

func _forestedges2() -> void:
	await _forestedges(1)

func _forestedges(part := 0) -> void:
	w._asleep = [false, false, false, false]     # only the ground matters here
	var r := RandomNumberGenerator.new()
	r.seed = 5 + part
	w._gone = true
	Enemy.specials = false
	var out := 0
	for i in 48:
		var s: float = [2, 25, 46, 53, 58, 66, 76, 88, 99, 111, 121, 134, 146, 160, 178, 200][i % 16]
		if i / 24 != part:
			continue
		await stand(_at_s(s, r.randf_range(-3, 3)) + Vector3.UP * .2, r.randf() * TAU)
		k.invuln = 99.0
		w.cam.yaw = (1.0 if i % 2 else -1.0) * PI / 2 + r.randf_range(-.6, .6)     # mostly at the cliffs
		Input.action_press("fwd")
		for j in 4:
			w.cam.yaw += r.randf_range(-.4, .4)
			await tap("jump")
			await ticks(12)
			await tap("dash")
			await ticks(22)
		var p := k.global_position
		var lx: float = p.x - w.way(-p.z)
		if p.y < w.height(p.x, p.z) - .6 or maxf(-lx - w.room(-p.z, false), lx - w.room(-p.z, true)) > 3.2:
			out += 1
			print("   out at %.1v from s = %.0f" % [p, s])
	up()
	ok("no way over the cliffs or through the ground", out == 0, "%d of 24" % out)


# ---------- a long time in play ----------

## Bones must keep their size, however long an enemy lives.
func _wear() -> void:
	await stand(Vector3(0, .1, 12), PI)
	for kind: String in ["oilskin", "doorman", "kiteray"]:
		var e: Enemy = w.spawn(kind, Vector3(0, 0, -14))
		e._wait = 1e9
		e._next = 1e9
	await ticks(2)
	var first := {}
	for e: Enemy in w.foes:
		first[e] = range(e._sk.get_bone_count()).map(func(b): return e._sk.get_bone_pose_scale(b))
	for m in 3:
		for i in 1200:
			await ticks(1)
			k.health = 100.0
			k.invuln = 9.0
			k.global_position = Vector3(8.0 * sin(i * .01), .3, -14 + 8.0 * cos(i * .013))
		for e: Enemy in w.foes:
			var worst := 0.0
			var bone := ""
			for b in e._sk.get_bone_count():
				var d: float = (e._sk.get_bone_pose_scale(b) - first[e][b]).length()
				if d > worst or is_nan(d):
					worst = d
					bone = e._sk.get_bone_name(b)
			ok("%s keeps its size for %d s" % [e.kind, 20 * (m + 1)], worst < .01, "worst %.5f at %s" % [worst, bone])

# ---------- running along walls ----------

## Two pads `gap` apart (the far one `rise` higher) with a wall beside them. leap: Kit leaves the wall with Space. True if Kit gets there.
func _wall_cross(gap: float, rise: float, leap: bool, painted := true, s := 1.0, leap_at := .82) -> Dictionary:
	var p := pad
	var parts := [block(p + Vector3(0, -.25, -4), Vector3(4, .5, 8)), block(p + Vector3(0, rise - .25, gap + 4), Vector3(4, .5, 8)), block(p + Vector3(2.2 * s, 3, gap / 2), Vector3(.4, 12, gap - .4))]
	if painted:
		parts[2].add_to_group("wallrun")
	await stand(p + Vector3(1.55 * s, .05, -5))
	var out := {"there": false, "ran": 0.0, "from": 0.0, "to": 0.0, "runs": 0, "hung": false}
	Input.action_press("fwd")
	while k.global_position.z < p.z - .12:
		await ticks(1)
	Input.action_press("jump")
	var was := ""
	for i in 220:
		await ticks(1)
		if k.state == "wallrun":
			if was != "wallrun":
				out.runs += 1
				out.from = k.global_position.z
				Input.action_release("jump")
			out.to = k.global_position.z
			out.ran += 1.0 / 60.0
			if leap and k.t > leap_at:
				Input.action_press("jump")
		was = k.state
		if k.state == "hang":
			out.hung = true
			Input.action_release("jump")
			await ticks(12)
			await tap("jump")
		if k.global_position.y < p.y - 3.0:
			break
		if k.is_on_floor() and k.global_position.z > p.z + gap - .4 and k.global_position.y > p.y + rise - .2:
			out.there = true
			break
	up()
	await free_all(parts)
	return out

func _wallrun() -> void:
	var a := await _wall_cross(10.0, 0.0, true)
	ok("10.0 m with a run and a leap", a.there, a)
	ok("the run is .9 s and 6.3 m long", absf(a.ran - .83) < .09 and absf(a.to - a.from - 5.8) < .7, a)
	a = await _wall_cross(10.0, 0.0, true, true, -1.0)
	ok("the same with the wall on the right", a.there, a)
	a = await _wall_cross(8.0, 0.0, false)
	ok("8.0 m without the leap", a.there and a.runs == 1, a)
	a = await _wall_cross(8.0, 0.0, true, false)
	ok("only on painted walls", a.runs == 0 and not a.there, a)
	a = await _wall_cross(8.0, 4.6, true, true, 1.0, .55)
	ok("4.6 m higher: leap, then the edge", a.there and a.hung, a)
	# the wall may be a little way off, and Kit is drawn to it
	var far_wall := block(pad + Vector3(2.55, 3, 5), Vector3(.4, 12, 9.6))
	far_wall.add_to_group("wallrun")
	var from_ := block(pad + Vector3(0, -.25, -4), Vector3(4, .5, 8))
	await stand(pad + Vector3(1.4, .05, -5))
	Input.action_press("fwd")
	while k.global_position.z < pad.z - .12:
		await ticks(1)
	Input.action_press("jump")
	var close := 9.0
	for i in 70:
		await ticks(1)
		if k.state == "wallrun":
			close = minf(close, pad.x + 2.35 - k.global_position.x)
	up()
	await free_all([far_wall, from_])
	ok("a wall .95 m off is caught and reached", close < .35, "%.2f" % close)
	a = await _wall_cross(14.0, 0.0, false)
	ok("one run on each wall", a.runs == 1 and not a.there, a)
	# rewind out of the middle of a run
	var wall := block(pad + Vector3(2.2, 3, 5), Vector3(.4, 12, 20))
	wall.add_to_group("wallrun")
	var floor_ := block(pad + Vector3(0, -.25, -4), Vector3(4, .5, 8))
	await stand(pad + Vector3(1.55, .05, -5))
	Input.action_press("fwd")
	while k.global_position.z < pad.z - .12:
		await ticks(1)
	Input.action_press("jump")
	for i in 90:
		await ticks(1)
		if k.state == "wallrun" and k.t > .3:
			break
	var ran := k.state == "wallrun"
	up()
	Input.action_press("rewind")
	await ticks(50)
	Input.action_release("rewind")
	await ticks(30)
	ok("the rewind takes Kit off the wall, upright", ran and k.is_on_floor() and k.state == "move" and absf(k.body.side) < .03 and absf(k.body.lean) < .05, "%s side %.2f lean %.2f" % [k.state, k.body.side, k.body.lean])
	await free_all([wall, floor_])

# ---------- the hanging wrecks ----------

func _wrecklesson() -> void:
	Game.story = {"hook": true, "l_look": true, "l_move": true}
	w._take_hook()
	w.lesson.on = true
	await stand(Vector3(-2.0, 3.1, -22), PI)
	var ring: Vector3 = w.RINGS[0]
	for i in 20:
		var d: Vector3 = ring - w.cam.eye()
		w.cam.yaw = atan2(d.x, d.z) + PI
		w.cam.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-60), deg_to_rad(35))
		await ticks(1)
	ok("a ring in sight: the rope", w.lesson.now == "hook", "%s, ring %.1v, Kit %.1v" % [w.lesson.now, ring, k.global_position])
	await tap("hook")
	await _learned("hook", "by throwing it")
	await ticks(90)
	w.rope = false
	Game.story.erase("hook")
	await stand(w.HOOK_AT + Vector3(.3, .1, .3), PI)
	await tap("use")
	ok("taking the hook plays its scene", w.hud.film != null and w.rope and Game.story.get("hook", false))
	var secs := await _watch_film(false)
	ok("about 8 s, and then the words", secs > 7.0 and secs < 9.5 and w.speech.size() == 2 and k.is_physics_processing(), "%.0f s" % secs)

## Looks at a ring and throws the rope at it, as a player would. True once Kit has been pulled there.
func _throw(ring: Vector3) -> bool:
	for i in 24:
		var d: Vector3 = ring - w.cam.eye()
		w.cam.yaw = atan2(d.x, d.z) + PI
		w.cam.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-60), deg_to_rad(35))
		await ticks(1)
		var n := k.hook.find()
		if n and n.global_position.distance_to(ring) < .1:
			break
	Input.action_press("hook")
	await ticks(2)
	Input.action_release("hook")
	if k.state != "hook":
		print("   no throw at %.1v from %.1v, sees %s" % [ring, k.global_position, k.hook.find()])
		return false
	while k.state == "hook":
		await ticks(1)
	return k.global_position.distance_to(ring) < 3.4

## Steers in the air until Kit stands; climbs an edge that comes to hand.
func _land_on(to: Vector3) -> bool:
	for i in 200:
		var d := to - k.global_position
		w.cam.yaw = atan2(d.x, d.z) + PI
		w.cam.pitch = -.1
		Input.action_press("fwd")
		await ticks(1)
		if k.state == "hang" and k.t > .2:
			await tap("jump")
		if k.is_on_floor() and k.state == "move" and i > 6:
			break
	up()
	await ticks(6)
	return absf(k.global_position.y - to.y) < .6

## Along a painted wall: from the edge at x = `edge`, close to the wall at `z`, with a leap off it or without.
func _run_along(edge: float, z: float, leap_at: float, to: Vector3) -> bool:
	await walk(Vector3(edge - 2.2, k.global_position.y, z), 5.0)
	w.cam.yaw = PI / 2 + PI
	Input.action_press("fwd")
	await ticks(2)
	while k.global_position.x < edge - .15 and k.is_on_floor():
		await ticks(1)
	Input.action_press("jump")
	var ran := false
	for i in 200:
		await ticks(1)
		if k.state == "wallrun":
			if not ran:
				Input.action_release("jump")
			ran = true
			if leap_at > 0.0 and k.t > leap_at:
				Input.action_press("jump")
				break
		elif ran or k.global_position.y < to.y - 4.0 and i > 60:
			break
	if not ran:
		print("   no wall run: %.1v %s" % [k.global_position, k.state])
	var good := await _land_on(to)
	return ran and good

func _wrecks() -> void:
	w.near = 0.0       # nobody about
	await ticks(20)
	ok("no rope yet", not w.rope and k.hook.find() == null)
	ok("up the plank onto the lowest ship", await walk(Vector3(-4, 0, -8), 6) and await walk(Vector3(-4, 3, -19), 6) and k.global_position.y > 2.9, "%.1v" % k.global_position)
	await stand(Vector3(-6.6, 3.1, -22), -PI / 2)
	Input.action_press("fwd")
	await ticks(12)
	Input.action_press("jump")
	await ticks(60)
	ok("the cabin is too high without the rope", k.state == "move" and k.global_position.y < 3.5, "%.1v" % k.global_position)
	up()
	await ticks(20)
	ok("way to the mast", await walk(Vector3(2.6, 3, -21.0), 6), "%.1v" % k.global_position)
	ok("Kit is told of the hook", "hook" in w.prompt(), w.prompt())
	await tap("use")
	await ticks(3)
	ok("the hook is Kit's", w.rope and Game.story.get("hook", false) and "cut" in w.HOOK[1][1] and w.speech.size() == 2)
	await _watch_film(true)
	for i in 3:
		await tap("use")
		await ticks(3)
	ok("told how to throw", w.prompt().ends_with("then F"), w.prompt())
	await walk(Vector3(-2.0, 3, -22), 6)
	ok("first ring", await _throw(w.RINGS[0]), "%.1v" % k.global_position)
	ok("onto the cabin", await _land_on(Vector3(-11, 8, -22)), "%.1v" % k.global_position)
	await walk(Vector3(-13.2, 8, -24.4), 4)
	var chain := true
	for i in [1, 2, 3]:
		chain = chain and await _throw(w.RINGS[i])
	ok("three rings in a row", chain, "%.1v, stamina %.0f" % [k.global_position, k.stamina])
	ok("onto the second ship", await _land_on(Vector3(-17.5, 13, -54.5)), "%.1v" % k.global_position)
	ok("way to the reel", await walk(Vector3(-3.2, 13, -53.4), 8), "%.1v" % k.global_position)
	ok("the short way is not there yet", w._dropped.is_empty())
	await tap("use")
	await ticks(3)
	ok("the rope goes down", w._dropped.size() == 3 and Game.story.get("wreck_rope", false))
	await walk(Vector3(-3.6, 13, -57.0), 5)
	await tap("use")
	await ticks(3)
	ok("the middle bell", "wrecks" in Game.bells and w._check.y > 12.0, w._check)
	await stand(Vector3(0, 3.1, -24.5), PI)
	chain = true
	for r: Vector3 in w.DROPPED:
		chain = chain and await _throw(r)
	ok("and back up by the dropped rope", chain and await _land_on(Vector3(-6, 13, -54.5)), "%.1v" % k.global_position)
	# the wall runs
	await walk(Vector3(-3.5, 13, -56.0), 6)
	ok("6 m along the first wall", await _run_along(1.0, -56.7, -1.0, Vector3(9.5, 13, -55.6)), "%.1v" % k.global_position)
	ok("8 m along the second and 4.6 up", await _run_along(14.0, -54.3, .62, Vector3(24, 17.6, -55.6)), "%.1v" % k.global_position)
	await stand(Vector3(11.2, 13.1, -55.5), PI / 2)
	Input.action_press("fwd")
	while k.global_position.x < 13.85:
		await ticks(1)
	Input.action_press("jump")
	await ticks(18)
	await tap("dash")
	await ticks(90)
	up()
	ok("no way round the second wall run; the net holds", k.global_position.y < 10.5 and k.global_position.y > 7.0, "%.1v %s" % [k.global_position, k.state])
	await ticks(3)      # Kit holds a course until the keys change
	ok("and leads back", await walk(Vector3(15.4, 9.3, -55.5), 5), "%.1v %s floor %s vel %.1v" % [k.global_position, k.state, k.is_on_floor(), k.velocity])
	Input.action_press("jump")
	await ticks(2)
	ok("up to where Kit came from", await _land_on(Vector3(12.5, 13, -55.5)), "%.1v %s" % [k.global_position, k.state])
	await stand(Vector3(3.5, 9.0, -55.5), -PI / 2)
	await walk(Vector3(2.0, 9.4, -55.5), 4)
	Input.action_press("jump")
	await ticks(2)
	ok("out of the first net too", await _land_on(Vector3(-.5, 13, -55.5)), "%.1v %s" % [k.global_position, k.state])

func _wreckstop() -> void:
	await ticks(20)
	Game.story.hook = true
	w._take_hook()
	var chain := true
	# third ship, last rings
	await stand(Vector3(24, 17.7, -55.5), PI)
	ok("onto the third ship", await walk(Vector3(20, 17.6, -61), 6), "%.1v" % k.global_position)
	await walk(Vector3(22.6, 17.6, -60.0), 5)
	chain = await _throw(w.LAST[0]) and await _throw(w.LAST[1])
	ok("two rings to the top ship", chain, "%.1v" % k.global_position)
	ok("the topmost deck", await _land_on(Vector3(24, 25, -37)), "%.1v" % k.global_position)
	await stand(Vector3(20, 17.1, -49.5), PI)
	ok("from the ship below the rings back up", await walk(Vector3(24, 17, -51.8), 6), "%.1v" % k.global_position)
	Input.action_press("jump")
	await ticks(2)
	ok("onto the hull beside it", await _land_on(Vector3(24, 17.6, -55.4)), "%.1v" % k.global_position)
	await stand(Vector3(26, 25.1, -37), 0.0)
	ok("into the cabin", await walk(Vector3(24, 25, -29), 6) and await walk(Vector3(24, 25, -24.5), 5), "%.1v" % k.global_position)
	for q: Array in [[w.GLOVE, "glove", 2], [w.TIN, "log", 5]]:
		await walk(q[0] + Vector3(0, 0, -.8), 3)
		await tap("use")
		await ticks(3)
		var heard := 0
		while w.speech and heard < 9:
			heard += 1
			await tap("use")
			await ticks(3)
		ok("read: " + q[1], Game.story.get(q[1], false) and heard == q[2], heard)
	await stand(Vector3(26, 25.1, -30), 0.0)
	w.cam.yaw = PI
	Input.action_press("fwd")
	await ticks(14)
	Input.action_press("jump")
	await ticks(2)
	ok("up to the lookout", await _land_on(Vector3(25, 28.4, -24)), "%.1v" % k.global_position)
	await ticks(5)
	ok("the light is seen", Game.story.get("view", false) and w.speech.size() == 2)
	await stand(Vector3(23, 25.1, -28.2), PI)
	ok("the ring of the nest", await _throw(w.NEST_RING), "%.1v" % k.global_position)
	ok("the nest", await _land_on(Vector3(24, 32, -34.0)), "%.1v" % k.global_position)
	await stand(w.RAFTER + Vector3(-.6, .1, .6), PI)
	w.speech = []
	await tap("use")
	await ticks(3)
	ok("the letter up there", Game.story.get("letter6", false))
	for q: Array in [[w.KETTLE, "letter2"], [w.BOOK, "letter3"]]:
		await stand(q[0] + Vector3(-1.1, .1, 0), PI / 2)
		await tap("use")
		await ticks(3)
		ok("read: " + q[1], Game.story.get(q[1], false))

func _wrecksfights() -> void:
	await ticks(20)
	Game.story.hook = true
	w._take_hook()
	var met := 0
	for i in w.GROUPS.size():
		if not w._group.values().has(i):
			await stand(w.BACK[i] + Vector3.UP * .1, PI)
			await ticks(5)
		var mine: Array = w._group.keys().filter(func(e): return w._group[e] == i)
		met += mine.size()
		await ticks(60)
		ok("group %d stands on its deck" % (i + 1), mine.size() == w.GROUPS[i][1].size() and mine.all(func(e): return is_instance_valid(e) and e.global_position.y > w.GROUPS[i][0].y - .3), mine.map(func(e): return snappedf(e.global_position.y, .1)))
		if i == 2:
			k.take_hit(500.0, k.global_position + Vector3.FORWARD, false)
			await ticks(330)
			ok("death: back behind the last fight won", k.state != "dead" and k.global_position.distance_to(w.BACK[1]) < 3.0, "%.1v" % k.global_position)
			await stand(w.BACK[i] + Vector3.UP * .1, PI)
			await ticks(5)
		await _beat(i)
		ok("fight %d is won" % (i + 1), w.done[i], w.done)
	ok("fourteen enemies in all", met == 14, met)
	await stand(w.CAMP + Vector3(0, .1, 1.5), 0.0)
	k.health = 30.0
	await tap("use")
	await ticks(3)
	ok("the camp heals and wakes them again", k.health == Game.stat("max_health") and not w.done.has(true) and w.speech, w.done)
	# what they do with a wall run and a hook in their faces: nobody follows into the air
	w.speech = []
	await stand(w.BACK[0] + Vector3.UP * .1, PI)
	await ticks(20)
	k.invuln = 99.0
	for e: Enemy in w.foes:
		e.called = true
	await stand(Vector3(-11, 8.1, -22), PI / 2)
	k.invuln = 99.0
	await ticks(400)
	ok("those below stay on their ship", w.foes.filter(func(e): return w._group[e] == 0).all(func(e): return e.global_position.y > 2.7 or e.is_on_floor() and absf(e.global_position.x + 4.0) < 1.2 and e.global_position.y > 1.5), w.foes.map(func(e): return snapped(e.global_position, Vector3.ONE * .1)))

func _wrecksedges() -> void:
	w.near = 0.0
	w._gone = true
	w.rope = true
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var out := 0
	var stuck := 0
	for i in 40:
		var from: Vector3 = [Vector3(0, .3, -6), Vector3(-25, 1, -35), Vector3(25, 1, -15), Vector3(0, 1, -62), Vector3(3, 3.1, -22), Vector3(-12, 13.1, -55), Vector3(12, 17.7, -62), Vector3(16, 17.1, -49), Vector3(24, 25.1, -35), Vector3(24, 28.5, -24)][i % 10]
		if from.y < 2.0:
			from.y = w.height(from.x, from.z) + .3
		await stand(from, r.randf() * TAU)
		k.invuln = 99.0
		Input.action_press("fwd")
		for j in 4:
			w.cam.yaw += r.randf_range(-.4, .4)
			await tap("jump")
			await ticks(12)
			await tap("dash")
			await ticks(22)
		up()
		await ticks(70)
		var p := k.global_position
		if p.y < w.height(p.x, p.z) - .6 or absf(p.x - 2) > 45.5 or p.z < -84.5:
			out += 1
			print("   out at %.1v from %.1v" % [p, from])
		if not k.is_on_floor() and k.state == "move" and k.velocity.length() < .1:
			stuck += 1
			print("   wedged at %.1v from %.1v" % [p, from])
	ok("nobody falls through or gets out", out == 0 and stuck == 0, "%d and %d of 40" % [out, stuck])
	# off the cliffs again
	await stand(Vector3(-37, w.height(-37, -40) + .3, -40), PI / 2)
	ok("down from a cliff", await walk(Vector3(-28, w.height(-28, -40), -36), 6), "%.1v" % k.global_position)

## Is this point inside a hull?
func _in_hull(p: Vector3) -> String:
	for n: String in w.SHIPS:
		var q: Array = w.SHIPS[n]
		var l: Vector3 = Transform3D(Basis(Vector3.UP, deg_to_rad(q[1])), q[0]).affine_inverse() * p
		var u: float = l.x / q[2] * 2.0
		var d: float = -l.y / q[4]
		if absf(u) < .97 and d > .06 and d < 1.0 and absf(l.z) < q[3] * w.half(u, d) - .1:
			return n
	return ""

## Rolls, jumps and gets shoved into the ships from every side: nobody may end up inside one.
func _wreckhulls() -> void:
	w.near = 0.0
	w._gone = true
	w.rope = true
	var inside := 0
	for i in 60:
		var q: Array = w.SHIPS["low"] if i % 3 else w.SHIPS.values()[1 + i / 3 % 4]
		var side := 1.0 if i % 2 else -1.0
		var u := lerpf(-.95, .97, fmod(i * .381, 1.0))
		var at: Vector3 = Transform3D(Basis(Vector3.UP, deg_to_rad(q[1])), q[0]) * Vector3(u * q[2] / 2.0, 0, side * (q[3] + 1.2))
		var low: bool = q[0].y < 4.0
		at.y = w.height(at.x, at.z) + .1 if low else q[0].y - 2.2
		await stand(at)
		k.invuln = 99.0
		k.stamina = 100.0
		var to: Vector3 = Vector3(q[0].x, at.y, at.z) - at if absf(q[1]) == 90.0 else Vector3(at.x, at.y, q[0].z) - at
		w.cam.yaw = atan2(to.x, to.z) + PI
		k.yaw = w.cam.yaw - PI
		Input.action_press("fwd")
		for j in 4:
			await tap("dash" if (i + j) % 3 else "jump")
			await ticks(9)
			if j % 2:
				k.velocity += to.normalized() * 9.0       # shoved by a blow
			await ticks(14)
		var p := k.global_position + Vector3.UP * .8
		if _in_hull(p):
			inside += 1
			print("   inside %s at %.1v from %.1v" % [_in_hull(p), k.global_position, at])
	up()
	ok("nobody gets into a hull", inside == 0, "%d of 60" % inside)

## Not standing, not falling: hanging in the air with nothing to hold on to.
func _wedged() -> bool:
	var still := 0       # in a row: the last tick of a climb is still too
	for i in 40:
		var was := k.global_position
		await ticks(1)
		if k.is_on_floor() or k.state != "move" or k.global_position.distance_to(was) > .01:
			if k.is_on_floor():
				return false
			still = 0
			continue
		still += 1
		if still > 8:
			return true
	return false

## Up the side of the lowest ship, and struck on the way; then a brawl beside the hull.
func _wreckclimb() -> void:
	w.near = 0.0
	w._gone = true
	var bad := 0
	var hung := 0
	var q: Array = w.SHIPS["low"]
	for i in 44:
		var side := 1.0 if i % 2 else -1.0
		var u := lerpf(-.9, .95, fmod(i * .381, 1.0))
		var from := Vector3(u * 15.0, 0, -22.0 + side * (4.6 * w.half(u, 0.0) + 1.6))
		from.y = w.height(from.x, from.z) + .1
		await stand(from)
		w.cam.yaw = (0.0 if side > 0.0 else PI) + (i % 5 - 2) * .25
		Input.action_press("fwd")
		await ticks(5)
		Input.action_press("jump")
		for j in 70:
			await ticks(1)
			if k.state in ["hang", "climb"]:
				hung += 1
				await ticks(3 + i * 7 % 26)
				k.invuln = 0.0
				k.health = 100.0
				k.take_hit(8.0, k.global_position + Vector3([0, 1, 0, -1][i % 4], 0, side if i % 4 != 2 else -side) * 1.5, false)
				break
		await ticks(30)
		up()
		await ticks(50)
		if _in_hull(k.global_position + Vector3.UP * .8) or await _wedged():
			bad += 1
			print("   %s at %.1v from %.1v, %s, floor %s" % [_in_hull(k.global_position + Vector3.UP * .8), k.global_position, from, k.state, k.is_on_floor()])
	ok("struck while climbing a ship: still outside", bad == 0, "%d of 44, %d climbs" % [bad, hung])

func _foe_at(p: Vector3) -> Enemy:
	if p.y < 2.0:
		p.y = w.height(p.x, p.z) + .1
	return w.spawn("oilskin", p - Vector3.UP * w.height(p.x, p.z))

func _wreckbrawl2() -> void:
	await _wreckbrawl(6)

func _wreckbrawl3() -> void:
	await _wreckbrawl(12)

func _wreckbrawl4() -> void:
	await _wreckbrawl(18)

func _wreckbrawl5() -> void:
	await _wreckbrawl(24)

func _wreckbrawl6() -> void:
	await _wreckbrawl(30)

func _wreckbrawl(first := 0) -> void:
	w.near = 0.0
	w._gone = true
	var bad := 0
	var foes := 0
	for i in range(first, first + 6):
		var side := 1.0 if i % 2 else -1.0
		var u := lerpf(-.95, .95, fmod(i * .381, 1.0))
		var from := Vector3(u * 15.0, 0, -22.0 + side * (4.6 * w.half(u, 0.0) + .5))
		from.y = w.height(from.x, from.z) + .1
		if i % 6 == 4:
			from = Vector3(-4 + side * 1.6, 0, -12.0 - i % 4)       # beside and under the plank
		if i % 6 == 5:
			from = Vector3(u * 11.0 + 3.0, 3.1, -22.0)
		await stand(from)
		var them: Array = [_foe_at(from + Vector3(1.2, .1, side * 1.6)), _foe_at(from + Vector3(-1.2, .1, side * 1.6))]
		for j in 40:
			k.health = 100.0
			w.cam.yaw = (0.0 if side > 0.0 else PI) + sin(j * 1.3 + i) * 1.2
			Input.action_press("fwd")
			await tap(["jump", "light", "dash", "light"][(i + j) % 4])
			await ticks(12)
			for e: Enemy in them:
				if is_instance_valid(e):
					e.hp = 60.0
					if _in_hull(e.global_position + Vector3.UP * .8):
						foes += 1
			if _in_hull(k.global_position + Vector3.UP * .8) or await _wedged():
				bad += 1
				print("   Kit %s at %.1v from %.1v, %s" % [_in_hull(k.global_position + Vector3.UP * .8), k.global_position, from, k.state])
				break
		up()
		for e in them:
			if is_instance_valid(e):
				w.foes.erase(e)
				e.queue_free()
	ok("a brawl beside the hull: Kit stays outside and free", bad == 0, "%d of 6" % bad)
	ok("and so do the sailors", foes == 0, foes)

# ---------- the muster basin ----------

func _muster() -> void:
	# nothing floats: every thin deck of the jetty has at least three legs under it, the platform and the rings something above
	var legs: Array = w.find_children("*", "StaticBody3D", true, false).filter(func(b): return b.get_child_count() and b.get_child(0) is CollisionShape3D and b.get_child(0).shape is CylinderShape3D)
	var loose: Array = []
	for b: StaticBody3D in w.find_children("*", "StaticBody3D", true, false):
		var c := b.get_child(0) as CollisionShape3D
		if c == null or not c.shape is BoxShape3D or not is_equal_approx(c.shape.size.y, .5) or b.position.y < 5.0 or b.position.z > 100.0 or b == w._raft:
			continue
		var under := legs.filter(func(l):
			var d: Vector3 = (l.position - b.position).abs()
			return d.x < c.shape.size.x / 2 and d.z < c.shape.size.z / 2 and absf(l.position.y + l.get_child(0).shape.height / 2 - b.position.y + .25) < .3)
		if under.size() < 3:
			loose.append(b.position)
	ok("every deck stands on its legs", loose.is_empty(), loose)
	ok("the platform rides under its cable", w.GANTRY.all(func(p): return absf(p.x - w._raft.position.x) < .1) and w._raft.position.z < w.GANTRY[0].z and w._raft.position.z > w.GANTRY[1].z, w._raft.position)
	# told once why the bell calls
	await stand(w.BELL + Vector3(0, .1, 8.0), PI)
	Input.action_press("fwd")
	for i in 90:
		await ticks(1)
		if w.speech:
			break
	up()
	ok("the plate tells what the bell is for", w.speech and "bell" in w.speech[0], w.speech)
	while w.speech:
		w.use(k)
	await ticks(30)
	ok("only once", w.speech.is_empty())
	# the course is worth climbing: broth, once for every fight won
	await stand(w.KETTLE + Vector3(.8, .1, .8))
	k.broth = 1
	ok("the kettle fills Kit's broth", "broth" in w.prompt() and w.use(k) and k.broth == 3, w.prompt())
	k.broth = 1
	w.use(k)
	ok("and is empty then", k.broth == 1 and not w.kettle, k.broth)
	await stand(w.BOOK + Vector3(0, .1, 1.0))
	ok("the muster book can be read", w.use(k) and w.speech and "book" in w.speech[0], w.speech)
	while w.speech:
		w.use(k)
	# wave after wave the watch knows more
	var ranks: Array = []
	for i in w.WAVES.size():
		await stand(w.BELL + Vector3(0, .1, 1), PI)
		w._bell_t = 9.0
		w.use(k)
		ranks.append(w.foes[0].rank)
		if i == 0:
			ok("they come in by the north gate", w.foes.all(func(e): return e.global_position.distance_to(w.RING) > w.WIDE and e.global_position.z < w.RING.z), w.foes[0].global_position)
			var e: Enemy = w.foes[0]
			for c in 900:
				k.health = 100.0
				await ticks(1)
				if e.global_position.distance_to(k.global_position) < 3.5:
					break
			ok("and find Kit at the bell", e.global_position.distance_to(k.global_position) < 3.5, e.global_position)
		for e: Enemy in w.foes.duplicate():
			e.take_hit(999, 999, e.global_position - e.forward(), 0, false)
		await ticks(3)
		while w.speech:
			w.use(k)
		if Game.offer:
			Game.pick(Game.offer[0])
	ok("ranks rise from 1 to 4", ranks == [1, 1, 2, 2, 3, 3, 4, 4], ranks)
	ok("a fight won warms the kettle", w.kettle)
	clear()

# ---------- falls ----------

## Something firm lies under this place, all round it.
func _firm_at(p: Vector3) -> bool:
	for i in 8:
		var a := p + Vector3(.8, .5, 0).rotated(Vector3.UP, i * TAU / 8.0)
		if k.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN, 1)).is_empty():
			return false
	return true

## Waits for the end of a fall. Returns the ticks from passing the footing to the catch, or -1 if there was none.
func _caught(from: Vector3) -> int:
	var n := 0
	for i in 400:
		var falls: int = w._falls
		await ticks(1)
		if k.lost:
			n += 1
		if w._falls > falls or falls > 0 and k.global_position.distance_to(from) < 3.0 and k.invuln > .8:
			up()
			return n
	up()
	return -1

func _fall_from(what: String, at_: Vector3, yaw_: float) -> void:
	await stand(at_, yaw_)
	await ticks(20)
	k.health = 100.0
	k.invuln = 9.0
	w._falls = 0
	Input.action_press("fwd")
	while not k.lost and k.t < 5.0:
		await ticks(1)
	var foot := k._safe
	var n := await _caught(foot)
	Input.action_press("fwd")       # still held, as a player would: Kit does not run off again
	await ticks(40)
	up()
	await ticks(5)
	ok("%s: back on the footing" % what, n > 0 and k.global_position.distance_to(foot) < .6 and k.is_on_floor() and k.state == "move", "%.1v, footing %.1v, %d ticks" % [k.global_position, foot, n])
	ok("%s: 15 health, and time enough for R" % what, is_equal_approx(k.health, 85.0) and n >= 30, "%.0f, %d ticks" % [k.health, n])

func _wreckfalls() -> void:
	w.near = 0.0
	w._gone = true
	Game.story.hook = true
	w._take_hook()
	await ticks(20)
	await _fall_from("off the cabin", Vector3(-13.5, 8.1, -23.5), PI)
	await _fall_from("off the first stage", w.STAGES[0] + Vector3.UP * .1, -PI / 2)
	await _fall_from("off the second stage", w.STAGES[1] + Vector3.UP * .1, -PI / 2)
	await _fall_from("off the second ship", Vector3(-18, 13.1, -53.5), 0.0)
	await _fall_from("off the third ship", Vector3(24, 17.7, -64.0), PI)
	await _fall_from("off the ship below the rings", Vector3(26, 17.1, -46.5), 0.0)
	await _fall_from("off the topmost ship", Vector3(26.5, 25.1, -37), PI / 2)
	# a ring missed from the edge of the cabin, at the last bit of health
	await stand(Vector3(-13.2, 8.1, -24.0), PI)
	await ticks(20)
	k.health = 4.0
	w._falls = 0
	Input.action_press("fwd")
	await ticks(8)
	Input.action_press("jump")
	var n := await _caught(k._safe)
	ok("a missed ring never kills", n > 0 and is_equal_approx(k.health, 1.0) and k.global_position.y > 7.9, "%.1f, %.1v" % [k.health, k.global_position])
	await ticks(1)
	ok("the view shows the way on", absf(angle_difference(k.yaw, atan2(k.call_.next().x - k.global_position.x, k.call_.next().z - k.global_position.z))) < .05)
	k.charges = 3.0
	await tap("rewind")
	await ticks(4)
	ok("R straight after the catch takes nothing", k.charges == 3.0 and not Game.rewinding, k.charges)

func _wreckfalls2() -> void:
	# every throw of the climb, from the middle of the footing before it: 11 m at most (systems.md, section 2)
	var hand := Vector3.UP * 1.4
	for q: Array in [["the cabin ring", Vector3(-1.5, w.LOW, -21), w.RINGS[0]], ["ring 1", Vector3(-12.5, w.ROOF, -24.5), w.RINGS[1]], ["ring 2", w.STAGES[0], w.RINGS[2]], ["ring 3", w.STAGES[1], w.RINGS[3]], ["the first last ring", Vector3(22.8, w.THIRD, -59.6), w.LAST[0]], ["the second last ring", w.LAST[0], w.LAST[1]]]:
		var far: float = q[2].distance_to(q[1] + (Vector3.ZERO if q[1] == w.LAST[0] else hand))
		ok("in reach: " + q[0], far <= 11.0, "%.1f" % far)
	w.near = 0.0
	w._gone = true
	Game.story.hook = true
	w._take_hook()
	await ticks(20)
	# rewound in time: no cost
	await stand(Vector3(-13.2, 8.1, -24.5), PI)
	await ticks(50)
	k.health = 100.0
	k.charges = 3.0
	w._falls = 0
	Input.action_press("fwd")
	while not k.lost:
		await ticks(1)
	await ticks(30)          # half a second to notice and press
	up()
	ok("told how to take it back", w.prompt().begins_with("R"), w.prompt())
	Input.action_press("rewind")
	while k.global_position.y < 7.95 and Game.rewinding or not Game.rewinding and k.charges == 3.0:
		await ticks(1)
	await ticks(12)
	up()
	await ticks(90)
	ok("rewound half a second into the fall: no harm", w._falls == 0 and k.health == 100.0 and k.global_position.y > 7.9 and k.charges < 2.5, "%.1v, %.0f, falls %d" % [k.global_position, k.health, w._falls])
	# meant drops
	await stand(Vector3(-10.0, 8.1, -22), PI / 2)
	await ticks(20)
	w._falls = 0
	Input.action_press("fwd")
	await ticks(70)
	up()
	ok("down from the cabin to the deck is no fall", w._falls == 0 and absf(k.global_position.y - 3.0) < .3, "%.1v" % k.global_position)
	# the first wall run missed: the net has Kit, and nothing is lost
	await stand(Vector3(-1.0, 13.1, -55.5), PI / 2)
	k.health = 100.0
	Input.action_press("fwd")
	await ticks(110)
	up()
	ok("a missed wall run ends in the net", w._falls == 0 and k.health == 100.0 and k.global_position.y > 7.0 and k.is_on_floor(), "%.1v" % k.global_position)
	# and jumped over sideways, past the net
	await _fall_from("past the net", Vector3(12.0, 13.1, -55.2), 0.0)
	# the footing is firm wherever Kit goes
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var bad := 0
	for i in 14:
		var from: Vector3 = [Vector3(-12, 8.1, -22), Vector3(3, 3.1, -22), Vector3(-12, 13.1, -55), Vector3(12, 17.7, -62), Vector3(24, 25.1, -35), w.STAGES[0] + Vector3.UP * .1, Vector3(24, 28.5, -24)][i % 7]
		await stand(from, r.randf() * TAU)
		Input.action_press("fwd")
		for j in 8:
			w.cam.yaw += r.randf_range(-1.2, 1.2)
			await tap(["jump", "dash"][j % 2])
			await ticks(14)
			if not _firm_at(k._safe):
				bad += 1
				print("   footing over a hole: %.2v" % k._safe)
		up()
		await ticks(100)
	ok("the footing is never over a hole", bad == 0, bad)
	await stand(Vector3(-3.2, 13.1, -53.4), 0.0)
	w._let_down()
	await stand(w.REEL + Vector3(-1.2, .1, 0), PI / 2)
	w.speech = []
	w._falls = 0
	await tap("use")
	await ticks(20)
	ok("down the rope from the second ship", absf(k.global_position.y - 3.0) < .3 and w._falls == 0, "%.1v" % k.global_position)
