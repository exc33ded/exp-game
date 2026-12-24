extends Node
## Checks the adaptive enemies with scripted players.
## godot --headless --fixed-fps 60 --path . res://tests/adapt.tscn -- <rules | group | oilskin | doorman | urchin | kiteray>
## A kind takes minutes; in parts: oilskin:habits, oilskin:answers, and one of either: doorman:habits:parry, doorman:answers:left. "varied" is one of the habits.
## The players see the picture of LAG ticks ago, as a person does. They know their own body and the listed wind-up times, nothing else.

const LAG := 15                 # .25 s
const FIGHTS := 8
const BEFORE := ["idle", "chase", "return", "circle", "windup", "attack", "recover", "hurt", "stagger", "grounded", "dead"]

var w: Node3D
var k: Kit
var a: Node
var fails := 0
var tick := 0
var held := {}
var e: Enemy
var seen: Array = []            # pictures, oldest first
var pose := ""
var pose_at := 0                # tick at which the pose now seen really began
var began := 0                  # tick at which the last wind-up seen really began
var answered := true            # one defence per attack
var mix := 0
var side := 1.0
var acts := {}                  # action: tick it last started
var air := 0
var log_ := {}                  # what the fairness rules saw, over every fight
var hits: Array = []

func _ready() -> void:
	var pick: String = OS.get_cmdline_user_args()[0]
	w = load("res://main.tscn").instantiate()
	add_child(w)
	k = w.hero
	Enemy.specials = false   # these tests are about the counters
	a = w.adapt
	Game.save_path = "user://adapt_%d.json" % OS.get_process_id()
	Game.reset()
	k.acted.connect(func(what: String, _d: Vector3): acts[what] = tick)
	k.hurt_taken.connect(func(): if is_instance_valid(e): hits.append([e.kind, e.state, e.t]))
	log_ = {"counters": 0, "short_windup": 9.0, "row": 0, "overlap": 0, "blind": 0, "opening": 99.0, "late_hit": 0.0, "states": {}, "dmg": {}}
	await ticks(5)
	if pick == "rules":
		await _rules()
	elif pick == "group":
		await _group()
	else:
		await _kind(pick.get_slice(":", 0), pick.get_slice(":", 1) if ":" in pick else "", pick.get_slice(":", 2) if pick.count(":") > 1 else "")
	for f in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Game.save_path + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path + f))
	print("RESULT %s: %s" % [pick, "all passed" if fails == 0 else "%d FAILED" % fails])
	get_tree().quit(fails)

func ok(what: String, good: bool, note: Variant = "") -> void:
	if not good:
		fails += 1
	print(("ok    " if good else "FAIL  ") + what + "   " + str(note))

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		tick += 1

# ---------- the fights ----------

func _kind(kind: String, part: String, one: String) -> void:
	if part != "answers":
		await _habits(kind, one)
	if part != "habits":
		await _answers(kind, one)
	_fair(kind)

func _habits(kind: String, one: String) -> void:
	var easy := {}
	var styles := ["light", "heavy", "parry"].filter(func(s): return one in ["", s])
	for style: String in styles:
		easy[style] = await series(kind, style, 0)
	ok("%s, rank 0: no counters, only the old states" % kind, log_.counters == 0 and log_.states.keys().all(func(s): return s in BEFORE), log_.states.keys())
	for style: String in styles:
		var r: Dictionary = await series(kind, style, 4)
		var b: Dictionary = easy[style]
		ok("%s: only %s is clearly worse at rank 4 than at rank 0" % [kind, style], r.hurt >= b.hurt + 4.0 or r.hurt >= b.hurt * 1.3 and r.hurt > b.hurt + 2.0, "damage taken per fight %.1f -> %.1f, seconds %.1f -> %.1f, counters %.1f" % [b.hurt, r.hurt, b.time, r.time, r.counters])
	if one not in ["", "varied"]:
		return
	# someone who varies and reads the signs has nothing to fear from the experienced ones
	var calm: Dictionary = await series(kind, "answer", 0)
	var r4: Dictionary = await series(kind, "answer", 4)
	ok("%s: a varied player does as well at rank 4" % kind, r4.won == FIGHTS and r4.hurt <= calm.hurt + 3.0, "damage taken per fight %.1f -> %.1f, counters %.1f" % [calm.hurt, r4.hurt, r4.counters])

