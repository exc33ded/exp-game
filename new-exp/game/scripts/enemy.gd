class_name Enemy
extends CharacterBody3D
## What every enemy shares: states, turns, answers to habits, specials, being hit. Numbers of all kinds stand here (docs/systems.md section 6).
## Each kind has its own file, scripts/enemies/<kind>.gd: oilskin = a drowned sailor's bones, doorman = a shark with a
## ship's door, urchin, kiteray = a manta ray. A new enemy needs a row in KIND, a file there and a model; see "each kind answers these".
## Every kind has a special attack: a red sign, a red patch on the ground, no parry. States "tell" and "special".
## `counter` is the answer to a habit of the player's that is under way now, chosen by adapt.gd. With none, the pattern is fixed.
##   brace  guards against lights, then strikes back        beaten by a heavy
##   evade  hops away from a slow heavy, then strikes back   beaten by a light, or a heavy that is called off
##   feint  swings and stops, strikes a beat later           beaten by any hit during the stop, or by waiting
##   late   holds the raised blow, then leaps                the same
##   lead   aims at the side Kit always dodges to            beaten by the other side, or by standing still
##   lunge  leaps at someone who keeps away                  beaten by a step to the side

signal died(who: Enemy)

const RANKS := ["", "Wary ", "Seasoned ", "Veteran ", "Dread "]     # shown before the name

const KIND := {
	"oilskin": {"model": "sailor", "name": "Drowned Sailor", "hp": 60.0, "guard": 0.0, "dmg": 12.0, "glint": 10, "windup": .60, "reach": 1.9, "speed": 3.2, "radius": .42, "recover": .9, "mid": 1.0, "tall": 1.9},
	"doorman": {"model": "shark", "name": "Doorman", "hp": 90.0, "guard": 40.0, "dmg": 16.0, "glint": 20, "windup": .80, "reach": 2.2, "speed": 2.6, "radius": .55, "recover": 1.0, "mid": 1.0, "tall": 2.1},
	"urchin": {"model": "urchin", "name": "Bilge Urchin", "hp": 36.0, "guard": 0.0, "dmg": 10.0, "glint": 14, "windup": .90, "reach": 16.0, "speed": 0.0, "radius": .55, "recover": 2.1, "mid": .5, "tall": 1.1},
	"kiteray": {"model": "manta", "high": 4.0, "name": "Kiteray", "hp": 36.0, "guard": 0.0, "dmg": 12.0, "glint": 12, "windup": .70, "reach": 11.0, "speed": 5.5, "radius": .8, "recover": 1.5, "mid": .2, "tall": .9},
}
# special attack: seconds of warning, damage, radius of the red patch
const SPECIAL := {
	"leap": [.85, 20.0, 2.0],    # sailor: jumps at someone 3.5 to 7.5 m away and brings the cutlass down
	"charge": [.95, 22.0, 1.4],  # doorman: runs door first; hits a wall and stands open
	"spin": [.55, 14.0, 2.7],    # doorman: whoever gets behind it
	"burst": [.80, 16.0, 3.3],   # urchin: whoever stands next to it
	"slam": [.95, 18.0, 3.4],    # kiteray: drops on the spot; the wave along the ground can be jumped
}
const ACTIVE := .12
const STRIKING := ["windup", "hold", "leap", "attack", "tell", "special"]
const HOLD := .60          # how long a feint or a held blow waits; it glints .25 before it moves
const COOL := 3.0          # rest after a counter

var kind := "oilskin"
var id := ""
var hero: Kit
var world: Node3D
var k := {}
var hp := 1.0
var guard := 0.0
var state := "idle"
var t := 0.0
var yaw := 0.0
var radius := .4
var home := Vector3.ZERO

