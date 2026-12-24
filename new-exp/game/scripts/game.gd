extends Node
## Progress that outlives a scene: level, glint, cards, save file, and the input map.

signal changed
signal offer_ready

const SAVE := "user://save.json"
# id: [title, kind, line from the lore, cap, benefit per copy, drawback per copy]
# Every card costs something, and the strong ones a lot. tests/run.gd "cards" goes through every possible hand.
const CARDS := {
	"hold_door": ["Hold the Door", "Defence", "Somebody has to be last through.", 4, "Damage taken x0.95", "Breath returns x0.96"],
	"fishwife": ["Fishwife's Arm", "Attack", "Forty years of herring. Mind your fingers.", 4, "Damage dealt x1.10", "Damage taken x1.02"],
	"late_boat": ["Late for the Boat", "Movement", "Run. They might still see you.", 4, "Run speed x1.04", "Damage dealt x0.98"],
	"flask": ["Shared Flask", "Healing", "You first. No, you.", 4, "Broth heals x1.15", "Drinking takes x1.12"],
	"rigger": ["Rigger's Reach", "Hook", "Never look at the drop. Look at the rope.", 3, "Hook range x1.10", "Enemy hook wait x1.08"],
	"last_word": ["The Last Word", "Attack", "I had one more thing to say.", 3, "Damage dealt x1.25", "Damage taken x1.20"],
	"armour": ["Borrowed Armour", "Defence", "It fitted my brother.", 3, "Damage taken x0.85", "Speed x0.95, breath x0.90"],
	"barefoot": ["Barefoot on the Roofs", "Movement", "Slates are warm till nine.", 2, "+1 jump in the air", "Max health x0.88"],
	"cut_line": ["Cut the Line", "Hook", "Let go of me, then.", 3, "Pull x1.20, hooking hurts", "Enemy hook wait x1.35"],
	"surgeon": ["The Surgeon's Hour", "Healing", "Hold still. This part is quick.", 3, "Hits heal you a little", "Broth heals x0.75"],
	"look_back": ["Don't Look Back", "Rewind", "I looked back.", 3, "Rewind length x1.25", "Each rewind costs 8 health"],
	"more_hand": ["One More Hand", "Rewind", "Take it. I have another.", 3, "Defeats return rewind", "Rewind recharge x1.45"],
	"riposte": ["After You", "Attack", "He bowed. I'd never seen a man regret it faster.", 2, "Staggered foes take +0.45", "Damage dealt x0.92"],
	"no_luggage": ["No Luggage", "Movement", "Leave the clock. Leave the clock, Edie.", 2, "Effort costs x0.75", "Damage dealt x0.92"],
	"second_helping": ["Second Helping", "Defence", "Eat. We don't know when.", 2, "Max health x1.20", "Breath returns x0.85"],
}
const PLACES := {"longberth": "res://longberth.tscn", "forest": "res://forest.tscn", "wrecks": "res://wrecks.tscn", "kelpstand": "res://main.tscn"}
const NAMES := {"longberth": "Longberth", "forest": "the Forest Edge", "wrecks": "the Hanging Wrecks", "kelpstand": "the Muster Basin"}
const KEYS := {
	"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "dash": [KEY_SHIFT], "roll": [KEY_C],
	"hook": [KEY_F], "rewind": [KEY_R], "parry": [KEY_Q, KEY_V, -MOUSE_BUTTON_XBUTTON1], "broth": [KEY_1], "use": [KEY_E], "travel": [KEY_T], "ring": [KEY_G], "sheathe": [KEY_X],
	"light": [-MOUSE_BUTTON_LEFT], "heavy": [-MOUSE_BUTTON_RIGHT], "lock": [-MOUSE_BUTTON_MIDDLE],
}