func _answers(kind: String, one: String) -> void:
	for habit: String in a.HABITS:
		if a.HABITS[habit][1] in a.CAN[kind] and one in ["", habit]:
			var r: Dictionary = await series(kind, "answer", 4, habit)
			ok("%s: the answer to %s wins" % [kind, habit], r.won == FIGHTS and r.hurt < 12.0, "%d of %d, damage taken per fight %.1f, clean fights %d, seconds %.1f, counters %.1f" % [r.won, FIGHTS, r.hurt, r.clean, r.time, r.counters])

func series(kind: String, style: String, rank: int, teach := "") -> Dictionary:
	a._past.clear()
	a.trust.clear()
	if style != "answer" and rank > 0:
		learn(style, 12)  # someone who has played like this for a while
	var r := {"hurt": 0.0, "time": 0.0, "won": 0, "clean": 0, "counters": 0.0}
	for i in FIGHTS:
		var f: Dictionary = await fight(kind, style, rank, i, teach)
		r.hurt += f.hurt / FIGHTS
		r.time += f.time / FIGHTS
		r.counters += float(f.counters) / FIGHTS
		r.won += int(f.won)
		r.clean += int(f.hurt == 0.0)
	return r

func fight(kind: String, style: String, rank: int, n: int, teach: String) -> Dictionary:
	seed(100 + n)
	w.rank = rank
	Game.glint = 0
	up()
	k.revive(Vector3(0, .1, -9))
	k.yaw = PI
	k.invuln = 0.0
	k.body.set_armed(true)
	w.cam.yaw = 0.0
	w.cam.snap()
	seen.clear()
	pose = ""
	answered = true
	e = w.spawn(kind, Vector3(randf_range(-2, 2), 0, -16))
	var r := {"hurt": 0.0, "time": 0.0, "won": false, "counters": 0}
	var was := {"counter": "", "state": e.state, "t": 0.0, "end": -999, "row": 0, "struck": -999, "hp": e.hp + e.guard, "taps": []}
	if e.hp != Enemy.KIND[kind].hp:
		fails += 1
	if teach:
		a.trust.clear()  # so that every fight has the full chance of a counter
	for i in 2400:
		if teach and i % 30 == 0:
			var tags: Array = []
			for q in 6:
				tags.append({"at": a._clock, "tags": [teach], "w": 1.0})
			a._past[a.HABITS[teach][0]] = tags
		k.target = e
		_look()
		_play(style, teach if teach != "far" or i < 480 else "")  # keeps away for 8 s at most, then goes in
		_hands()
		await ticks(1)
		r.time += 1 / 60.0
		if k.health < 100.0:
			log_.dmg[snappedf(100.0 - k.health, .1)] = true
			r.hurt += 100.0 - k.health
			k.health = 100.0
		if not is_instance_valid(e) or not e.alive():
			r.won = r.hurt < 100.0
			break
		_watch(was, r)
	up()
	if is_instance_valid(e):
		e.free()
	w.foes.clear()
	Game.attackers.clear()
	for s in get_tree().get_nodes_in_group("spine"):
		s.free()
	await ticks(2)
	return r

## Notes everything the fairness rules are about.
func _watch(was: Dictionary, r: Dictionary) -> void:
	air = 0 if k.is_on_floor() else air + 1
	log_.states[e.state] = true
	if e.hp + e.guard < was.hp:
		was.taps.append(tick)
		was.struck = -999  # the opening was used
	was.hp = e.hp + e.guard
	if e.counter != was.counter:
		if e.counter == "":
			was.end = tick
		else:
			log_.counters += 1
			r.counters += 1
			log_.overlap += int(was.counter != "")
			# two in a row are allowed, a third needs 3 s of rest
			was.row = was.row + 1 if tick - was.end < 175 else 1
			log_.row = maxi(log_.row, was.row)
			var shown := true
			if e.counter == "evade":
				shown = tick - acts.get("heavy", 9999) >= LAG - 1
			elif e.counter == "brace":
				shown = was.taps.filter(func(x): return tick - x < 80).size() >= 2 or air >= LAG - 1 or tick - acts.get("hook", 9999) >= LAG - 1
			log_.blind += int(not shown)
	if e.state != was.state:
		if was.state == "windup" and e.state in ["hold", "leap", "attack"]:
			log_.short_windup = minf(log_.short_windup, (was.t + 1 / 60.0) / e.k.windup)
		if e.state == "windup" and was.struck > 0:
			log_.opening = minf(log_.opening, (tick - was.struck) / 60.0)
		if e.state in ["recover", "grounded"] and was.state != "circle":   # a ray that Kit knocked down did not end a move of its own
			was.struck = tick
	was.counter = e.counter
	was.state = e.state
	was.t = e.t

