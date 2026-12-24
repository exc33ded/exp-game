extends Node
## Learns how the player fights and lets enemies answer it.
## It only knows what Kit has already done, or a move that has been in plain sight for SEE seconds. It never reads input.

const SEE := .25          # a move must be visible this long before an enemy may react to it
const MOST := .70         # no counter is ever more likely than this
const KEEP := 12          # actions remembered in each group
const FADE := .9          # weight of an action compared with the next newer one
const AGAIN := [0.0, 0.0, 0.0, .35, .60]   # chance that a counter which Kit did not beat is followed by a second one
const PATIENCE := 4.0     # a waiting enemy strikes after this long even if Kit never dodges
# by tier 0..4: chance of a counter, how many samples make a habit, and which share of the group it needs
const CHANCE := [0.0, .30, .45, .60, .70]
const NEED := [99, 6, 5, 4, 4]
const SHARE := [1.0, .90, .80, .72, .65]
# habit: [group it is judged in, the counter that answers it]
const HABITS := {
	"light": ["strike", "brace"], "heavy": ["strike", "evade"], "air": ["strike", "brace"],
	"hook": ["opening", "brace"], "far": ["range", "lunge"],
	"parry": ["guard", "feint"], "left": ["guard", "lead"], "right": ["guard", "lead"], "early": ["guard", "late"],
}
const CAN := {
	"oilskin": ["brace", "evade", "feint", "lead", "late", "lunge"],
	"doorman": ["brace", "evade", "feint", "late", "lunge"],
	"urchin": ["brace", "evade", "feint", "lead"],
	"kiteray": ["brace", "evade", "feint", "lead"],
}

var hero: Kit
var move := 0                # counts Kit's moves, so that an enemy judges each one once
var trust := {}              # counter: how well it has worked lately, .3 to 1
var _past := {}              # group: [{at, tags, w}], oldest first
var _clock := 0              # physics ticks that Kit can rewind
var _last_strike := -999
var _air := 0.0
var _undo := false
var _rolled := -999          # when Kit last rolled
var _press: Enemy            # the one of a rank 4 group that goes at Kit while the others wait for the dodge

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hero.acted.connect(_on_acted)

## How well this enemy adapts, 0 to 4: its own experience, and one more against a Kit of level 6. Beginners never do.
static func tier(e: Enemy) -> int:
	return 0 if e.rank < 1 else mini(4, e.rank + int(Game.level >= 6))

func _physics_process(dt: float) -> void:
	if Game.rewinding:
		_undo = true
		return
	if _undo:  # what Kit took back was never seen
		_undo = false
		_clock -= hero.rewind.rewound
		_last_strike = mini(_last_strike, _clock)
		for g: String in _past:
			_past[g] = _past[g].filter(func(a): return a.at <= _clock)
		_rolled = mini(_rolled, _clock - 999)
		for e: Enemy in get_tree().get_nodes_in_group("enemy"):
			e.met = mini(e.met, _clock)
	if get_tree().paused or hero._stop > 0.0:
		return
	_clock += 1
	if hero.is_on_floor() or hero.state not in ["move", "attack"]:
		_air = 0.0
	else:
		if _air == 0.0:
			move += 1
		_air += dt
	if _clock % 90 == 0 and hero.state != "dead":  # how far Kit keeps from the nearest enemy
		var d := 99.0
		for e: Enemy in get_tree().get_nodes_in_group("enemy"):
			if e.alive():
				d = minf(d, e.global_position.distance_to(hero.global_position))
		if d < 16.0:
			_note("range", ["far"] if d > 5.0 else [])

func _note(group: String, tags: Array, w := 1.0) -> void:
	var a: Array = _past.get_or_add(group, [])
	a.append({"at": _clock, "tags": tags, "w": w})
	if a.size() > KEEP:
		a.pop_front()

func _on_acted(what: String, dir: Vector3) -> void:
	move += 1
	match what:
		"parry":
			_note("guard", ["parry"])
		"dash", "roll":
			_rolled = _clock
			var e := _threat()
			if e:
				var tags: Array = []
				var side := dir.dot(_aside(e))
				if absf(side) > .5:
					tags.append("left" if side < 0.0 else "right")
				if e.state == "windup" and e.t < e.k.windup * .55:
					tags.append("early")
				_note("guard", tags)
		_:
			var kind := what if what in ["heavy", "air", "hook"] else "light"
			if _clock - _last_strike > 120:
				_note("opening", [kind])
			_last_strike = _clock
			if kind != "hook":
				_note("strike", [kind], 2.0 if kind == "heavy" else 1.0)  # a heavy takes more than twice as long as a light