var level := 1
var glint := 0
var cards := {}
var offer: Array = []
var sensitivity := 1.0
var mouse_steers := false   # false: the mouse only looks, and a held direction key keeps its course
var captions := false        # says in words where a bell answers from
var sound := true:           # off: everything is silent, and bells answer in words
	set(v):
		sound = v
		AudioServer.set_bus_mute(0, not v)
var save_path := SAVE  # tests use their own file
var rewinding := false
var place := "longberth"     # where the player is
var bells: Array = []       # places whose bell Kit has rung: they can be reached from any other bell
var story := {}             # what has happened: name -> true
var arrive := ""            # how Kit comes into the next place: at its bell, by the breach, or "" for the usual start
var carry := {}             # health, broth and rewinds that go along
var started := false        # the title has been shown
var attackers := {}  # enemies attacking now; at most two

const SETTINGS := "user://settings.cfg"
const KEPT := ["sensitivity", "mouse_steers", "captions", "sound"]

## What the pause menu sets. Tests and pictures neither read nor write it.
func keep(path := SETTINGS) -> void:
	if path == SETTINGS and OS.get_cmdline_user_args():
		return
	var c := ConfigFile.new()
	for s: String in KEPT:
		c.set_value("menu", s, get(s))
	c.save(path)

func recall(path := SETTINGS) -> void:
	var c := ConfigFile.new()
	if path == SETTINGS and OS.get_cmdline_user_args() or c.load(path) != OK:
		return
	for s: String in KEPT:
		var v: Variant = c.get_value("menu", s, get(s))
		if typeof(v) == typeof(get(s)):
			set(s, v)

func _enter_tree() -> void:
	recall()
	for a: String in KEYS:
		InputMap.add_action(a)
		for k: int in KEYS[a]:
			var e: InputEvent
			if k < 0:
				e = InputEventMouseButton.new()
				e.button_index = -k
			else:
				e = InputEventKey.new()
				e.physical_keycode = k
			InputMap.action_add_event(a, e)

## Off to another place, behind a short fade.
func go(to: String, how := "") -> void:
	if to not in PLACES or carry:
		return
	var h: Kit = get_tree().current_scene.hero
	carry = {"health": h.health, "broth": h.broth, "charges": h.charges}
	place = to
	arrive = how
	store()
	attackers.clear()
	var l := CanvasLayer.new()
	l.layer = 50
	var c := ColorRect.new()
	c.color = Color(.03, .13, .14, 0)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_child(c)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(c, "color:a", 1.0, .35)
	await tw.finished
	get_tree().change_scene_to_file(PLACES[to])
	await get_tree().scene_changed
	tw = create_tween()
	tw.tween_property(c, "color:a", 0.0, .5).set_delay(.15)
	tw.tween_callback(l.queue_free)

func n(id: String) -> int:
	return cards.get(id, 0)

func stat(what: String) -> float:
	match what:
		"taken": return pow(.95, n("hold_door")) * pow(1.02, n("fishwife")) * pow(1.20, n("last_word")) * pow(.85, n("armour"))
		"dealt": return pow(1.10, n("fishwife")) * pow(1.25, n("last_word")) * pow(.98, n("late_boat")) * pow(.92, n("riposte") + n("no_luggage"))
		"stagger": return 1.5 + .45 * n("riposte")          # what a staggered enemy takes
		"speed": return pow(1.04, n("late_boat")) * pow(.95, n("armour"))
		"max_health": return 100.0 * pow(.88, n("barefoot")) * pow(1.20, n("second_helping"))
		"broth": return 40.0 * pow(1.15, n("flask")) * pow(.75, n("surgeon"))
		"drink": return 1.2 * pow(1.12, n("flask"))         # seconds
		"effort": return pow(.75, n("no_luggage"))          # stamina used by every move
		"breath": return pow(.96, n("hold_door")) * pow(.90, n("armour")) * pow(.85, n("second_helping"))   # stamina coming back
		"air_jumps": return n("barefoot")
		"hook_range": return 14.0 * pow(1.10, n("rigger"))
		"hook_pull": return 18.0 * pow(1.20, n("cut_line"))
		"hook_damage": return 12.0 * pow(1.25, n("cut_line") - 1) if n("cut_line") else 0.0
		"hook_wait": return 2.0 * pow(1.35, n("cut_line")) * pow(1.08, n("rigger"))
		"leech": return 2.0 * pow(1.4, n("surgeon") - 1) if n("surgeon") else 0.0
		"rewind_len": return 3.0 * pow(1.25, n("look_back"))
		"rewind_cost": return 8.0 * pow(1.25, n("look_back") - 1) if n("look_back") else 0.0
		"rewind_gain": return .25 * pow(1.4, n("more_hand") - 1) if n("more_hand") else 0.0
		"recharge": return 30.0 * pow(1.45, n("more_hand"))
	assert(false, "unknown stat " + what)
	return 0.0