func _fair(kind: String) -> void:
	ok("%s: no wind-up under 80%%" % kind, log_.short_windup >= .8, "shortest %.0f%% of the listed one" % (log_.short_windup * 100))
	ok("%s: one counter at a time, never more than two in a row" % kind, log_.overlap == 0 and log_.row <= 2, "%d counters, at most %d in a row" % [log_.counters, log_.row])
	ok("%s: no reaction to anything seen for under .25 s" % kind, log_.blind == 0, log_.blind)
	ok("%s: an opening after every attack and brace" % kind, log_.opening >= .85, "shortest %.2f s" % log_.opening)
	var full: float = Enemy.KIND[kind].dmg
	ok("%s: damage as listed" % kind, log_.dmg.keys().all(func(x): return absf(x - full) < .11 or kind == "urchin" and x < full + .11), log_.dmg.keys())
	if kind in ["oilskin", "doorman"]:
		var bad := hits.filter(func(h): return h[1] == "attack" and (h[2] < .08 or h[2] > .08 + Enemy.ACTIVE + .001) or h[1] != "attack")
		ok("%s: a blow hurts for .12 s at most" % kind, bad.is_empty(), "%d blows, outside the window %s" % [hits.size(), bad])

# ---------- a player's eyes and hands ----------

func _look() -> void:
	var p := e.state
	if p == "windup" and e._ap and e._ap.current_animation == "coil":
		p = "coil"
	var sp: Array = []
	for s in get_tree().get_nodes_in_group("spine"):
		if not s.back:
			sp.append([s.global_position, s.v])
	seen.append({"pose": p, "at": e.global_position, "yaw": e.yaw, "spines": sp})
	if seen.size() > LAG + 1:
		seen.pop_front()
	if seen[0].pose != pose:
		if seen[0].pose in ["windup", "coil"]:
			answered = false
			began = tick - LAG
		pose = seen[0].pose
		pose_at = tick - LAG

func up() -> void:
	for x in Game.KEYS:
		Input.action_release(x)
	held.clear()

func tap(x: String) -> void:
	if x not in held:
		held[x] = 4
		Input.action_press(x)

func _hands() -> void:
	for x: String in held.keys():
		held[x] -= 1
		if held[x] == 2:
			Input.action_release(x)
		elif held[x] <= 0:
			held.erase(x)

func walk(d: Vector3) -> void:
	var c: float = w.cam.yaw
	var x := d.dot(Vector3(cos(c), 0, -sin(c)))
	var y := d.dot(Vector3(-sin(c), 0, -cos(c)))
	for q: Array in [["right", x], ["left", -x], ["fwd", y], ["back", -y]]:
		if q[1] > .05:
			Input.action_press(q[0], q[1])
		else:
			Input.action_release(q[0])

func dodge(d: Vector3) -> void:
	walk(d)
	if k.state == "roll":
		answered = true
		side = 1.0 if randf() < .5 else -1.0
	elif not k.winded and k.state in ["move", "attack"]:
		tap("dash")

# ---------- the players ----------

func _play(style: String, teach: String) -> void:
	var p: Dictionary = seen[0]
	var d: Vector3 = p.at - k.global_position
	var high := d.y > 1.6
	d.y = 0
	var far := d.length()
	var to := d.normalized()
	var age := (tick - pose_at) / 60.0
	var wind: float = Enemy.KIND[e.kind].windup
	if style in ["light", "heavy"]:  # walks up and swings, whatever happens
		walk(to if far > 1.7 else Vector3.ZERO)
		if far < 2.4:
			tap(style)
		return
	if style == "parry":  # stands close, parries every attack in its usual rhythm, hits only what staggers
		if pose == "stagger":
			walk(to if far > 1.6 else Vector3.ZERO)
			if far < 2.3:
				tap("light")
			return
		var keep: float = {"oilskin": 1.7, "doorman": 1.8, "urchin": 3.5, "kiteray": 9.0}[e.kind]
		walk(to if far > keep else Vector3.ZERO)
		var blow: float = wind + {"oilskin": .09, "doorman": .09, "urchin": (far - .9) / 12.0, "kiteray": (k.global_position.distance_to(p.at) - 1.2) / 14.0}[e.kind]
		if not answered and (tick - began) / 60.0 >= blow - .07:
			answered = true
			tap("parry")
		return
	_answer(p, to, far, high, age, wind, teach)

