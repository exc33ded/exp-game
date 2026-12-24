class_name Lesson
extends Node
## Teaches one thing at a time, where Kit first needs it, and is done when the player has done it. What is known stands in
## Game.story as "l_<id>". Each World has one of these; hud.gd draws `now`. Dodge and parry: the first time, the world holds
## its breath at the decisive moment until the player answers.

# id: [what to do, actions whose keys are shown, why, how often]
const ALL := {
	"strike": ["Strike", ["light"], "Three in a row; the third hits hardest.", 3],
	"heavy": ["Heavy blow", ["heavy"], "Slow, but it breaks a guard and stops a wind-up.", 1],
	"dodge": ["Roll out of a red sign", ["dash"], "Red cannot be parried. Roll as it comes down.", 1],
	"parry": ["Parry a gold sign", ["parry"], "Press it as the blow falls. A parried enemy stands open.", 1],
	"rewind": ["Hold: take it back", ["rewind"], "Time takes you back 3 seconds. Lost health returns. Beaten enemies stay beaten.", 1],
	"broth": ["Drink some broth", ["broth"], "+%d health. Stand clear, it takes a moment.", 1],
	"look": ["Look around", ["look"], "The wave stands on one side: that way leads out.", 1],
	"move": ["Walk", ["fwd", "left", "back", "right"], "Looking elsewhere does not bend your way.", 1],
	"jump": ["Jump", ["jump"], "Hold it to go higher.", 1],
	"ledge": ["Catch an edge, then climb", ["jump"], "Jump at it and keep running. Kit's hands do the rest.", 1],
	"roll": ["Roll", ["dash"], "Nothing can hurt Kit at the start of a roll.", 1],
	"sprint": ["Sprint: keep it held", ["dash"], "Hold it after a roll while running. It costs breath.", 1],
	"ring": ["Ring the hand bell", ["ring"], "Not sure where to go? Dorrit's line answers from there.", 1],
	"hook": ["Throw the rope", ["hook"], "Look at a ring until it is marked.", 1],
}
const FIGHT := ["strike", "heavy", "dodge", "parry"]
const ANSWER := {"dodge": "roll", "parry": "parry", "rewind": ""}    # what Kit does when the player has pressed the key
const CRATES := Vector3(-17, 8, -6.6)       # Pim's, in Longberth
const PATIENCE := 15.0                      # nobody is held for ever

var world: World
var on := false
var now := ""
var count := 0
var praise := ""            # just learned, for a moment
var praise_t := 0.0
var holding := ""           # "dodge" or "parry" while the world waits for the player
var pupil: Node3D           # the enemy that is teaching, or Marrin's net float

var _held := 0.0
var _once := false          # this blow has been held already
var _turned := 0.0
var _walked := 0.0
var _ran := 0.0
var _yaw := INF

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.hero.acted.connect(_on_acted)
	world.hero.hurt_taken.connect(func():
		if on and pupil and now in ["dodge", "parry"]:
			world.hud.notice("Nearly. It will come again."))

## The first time: Kit hangs in the air until the player takes the fall back.
func hold_rewind() -> void:
	holding = "rewind"
	_held = 0.0
	Engine.time_scale = .002

func _exit_tree() -> void:
	_let_go()

static func known(what: String) -> bool:
	return Game.story.get("l_" + what, false)

static func why(what: String) -> String:
	return ALL[what][2].replace("%d", str(roundi(Game.stat("broth"))))