var _model: Node3D
var _ap: AnimationPlayer
var _parts := {}
var _wait := 0.0
var _freeze := 0.0
var _hit := false
var _dive := Vector3.ZERO
var _orbit := 0.0
var _flash := 0.0
var _mats: Array[Material] = []
var _side := 1.0
var counter := ""
var _worked := false       # the counter under way has hurt Kit
var _cool := 0.0
var _judged := -1          # the last move of Kit's this enemy has made up its mind about
var _taps := 0             # light hits in a row; -99 once this run of them has been judged
var _tap_t := 9.0
var _brace_in := 0.0
var _retry := 0.0
var _goal := Vector3.ZERO  # where a leap goes
var _aloft := false
static var specials := true  # tests of the ordinary attacks switch these off
var leash := 22.0          # how far from home it follows
var special := ""
var _next := 0.0           # time until the next special
var _behind := 0.0         # time Kit has been at its back or right beside it
var flesh: Flesh
var _sk: Skeleton3D
var _clips := {}
var _size_of := PackedVector3Array()   # each bone as the model has it
var _kick := Vector3.ZERO  # tilt of the whole body after a blow
var _kick_v := Vector3.ZERO
var _flat_was := Vector3.ZERO
var hurt_t := 9.0          # for the health bar
var _shape: CollisionShape3D

# what it knows of Kit; filled in by _perceive(), read by everything else
var called := true          # a bell told it where Kit is; others have to see or hear Kit
var rank := 0               # 0 to 4, from World.rank: how well it adapts (adapt.gd)
var met := 0                # adapt's clock when it noticed Kit: it has seen nothing before that
var _hold := HOLD           # this time's hesitation; the experienced vary it
var _chained := false       # the counter under way is already the second in a row
const FAR := 25.0           # further off than this an unaware enemy moves its limbs only every other tick
var _owed := 0.0
var _idle_wait := 0.0       # how long it has been hanging back for Kit's dodge
var _line := false          # nothing solid between them
var _aware := false         # has noticed Kit and not given up yet
var _spot := Vector3.ZERO   # where it last knew Kit to be
var _unseen := 0.0
var _notice := 0.0
var _look_in := 0.0
# the way there
var _path := PackedVector3Array()
var _step := 0
var _repath := 0.0
var _stuck := 0.0
var _detour := 0.0

# how a kind differs in small ways; set in its _init
var _start := "idle"
var _open := "recover"     # the state in which it stands open after a counter
var _sight_up := 5.0       # how far above or below it notices Kit
var _round := false        # its guard covers all sides
var _steady := false       # a heavy blow does not stop its wind-up

# ---------- each kind answers these ----------

func _build() -> void:  # after the model is there
	pass

func _think(_dt: float, _d: Vector3, _dist: float, _awake: bool) -> void:  # every tick: what to do in the present state
	pass

func _pose(_dt: float, _flat: Vector3) -> void:  # after the clip, before the weight
	pass

func _after_flesh(_dt: float) -> void:  # last of all: what the hands hold
	pass

func _anim(_n: String) -> void:  # start the motion of this name
	pass

func _hop(away: Vector3, side: Vector3) -> Vector3:  # speed of a hop out of the way
	return away * 8.0 + side * 6.5

func _flinch(push: Vector3) -> void:
	velocity = push
	_to("hurt")

func _collapse() -> void:  # the moment of defeat
	pass

func _shrink(_s: float) -> void:  # going away, s from 1 to 0
	pass

func _skin(src: BaseMaterial3D) -> Material:
	var mat: BaseMaterial3D = src.duplicate()
	mat.roughness = .72
	mat.rim_enabled = true
	mat.rim = .35
	mat.rim_tint = .6
	mat.emission_enabled = true
	mat.emission = Color(1, .85, .7)
	mat.emission_energy_multiplier = 0.0
	return mat

# ---------- shared ----------

func _ready() -> void:
	k = KIND[kind]
	hp = k.hp
	guard = k.guard
	radius = k.radius
	home = global_position
	_spot = home + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 3.0
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	add_to_group("enemy")
	met = world.adapt._clock
	add_to_group("hook")
	_shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = radius
	c.height = maxf(1.9 if k.mid == 1.0 else 0.0, radius * 2.0)
	_shape.shape = c
	_shape.position.y = c.height / 2
	add_child(_shape)
	_model = load("res://models/%s.glb" % k.model).instantiate()
	add_child(_model)
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D"):
		_parts[String(m.name)] = m
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			var mat := _skin(src)
			m.set_surface_override_material(i, mat)
			_mats.append(mat)
	_build()
	yaw = rotation.y
	_side = 1.0 if randf() < .5 else -1.0
	_orbit = randf() * TAU
	_wait = randf_range(.4, 1.4)
	_next = randf_range(4.0, 7.0)
	_to(_start)