## A player who reads the enemy and uses the listed answers.
func _answer(p: Dictionary, to: Vector3, far: float, high: bool, age: float, wind: float, teach: String) -> void:
	var across := to.cross(Vector3.UP)
	for s: Array in p.spines:  # step out of the line of anything that flies
		var now: Vector3 = s[0] + s[1] * .25
		var gap: Vector3 = k.global_position + Vector3.UP - now
		if gap.dot(s[1]) > 0.0 and gap.length() < 3.2:
			dodge(across * side)
			return
	# which way it is turned: past Kit's left or right
	var off := Vector3(sin(p.yaw), 0, cos(p.yaw)).dot(across)
	var safe := across * (-signf(off) if absf(off) > .2 else side)
	match pose:
		"stagger":
			walk(to if far > 1.6 else Vector3.ZERO)
			if far < 2.3 and k.state == "move":
				tap("heavy" if age < .9 else "light")
		"brace":  # a heavy opens it; if that is out of reach, wait until it stands open
			walk(Vector3.ZERO if far < 2.0 or high else to)
			if far < 2.4 and not high and k.is_on_floor():
				tap("heavy")
		"hold":  # hit it while it hesitates, else keep moving
			if e.kind != "kiteray" and far < 2.4 and age < .42:
				tap("light")
			else:
				walk(safe)
		"windup":
			if e.kind == "kiteray" and (far > 5.0 or age < wind - .03):  # from afar the dive itself can be seen coming
				walk(Vector3.ZERO)
			elif e.kind == "urchin" and far > 3.5:
				walk(to)
			elif age >= wind and not answered:
				dodge(safe)
			else:
				walk(Vector3.ZERO)
		"coil":
			if age >= wind + .02 and not answered:
				dodge(safe)
			else:
				walk(safe)
		"leap", "attack":
			if not answered:
				dodge(safe)
			else:
				walk(safe)
		"evade":
			walk(Vector3.ZERO)
		"recover", "grounded", "hurt":
			_hit(to, far, high, "")
		_:
			if high:
				walk(Vector3.ZERO)
				if teach == "hook":
					tap("hook")
			else:
				_hit(to, far, high, teach)

func _hit(to: Vector3, far: float, high: bool, teach: String) -> void:
	if teach == "far" and far < 6.0:
		walk(-to if far < 4.5 else Vector3.ZERO)
		return
	if teach == "hook" and far > 4.0 and k.hook.wait <= 0.0:
		walk(Vector3.ZERO)
		tap("hook")
		return
	walk(to if far > 1.6 else Vector3.ZERO)
	if far > 2.3 or high:
		return
	if teach == "air":
		if k.is_on_floor():
			tap("jump")
		elif k.velocity.y < 2.0:
			tap("light")
	elif k.state == "move" or k.state == "attack" and k.t > k.sword.blow[4] - .1:
		if k._want_t > .3:
			mix += 1
			tap("heavy" if teach == "heavy" or mix % 3 == 0 and teach != "light" else "light")

# ---------- the rules, one by one ----------

func still(kind: String, at: float) -> void:
	up()
	w.rank = 4
	k.revive(Vector3(0, .1, -9))
	k.yaw = PI
	k.invuln = 0.0
	k.body.set_armed(true)
	e = w.spawn(kind, Vector3(0, 0, -9 - at))
	if kind == "kiteray":
		e.position.y = .9
		e._to("grounded")
	await ticks(12)

func gone() -> void:
	up()
	for x in w.foes.duplicate():
		x.free()
	w.foes.clear()
	Game.attackers.clear()
	await ticks(2)

func learn(tag: String, n := 8) -> void:
	for i in n:
		a._note(a.HABITS[tag][0], [tag])