## The enemy whose attack Kit is answering.
func _threat() -> Enemy:
	var best: Enemy
	for e: Enemy in Game.attackers:
		if best == null or e.global_position.distance_to(hero.global_position) < best.global_position.distance_to(hero.global_position):
			best = e
	if best == null:
		for s in get_tree().get_nodes_in_group("spine"):
			if is_instance_valid(s.from):
				best = s.from
	return best

## Kit's "right" as the enemy sees the line between them.
func _aside(e: Enemy) -> Vector3:
	var f := hero.global_position - e.global_position
	f.y = 0
	return f.normalized().cross(Vector3.UP)

## Whether this enemy takes it for a habit. It knows what Kit did since it noticed Kit; the most experienced have been told the rest.
func known(habit: String, e: Enemy) -> bool:
	var a: Array = _past.get(HABITS[habit][0], [])
	if tier(e) < 4:
		a = a.filter(func(q): return q.at >= e.met)
	if a.size() < NEED[tier(e)]:
		return false
	var all := 0.0
	var mine := 0.0
	var fade := 1.0
	for i in range(a.size() - 1, -1, -1):
		all += a[i].w * fade
		if habit in a[i].tags:
			mine += a[i].w * fade
		fade *= FADE
	return mine >= SHARE[tier(e)] * all

## The one of these habits that this enemy will answer now, or "".
func answer(e: Enemy, habits: Array) -> String:
	var fit := habits.filter(func(h): return HABITS[h][1] in CAN[e.kind] and known(h, e))
	if fit.is_empty():
		return ""
	var h: String = fit.pick_random()
	return h if randf() < chance(HABITS[h][1], tier(e)) else ""

func chance(counter: String, tier_: int) -> float:
	return minf(MOST, CHANCE[tier_] * trust.get(counter, 1.0))

# ---------- a group of rank 4 ----------

## Whether this one hangs back for Kit's dodge while another presses. Alone, or less experienced: never.
func waits(e: Enemy) -> bool:
	if tier(e) < 4:
		return false
	if not _presses(_press):
		_press = null
		for o: Enemy in e.world.foes:
			if _presses(o) and (_press == null or o.global_position.distance_to(hero.global_position) < _press.global_position.distance_to(hero.global_position)):
				_press = o
	return _press != null and _press != e

func _presses(e: Variant) -> bool:      # may be gone already
	return is_instance_valid(e) and e.alive() and e.state not in ["idle", "return", "search", "stagger"] and e._line and tier(e) == 4

## The moment a waiting one has been waiting for: a roll that has been in sight for SEE. Its blow still takes a full wind-up.
func opening() -> bool:
	var ago := (_clock - _rolled) / 60.0
	return ago >= SEE and ago < 1.0

## Where it waits: on the side Kit usually dodges to, else at the flank away from the presser.
func post(e: Enemy) -> Vector3:
	var side := _aside(_press) * (3.4 if known("right", _press) else -3.4 if known("left", _press) else 3.4 * signf(_aside(_press).dot(e.global_position - hero.global_position) + .001))
	return hero.global_position + side

## An enemy reports how its counter went. One that gets beaten is tried less.
func result(counter: String, worked: bool) -> void:
	trust[counter] = clampf(trust.get(counter, 1.0) + .25 if worked else trust.get(counter, 1.0) * .6, .3, 1.0)

## What Kit is visibly in the middle of: "heavy", "hook", "air" or "".
func visible() -> String:
	if hero.state == "attack" and hero.sword.id == "heavy" and hero.t >= SEE:
		return "heavy"
	if hero.state == "hook" and hero.t >= SEE:
		return "hook"
	return "air" if _air >= SEE else ""

## Where a dodge to Kit's usual side ends up.
func dodge_spot(e: Enemy, far: float) -> Vector3:
	return hero.global_position + _aside(e) * (far if known("right", e) else -far)

## Rest: lets go of this share of what was learned, oldest first.
func forget(share: float) -> void:
	for g: String in _past:
		_past[g] = _past[g].slice(ceili(_past[g].size() * share))
	for c: String in trust:
		trust[c] = lerpf(trust[c], 1.0, share)