func title() -> String:
	return RANKS[rank] + k.name

func alive() -> bool:
	return state != "dead"

func hookable() -> bool:
	return alive()

func mid() -> float:
	return k.mid

func freeze(s: float) -> void:
	_freeze = s

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func _to(s: String) -> void:
	if state in STRIKING and s not in STRIKING:
		Game.attackers.erase(self)
	if counter and s in ["idle", "chase", "return", "circle", "hurt", "stagger", "dead"]:
		world.adapt.result(counter, _worked)
		counter = ""
		# a second one straight after, once the opening has passed; never after one that Kit has beaten
		_chained = not _chained and s not in ["hurt", "stagger", "dead"] and randf() < world.adapt.AGAIN[world.adapt.tier(self)]
		_cool = .3 if _chained else COOL
	state = s
	t = 0.0
	_hit = false
	if s not in ["tell", "special"]:
		special = ""
	if s == "windup" and counter not in ["", "feint", "late"]:
		_anim("coil")
		return
	_anim({"brace": "brace", "evade": "evade", "leap": "leap", "hold": "feint" if counter == "feint" else "", "idle": "idle", "chase": "walk", "return": "walk", "windup": "windup", "attack": "attack", "recover": "idle", "search": "idle", "hurt": "hurt", "stagger": "stagger", "dead": "", "circle": "idle"}.get(s, ""))

func _exit_tree() -> void:
	Game.attackers.erase(self)

func _physics_process(dt: float) -> void:
	_flash = move_toward(_flash, 0.0, dt * 6.0)
	for m in _mats:
		if m is ShaderMaterial:
			m.set_shader_parameter("flash", _flash)
		else:
			m.emission_energy_multiplier = _flash * .38
	hurt_t += dt
	if _freeze > 0.0:
		_freeze -= dt
		return
	t += dt
	_next -= dt
	_wait -= dt
	_cool -= dt
	_retry -= dt
	_idle_wait = _idle_wait + dt if state not in STRIKING and _line and _waiting() else 0.0
	_tap_t += dt
	if _brace_in > 0.0:
		_brace_in -= dt
		if _brace_in <= 0.0 and _free() and counter == "":
			_begin("light")
	elif _free() and state != "hurt":
		_react()
	_perceive(dt)
	var d := (hero.global_position if called or _line or state in STRIKING else _spot) - global_position
	var flat := Vector3(d.x, 0, d.z)
	var dist := flat.length()
	var awake: bool = (called or _aware) and hero.state != "dead" and global_position.distance_to(home) < leash and absf(d.y) < _sight_up
	_think(dt, d, dist, awake)
	if state != "dead" and global_position.y < -30.0:
		_die()
	rotation.y = yaw
	if state == "idle" and dist > FAR and (Engine.get_physics_frames() + get_index()) % 2:
		_owed = dt        # nobody sees every step of someone this far off
		return
	_move_body(dt + _owed)
	_owed = 0.0

# ---------- the body ----------

## After the brain has moved: clip, feet, weight and the door, in this order.
func _move_body(dt: float) -> void:
	# a blow and every change of speed tilt the whole body, which then swings back
	var flat := Vector3(velocity.x, 0, velocity.z) if state != "dead" else Vector3.ZERO
	var inv := global_basis.inverse()
	var lean := (flat - _flat_was).limit_length(1.2)
	_flat_was = flat
	_kick_v += inv * Vector3(lean.z, 0, -lean.x) * .55
	_kick_v += (-150.0 * _kick - 13.0 * _kick_v) * dt
	_kick = (_kick + _kick_v * dt).limit_length(.6)
	if _sk == null:
		return
	for b in _size_of.size():   # turning bones leaves rounding errors in their size, which would add up
		_sk.set_bone_pose_scale(b, _size_of[b])
	if state != "dead":
		_ap.advance(dt)
		_pose(dt, flat)
	flesh.step(dt)
	flesh.apply()
	_after_flesh(dt)