func _rules() -> void:
	await still("oilskin", 40)
	var tier := func(rank: int, level: int) -> int:
		e.rank = rank
		Game.level = level
		return a.tier(e)
	ok("tiers: the enemy's rank, one more from level 6, beginners never", range(5).map(func(q): return tier.call(q, 1)) == [0, 1, 2, 3, 4] and range(5).map(func(q): return tier.call(q, 40)) == [0, 2, 3, 4, 4])
	Game.level = 1
	# chance
	var rates: Array = []
	learn("light", 12)
	for l in 5:
		e.rank = l
		var n := 0
		for i in 4000:
			n += int(a.answer(e, ["light"]) != "")
		rates.append(n / 4000.0)
	ok("counters: more often with every tier, never over 70%", rates[0] == 0.0 and rates[0] < rates[1] and rates[1] < rates[2] and rates[2] < rates[3] and rates[3] < rates[4] and rates[4] < .72, rates)
	a.trust["brace"] = 1.0
	a.result("brace", true)
	ok("a counter that keeps working stays at 70%", a.chance("brace", 4) <= .7, a.chance("brace", 4))
	a.result("brace", false)
	a.result("brace", false)
	ok("a beaten one is tried less", a.chance("brace", 4) < .3, "%.2f" % a.chance("brace", 4))
	# habits need samples, and fade
	a._past.clear()
	learn("light", 3)
	ok("three actions are not a habit yet", not a.known("light", e))
	learn("light", 3)
	ok("six are", a.known("light", e))
	var need := 0
	while a.known("light", e):
		need += 1
		a._note("strike", ["heavy"], 2.0)
	ok("other attacks make it fade", need <= 3, "after %d heavies" % need)
	a._past.clear()
	for i in 12:
		a._note("strike", [["light", "light", "heavy"][i % 3]], 2.0 if i % 3 == 2 else 1.0)
	ok("light, light, heavy is never a habit", not a.known("light", e) and not a.known("heavy", e))
	a._past.clear()
	learn("parry", 12)
	a.forget(.5)
	var half: int = a._past.guard.size()
	a.forget(1.0)
	ok("rest forgets", half == 6 and not a.known("parry", e), "12, then %d, then %d" % [half, a._past.guard.size()])
	# only the most experienced have been told what happened before they came
	a._past.clear()
	learn("light", 12)
	await ticks(5)
	var told: Array = []
	for rank in 5:
		await gone()
		await still("oilskin", 40)
		e.rank = rank
		told.append(a.known("light", e))
	ok("news of Kit's habits reaches rank 4 only", told == [false, false, false, false, true], told)
	learn("light", 6)
	e.rank = 3
	ok("rank 3 has to see them itself", a.known("light", e))
	# experienced ones hesitate for longer or shorter, beginners never
	var spread: Array = []
	for rank in [0, 4]:
		e.rank = rank
		var h: Array = []
		for i in 40:
			e._to("chase")
			e._begin("parry")
			h.append(e._hold)
		spread.append(h.max() - h.min())
		ok("a held blow leaves room for its .25 s glint, at rank %d" % rank, h.min() >= .40, h.min())
	ok("rank 4 varies its timing, rank 0 does not", spread[0] == 0.0 and spread[1] > .3, spread)
	a._past.clear()
	await gone()
	# rewind takes back what was learned from it
	await still("oilskin", 40)
	learn("parry", 5)
	await ticks(20)
	for i in 3:
		tap("light")
		for q in 30:
			_hands()
			await ticks(1)
	var before: int = a._past.strike.size()
	k.charges = 3.0
	Input.action_press("rewind")
	await ticks(50)  # two ticks back per tick: 100 of the 110 since the parries
	Input.action_release("rewind")
	await ticks(20)
	ok("rewinding drops what Kit took back, and nothing older", before == 3 and a._past.strike.is_empty() and a._past.guard.size() == 5, "strikes %d -> %d, parries %d" % [before, a._past.strike.size(), a._past.guard.size()])
	await gone()
	# a heavy called off within .25 s is not answered; one carried through is, sometimes
	for cancel in [true, false]:
		var hops := 0
		for i in 12:
			seed(i)
			a._past.clear()
			a.trust.clear()
			learn("heavy", 12)
			await still("oilskin", 2.2)
			e._wait = 5.0
			tap("heavy")
			for q in 40:
				_hands()
				if cancel and q == 12:
					Input.action_press("back")
					tap("dash")
				await ticks(1)
				if e.counter == "evade":
					hops += 1
					break
			await gone()
		ok("heavy %s: hops away %s" % ["called off after .2 s" if cancel else "carried through", "never" if cancel else "often"], hops == 0 if cancel else hops > 4 and hops < 12, "%d of 12" % hops)
	# stagger beats a brace, for every kind; a light does not
	for kind: String in Enemy.KIND:
		await still(kind, 1.6)
		e._begin("light")
		var hp := e.hp
		e.take_hit(10, 5, k.global_position, 0, false)
		var held_ := e.hp == hp and e.state == "windup"
		e.take_hit(28, 30, k.global_position, 0, true)
		ok("%s: brace stops a light, a heavy opens it" % kind, held_ and e.state == "stagger" and e.hp == hp, e.state)
		await gone()
		if kind != "kiteray":
			await still(kind, 1.6)
			e.k = e.k.duplicate()
			e._begin("parry")
			while e.state != "hold":
				await ticks(1)
			await ticks(20)
			e.take_hit(10, 5, k.global_position, 0, false)
			ok("%s: a light stops a feint" % kind, e.state == "hurt", e.state)
			await gone()
	# the crowd rule at tier 4, with every habit known
	await still("oilskin", 6)
	for kind: String in ["oilskin", "doorman", "urchin", "kiteray"]:
		w.spawn(kind, Vector3(randf_range(-6, 6), 0, -16))
	var most := 0
	for i in 1500:
		if i % 60 == 0:
			for h: String in a.HABITS:
				learn(h, 2)
		tap(["light", "heavy", "dash", "parry"][i / 40 % 4])
		_hands()
		await ticks(1)
		k.health = 100.0
		most = maxi(most, w.foes.filter(func(x): return x.state in Enemy.STRIKING).size())
	ok("at most two attack at once at rank 4", most == 2, most)
	await gone()