func cost() -> int:
	return 60 + 30 * (level - 1)

func add_glint(amount: int) -> void:
	glint += amount
	if offer.is_empty() and glint >= cost():
		level_up()
	changed.emit()

func level_up() -> void:
	var o := make_offer(get_tree().current_scene.get("rope") != false)   # no rope cards before the rope is found
	if o.is_empty():
		return  # every card is at its cap
	glint -= cost()
	level += 1
	offer = o
	store()
	offer_ready.emit()

func make_offer(has_hook: bool) -> Array:
	var pool := CARDS.keys().filter(func(c): return n(c) < CARDS[c][3] and (has_hook or CARDS[c][1] != "Hook") and (owns("rewind") or CARDS[c][1] != "Rewind"))
	pool.shuffle()
	if cards.is_empty() and "hold_door" in pool:  # the first memory in the story
		pool.erase("hold_door")
		pool.push_front("hold_door")
	var o: Array = []
	for again in [false, true]:      # three different kinds if there are that many
		for c: String in pool:
			if o.size() < 3 and c not in o and (again or o.all(func(q): return CARDS[q][1] != CARDS[c][1])):
				o.append(c)
	return o

func pick(id: String) -> void:
	if id not in offer or n(id) >= CARDS[id][3]:
		return
	cards[id] = n(id) + 1
	offer = []
	store()
	changed.emit()
	if glint >= cost():
		level_up()

func store() -> void:
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"version": 1, "level": level, "glint": glint, "cards": cards, "offer": offer, "place": place, "bells": bells, "story": story}))
	f.close()
	var d := DirAccess.open("user://")
	if _read(save_path) != null:  # never replace a good backup with a damaged file
		d.rename(save_path, save_path + ".bak")
	d.rename(save_path + ".tmp", save_path)

func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or j.data is not Dictionary or int(j.data.get("version", 0)) != 1:
		return null
	return j.data

func restore() -> bool:
	var d: Variant = _read(save_path)
	if d == null:
		d = _read(save_path + ".bak")
	if d == null:
		return false
	level = maxi(1, int(d.get("level", 1)))
	glint = maxi(0, int(d.get("glint", 0)))
	cards = {}
	for c: String in d.get("cards", {}):
		if c in CARDS:
			cards[c] = clampi(int(d.cards[c]), 0, CARDS[c][3])
	offer = d.get("offer", []).filter(func(c): return c in CARDS)
	place = d.get("place", "longberth") if d.get("place", "") in PLACES else "longberth"
	bells = d.get("bells", []).filter(func(b): return b in PLACES)
	story = d.get("story", {})
	changed.emit()
	return true

## A sword and the rewind have to be earned in games begun since they are; older ones, and the tests, have them.
func owns(what: String) -> bool:
	return not story.get("earns", false) or story.get(what, false)

func new_game() -> void:
	reset()
	story.earns = true

func reset() -> void:
	bells = []
	story = {}
	level = 1
	glint = 0
	cards = {}
	offer = []
	changed.emit()