# ---------- senses ----------

const LOOK := .12           # seconds between two looks
const HEAR := 4.0
const SIGHT := 13.0         # and 20 once it is after Kit
const CONE := .42           # cosine of half the angle it sees while it suspects nothing
const FORGET := 8.0

## Distance, then angle, then the rays: the dear part comes last.
func _perceive(dt: float) -> void:
	_unseen += dt
	_look_in -= dt
	if _look_in > 0.0 or state == "dead":
		return
	_look_in = LOOK if _look_in > -LOOK else randf() * LOOK    # not all in the same tick
	var d := hero.global_position - global_position
	var far := d.length()
	_line = far < (99.0 if called else 20.0 if _aware else SIGHT) and _reaches()
	if called:
		return
	var calm := not _aware
	var seen := _line and (not calm or forward().dot(Vector3(d.x, 0, d.z).normalized()) > CONE)
	if hero.state != "dead" and (seen or far < HEAR):
		_notice += LOOK * (2.0 if far < 6.0 else 1.0)
		if _aware or _notice >= .3:
			if not _aware:
				met = world.adapt._clock
			_aware = true
			_unseen = 0.0
			_spot = hero.global_position
	else:
		_notice = 0.0
		_line = _line and not calm
		if _unseen > FORGET:
			_aware = false

## Nothing solid between it and Kit's chest or head.
func _reaches() -> bool:
	return _sees(hero.global_position + Vector3.UP * .9) or _sees(hero.global_position + Vector3.UP * 1.5)

# ---------- finding the way ----------

## Which way to walk to get to a point this far off: straight if that is free, else along the path round it.
func _way(flat: Vector3, dt: float) -> Vector3:
	var go := flat.normalized()
	var to := global_position + flat
	_stuck = _stuck + dt if Vector2(velocity.x, velocity.z).length() < .4 else 0.0
	_detour -= dt
	_repath -= dt
	if _stuck > .5:
		_detour = 2.5
		_stuck = 0.0
		_repath = 0.0
	if _repath <= 0.0:
		_repath = randf_range(.35, .5)
		_path = PackedVector3Array()
		var knee := Vector3.UP * .4
		if _detour > 0.0 or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + knee, Vector3(to.x, global_position.y, to.z) + knee, 9)).is_empty():
			var map := get_world_3d().navigation_map
			if NavigationServer3D.map_get_iteration_id(map) > 0:
				_path = NavigationServer3D.map_get_path(map, global_position, to, true)
				_step = 1
	while _step < _path.size() and Vector2(_path[_step].x - global_position.x, _path[_step].z - global_position.z).length() < .4:
		_step += 1
	if _step < _path.size():
		go = _path[_step] - global_position
		go.y = 0
		go = go.normalized()
	return go

# ---------- the brain ----------

func _turn_to(d: Vector3, rate: float, dt: float) -> void:
	if Vector2(d.x, d.z).length() > .05:
		yaw += clampf(angle_difference(yaw, atan2(d.x, d.z)), -rate * dt, rate * dt)

func _may_attack() -> bool:
	if _wait > 0.0 or not _line or Game.attackers.size() >= 2 or hero.state in ["dead", "swim"]:
		return false
	return not _waiting() or world.adapt.opening() or _idle_wait > world.adapt.PATIENCE

func _waiting() -> bool:
	return world.adapt.waits(self)

func _pause() -> float:  # pauses between attacks: the more experienced, the shorter and the less regular
	var n: int = world.adapt.tier(self)
	return (1.0 - .07 * n) * randf_range(1.0 - .1 * n, 1.0 + .1 * n)

## May start guarding or hop away. A wind-up can be called off for it, a blow under way cannot.
func _free() -> bool:
	return state in ["chase", "circle", "grounded", "hurt", "windup"]