# ---------- a group with roles ----------

func _pair(rank: int) -> void:
	await gone()
	a._past.clear()
	w.rank = rank
	k.revive(Vector3(0, .1, -9))
	k.yaw = PI
	for x: float in [-1.5, 1.5]:
		w.spawn("oilskin", Vector3(x, 0, -13))

## Who starts a blow within so many ticks. Kit never gets hurt here.
func _blows(n: int) -> Array:
	var who: Array = []
	var was := {}
	for i in n:
		k.invuln = 1.0
		k.stamina = 100.0
		await ticks(1)
		for x: Enemy in w.foes:
			if x.state == "windup" and was.get(x) != "windup":
				who.append(x)
			was[x] = x.state
	return who

func _group() -> void:
	var early := {}
	for rank in [3, 4]:
		var both := 0
		for i in 6:
			seed(i)
			await _pair(rank)
			for x: Enemy in w.foes:
				x._wait = 0.0
			var who: Array = await _blows(200)
			both += int(w.foes.all(func(x): return x in who))
		early[rank] = both
	ok("rank 3: both go at Kit; rank 4: one presses, the other waits", early[3] >= 4 and early[4] <= 1, "both attacked within 3.3 s in %s of 6" % early)
	var used := 0
	var soonest := 99.0
	for i in 6:
		seed(i)
		await _pair(4)
		await _blows(100)
		var other: Enemy = w.foes[0] if a.waits(w.foes[0]) else w.foes[1]
		other._wait = 0.0
		other._idle_wait = 0.0
		Input.action_press("back")
		tap("dash")
		var at := tick
		var hit_at := -1
		for q in 70:
			_hands()
			await _blows(1)
			if other.state == "windup" and hit_at < 0:
				hit_at = tick
		up()
		if hit_at > 0:
			used += 1
			soonest = minf(soonest, (hit_at - at) / 60.0)
	ok("the waiting one goes for the dodge, once it has been in sight for .25 s", used >= 4 and soonest >= .25, "%d of 6, soonest after %.2f s" % [used, soonest])
	seed(1)
	await _pair(4)
	var all: Array = await _blows(900)
	ok("and is not idle for ever against someone who never dodges", w.foes.all(func(x): return x in all), all.size())
	await gone()