## The key of an action as the player sees it.
static func key(action: String) -> String:
	if action == "look":
		return "Mouse"
	var e: InputEvent = InputMap.action_get_events(action)[0]
	if e is InputEventMouseButton:
		return {MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse"}.get(e.button_index, "Mouse %d" % e.button_index)
	return OS.get_keycode_string((e as InputEventKey).physical_keycode)

## A better thing to do next than the place itself knows, or nothing.
func goal() -> String:
	return "Climb to Pim's loft and look for the light" if to_loft() else ""

func to_loft() -> bool:
	return on and world.id == "longberth" and not known("ledge") and not Game.story.get("signed", false) and world.hero.global_position.y > 7.5

func learn(what: String) -> void:
	if not on or known(what):
		return
	Game.story["l_" + what] = true
	Game.store()
	praise = what
	praise_t = 1.4
	if what == "parry":
		world.hud.notice("Now strike: it stands open")
	if now == what:
		now = ""
	count = 0
	world.sound("glint", world.hero.global_position, 1.2, -6.0)

# ---------- which lesson ----------

func _process(dt: float) -> void:
	if holding == "rewind" and not Game.rewinding and not get_tree().paused:
		world.hero.body.crawl(minf(dt / Engine.time_scale, .1))
	if holding and (Game.rewinding or not get_tree().paused):
		_held += minf(dt / Engine.time_scale, .1)      # the frame in which time slows still has its full length
		if Game.rewinding or world.hero.state == ANSWER[holding] or _held > PATIENCE or holding != "rewind" and not is_instance_valid(pupil):
			_let_go()
	if not on:
		return
	praise_t -= dt
	if world.hud.film:
		now = ""
		return
	_watch(dt)
	var next := ""
	for what: String in ALL:
		if not known(what) and _wanted(what):
			next = what
			break
	if next != now:
		count = 0
	now = next

func _wanted(what: String) -> bool:
	var h := world.hero
	var p := h.global_position
	if what == "rewind":
		return world.hud.could_rewind() or h.charges >= 1.0 and world.prompt().begins_with("R ")
	if h.state == "dead" or h._dying > 0.0 or world.speech:
		return false
	if what in FIGHT:
		return is_instance_valid(pupil)
	if is_instance_valid(pupil) or Game.attackers:
		return false
	var s := -p.z                               # the way along the forest
	match what:
		"broth": return h.broth > 0 and h.health < 60.0 and h.is_on_floor()
		"look", "move": return true
		"jump": return world.id == "longberth" and p.distance_to(CRATES) < 7.5 or world.id == "forest" and s > 44.0 and s < 52.0 and p.y > -1.0
		"ledge": return h.state == "hang" or world.id == "longberth" and p.distance_to(CRATES) < 7.5 or world.id == "forest" and s > 84.0 and s < 92.0
		"roll": return world.id == "longberth" and p.y < 5.5 or world.id == "forest"
		"sprint": return world.id == "longberth" and p.z < -12.0 or world.id == "forest"
		"ring": return world.id == "forest"
		"hook": return world.id == "wrecks" and h.hook.find() != null
	return false

## Moves that leave no other trace than being made.
func _watch(dt: float) -> void:
	var h := world.hero
	if Game.rewinding:
		learn("rewind")
	if get_tree().paused:
		return
	var yaw := world.cam.yaw
	_turned += absf(angle_difference(_yaw, yaw)) if _yaw != INF and h.target == null else 0.0
	_yaw = yaw
	_walked += Vector2(h.velocity.x, h.velocity.z).length() * dt if h.state == "move" and h.is_on_floor() else 0.0
	_ran = _ran + dt if h.sprinting else 0.0
	if _turned > 1.2:
		learn("look")
	if _walked > 4.0:
		learn("move")
	if _ran > .7:
		learn("sprint")
	if h._jumping and h.velocity.y > 6.0:
		learn("jump")
	if h.state == "climb":
		learn("ledge")
	if h._drinking > 0.0 and h._drinking <= .3:      # swallowed
		learn("broth")
	if h.call_.wait > KitCall.EVERY - .5:
		learn("ring")

func _on_acted(what: String, _d: Vector3) -> void:
	if not on:
		return
	var h := world.hero
	if what == "hook":
		learn("hook")
	elif what == "roll":
		learn("roll")
		if is_instance_valid(pupil) and (pupil.state == "special" or pupil.state == "tell" and pupil.t > Enemy.SPECIAL[pupil.special][0] * .75):
			learn("dodge")
	elif what == "heavy" and _near(5.0):
		learn("heavy")
	elif (what.begins_with("light") or what in ["draw", "air"]) and now == "strike" and _near(4.0):
		count += 1
		if count >= ALL.strike[3]:
			learn("strike")

func _near(r: float) -> bool:
	return world.enemy_near(world.hero.global_position, r) or is_instance_valid(pupil) and pupil.global_position.distance_to(world.hero.global_position) < r

# ---------- the enemy that teaches ----------

func _physics_process(_dt: float) -> void:
	if not on or get_tree().paused:
		return
	pupil = _find()
	if pupil == null:
		return
	var h := world.hero
	if holding in ["dodge", "parry"]:       # only the answer counts: a blow or a jump may not swallow it
		_steady()
	_once = _once and pupil.state in ["special", "attack"]
	var far := Vector2(h.global_position.x - pupil.global_position.x, h.global_position.z - pupil.global_position.z).length()
	if world.foes.size() == 1:      # alone: it waits for its cue and lasts until the end of the lesson
		pupil.hp = maxf(pupil.hp, minf(pupil.k.hp, 43.0 * Game.stat("dealt")))
		var show := "strike" if not known("strike") or not known("heavy") else "dodge" if not known("dodge") else "parry"
		pupil._wait = 0.0 if show == "parry" else .5
		if show != "dodge":
			pupil._next = 5.0
		elif pupil.state == "chase" and pupil.t > 1.2 and far > 1.6 and far < 7.5:
			pupil._next = 0.0
			pupil._try_special("leap")
		if h.health < 45.0 and h.state != "dead" and h._dying <= 0.0:   # a failed try costs nothing that matters
			h.health = 45.0
			h.health_changed.emit()
	if pupil.state == "stagger" and h.state == "parry":
		learn("parry")
	elif holding == "" and not _once and h.invuln <= 0.0 and h.state in ["move", "attack"]:
		if not known("dodge") and pupil.state == "special" and pupil.special == "leap" and pupil.t > .28 and pupil.t < .42 and Vector2(h.global_position.x - pupil._goal.x, h.global_position.z - pupil._goal.z).length() < Enemy.SPECIAL.leap[2]:
			_hold("dodge")
		elif not known("parry") and known("dodge") and pupil.state == "attack" and pupil.t > .02 and pupil.t < .07 and h.is_on_floor() and far < pupil.k.reach + .1:
			var d := pupil.global_position - h.global_position
			h.yaw = atan2(d.x, d.z)
			_hold("parry")

func _find() -> Node3D:
	if FIGHT.all(func(q): return known(q)) or not Game.owns("sword"):
		return null
	for f: NetFloat in get_tree().get_nodes_in_group("practice"):
		if f.global_position.distance_to(world.hero.global_position) < 5.0:
			return f
	var best: Enemy
	var r := 12.0
	for e in world.foes:
		var d := e.global_position.distance_to(world.hero.global_position)
		if e.kind == "oilskin" and e.alive() and e.state not in ["idle", "return", "search"] and d < r:
			best = e
			r = d
	return best

func _steady() -> void:
	var h := world.hero
	if h.state not in ["move", ANSWER.get(holding, "")]:
		h.go("move")
	if h._jumping:
		h._jumping = false
		h.velocity.y = 0.0
	h._stop = 0.0
	h.stamina = Kit.STAMINA
	h.winded = false

func _hold(what: String) -> void:
	_steady()
	holding = what
	_once = true
	_held = 0.0
	Engine.time_scale = .002    # not 0: speeds are worked out by dividing by the time gone by

func _let_go() -> void:
	if holding == "rewind" and is_inside_tree():
		world.hero.body.pitch = 0.0
		create_tween().tween_property(world.cam, "yaw", 0.0, .8).set_trans(Tween.TRANS_SINE)       # along the bridge again
	if holding:
		holding = ""
		Engine.time_scale = 1.0