## Answers a move that Kit is visibly in the middle of.
func _react() -> void:
	var a: Node = world.adapt
	var m: String = a.visible()
	if m == "" or counter or _cool > 0.0 or a.move == _judged:
		return
	if hero.hook_target != self if m == "hook" else hero.global_position.distance_to(global_position) > 4.0:
		return
	_judged = a.move
	if a.answer(self, [m]):
		_begin(m)

func _begin(habit: String) -> void:
	counter = world.adapt.HABITS[habit][1]
	_worked = false
	if _cool < -COOL:
		_chained = false       # long enough since the last: this one is a first again
	_hold = clampf(HOLD * randf_range(1.0 - .1 * world.adapt.tier(self), 1.0 + .15 * world.adapt.tier(self)), .40, .96)
	_aloft = state == "circle"
	if counter == "brace":
		_to("brace")
		world.sound("guard", global_position)
	elif counter == "evade":
		var away := global_position - hero.global_position
		away.y = 0
		away = away.normalized()
		var side := away.cross(Vector3.UP) * _side
		velocity = _hop(away, side)
		_to("evade")
		world.puff(global_position, 8)
		world.sound("roll", global_position)
	else:
		_claim()

## After a brace or a hop: strike back if it is allowed to, else stand open.
func _strike_back() -> void:
	if Game.attackers.size() < 2 and hero.state not in ["dead", "swim"]:
		_claim()
	else:
		_to(_open)

## Starts a special attack if its moment has come.
func _try_special(which: String) -> bool:
	if not specials or not _line or _next > 0.0 or counter or hero.state in ["dead", "swim"] or Game.attackers.size() >= 2:
		return false
	special = which
	_next = randf_range(8.0, 12.0) * _pause()
	Game.attackers[self] = true
	_goal = hero.global_position
	_to("tell")
	_anim({"leap": "coil", "charge": "coil", "spin": "windup"}.get(which, ""))
	world.sound("break", global_position)
	world.warn(self, SPECIAL[which][2], SPECIAL[which][0] + {"leap": .5, "slam": .3, "charge": .8}.get(which, 0.0))
	return true

func special_spot() -> Vector3:  # where the red patch lies
	return _goal if special in ["leap", "slam"] else global_position + forward() * (1.6 if special == "charge" else 0.0)

## A special cannot be parried, only avoided.
func _blast(radius_: float, jumped_over := false) -> void:
	var d := hero.global_position - global_position
	if not _hit and Vector2(d.x, d.z).length() < radius_ and absf(d.y) < 1.8 and not (jumped_over and not hero.is_on_floor()) and _reaches():
		if hero.take_hit(SPECIAL[special][1], global_position, false) == "hit":
			_hit = true

func _claim() -> void:
	if counter == "" and _cool <= 0.0:
		var h: String = world.adapt.answer(self, ["parry", "left", "right", "early"])
		if h:
			_begin(h)  # comes back here with the counter set
			return
	Game.attackers[self] = true
	_to("windup")
	_glint()

func _glint() -> void:
	world.sound("glint_eye", global_position)
	world.sparks(global_position + Vector3.UP * (1.7 if k.mid == 1.0 else .5) + forward() * .3, 4, Color("#fff0a0"))

func _slide(v: Vector3, dt: float) -> void:
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = maxf(velocity.y - 30.0 * dt, -25.0) if not is_on_floor() else 0.0
	# stop at drops and at the water's edge
	if v.length() > .1 and is_on_floor():
		var ahead := global_position + v.normalized() * (radius + .4)
		var q := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * .6, ahead + Vector3.DOWN * 1.2, 1)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty() or world.water_at(ahead) - ahead.y > .6:
			velocity.x = 0
			velocity.z = 0
	move_and_slide()

func _deal() -> void:
	if not _reaches():
		return
	_hit = true
	match hero.take_hit(k.dmg, global_position):
		"parried":
			hp = maxf(1.0, hp)
			velocity = -forward() * 3.5      # thrown back, open
			_to("stagger")
			_freeze = .12
			_flash = 1.0
			_jolt(global_position + Vector3.UP * k.mid, -forward(), 9.0)
		"hit":
			_worked = true
		"missed":
			_hit = false

func _sees(p: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .5, p, 1)).is_empty()

## True if the hit did damage to health.
func take_hit(amount: float, guard_amount: float, from: Vector3, knock: float, heavy: bool) -> bool:
	if not alive():
		return false
	if not _aware and not called:
		met = world.adapt._clock
	_aware = true       # whoever is hit knows from where
	_unseen = 0.0
	_spot = hero.global_position
	var d := from - global_position
	d.y = 0
	var chest := global_position + Vector3.UP * (1.1 if k.mid == 1.0 else .4) + d.normalized() * radius
	var front := rad_to_deg(forward().angle_to(d)) < 60.0
	_taps = 0 if heavy else _taps + 1 if _tap_t < .9 else 1
	_tap_t = 0.0
	if _taps >= 2 and counter == "" and _cool <= 0.0 and _free():
		_taps = -99
		if world.adapt.answer(self, ["light"]):
			_brace_in = .16
	# the guard stays up until the return blow has landed
	if counter == "brace" and (state in ["brace", "windup", "leap"] or state == "attack" and t < .08 + ACTIVE) and (front or _round):
		world.sparks(chest, 10, Color("#c9a06a"))
		world.sound("guard", global_position)
		if heavy:  # a heavy opens any brace
			guard = 0.0
			velocity = -d.normalized() * 2.0
			_to("stagger")
			world.sound("break", global_position)
		elif state == "brace" and Game.attackers.size() < 2:
			_claim()
		return false
	if guard > 0.0 and state not in ["stagger", "recover", "hold", "evade"] and special != "spin" and front:
		hurt_t = 0.0
		_jolt(chest, -d.normalized(), 3.0)
		guard -= guard_amount
		world.sparks(chest, 10, Color("#c9a06a"))
		world.sound("guard", global_position)
		if guard <= 0.0:
			velocity = -d.normalized() * 2.0
			_to("stagger")
			world.sound("break", global_position)
		elif state not in STRIKING:
			_anim("guard_hit")
		return false
	var low := state == "stagger"
	hurt_t = 0.0
	_jolt(chest, -d.normalized(), 9.0 if heavy else 5.5)
	amount *= Game.stat("stagger") if low else 1.0
	hp -= amount
	_flash = 1.0
	world.sparks(chest, 14)
	world.sound("hit", global_position)
	world.number(chest, roundi(amount))
	if hp <= 0.0:
		_die()
		velocity = -d.normalized() * 4.0
		return true
	var push := -d.normalized() * knock * 6.0
	if low:
		velocity = push
		return true
	# only a heavy blow stops a wind-up, and nothing stops a Doorman's slam
	if state in ["tell", "special"] or state in ["windup", "leap", "attack"] and (not heavy or _steady):
		return true
	velocity = push
	_flinch(push)
	return true

## The body gives way where it is hit.
func _jolt(at: Vector3, dir: Vector3, force: float) -> void:
	var l := global_basis.inverse() * dir
	_kick_v += Vector3(l.z, 0, -l.x) * force * .32
	if flesh:
		flesh.punch(at, dir * force)

func _die() -> void:
	_collapse()
	hp = 0.0
	remove_from_group("hook")
	collision_layer = 0
	collision_mask = 1
	_to("dead")
	world.sound("defeat", global_position)
	died.emit(self)

func _fade_away() -> void:
	var stay := 2.6 if flesh else 1.1
	if t > stay:
		var s := maxf(.01, 1.0 - (t - stay) * 2.5)
		_shrink(s)
		if s < .05:
			world.puff(global_position, 10)
			queue_free()

## For models with bones: collects the clips and stops them from running by themselves.
func _rig(scale_: float) -> void:
	_sk = _model.find_children("*", "Skeleton3D")[0]
	_ap = _model.find_children("*", "AnimationPlayer")[0]
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n in _ap.get_animation_list():
		var short := ""
		for part in n.split("|"):
			if short == "" and not part.ends_with("Armature"):
				short = part
		_clips[short] = n
		if short in ["Idle", "Walk", "Run", "Swim"]:
			_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_model.scale = Vector3.ONE * scale_
	for b in _sk.get_bone_count():
		_size_of.append(_sk.get_bone_rest(b).basis.get_scale())
