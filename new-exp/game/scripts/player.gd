class_name Kit
extends CharacterBody3D
## Kit's movement, sword and rewind. Numbers come from docs/systems.md sections 2, 4 and 5.

signal health_changed
signal hurt_taken
signal rewind_changed
signal acted(what: String, dir: Vector3)   # light1-3, heavy, draw, air, roll, parry, hook: what Kit really did, for scripts/adapt.gd

const RUN := 6.5
const LAUNCH := 11.0
const G_UP := 27.5
const G_DOWN := 44.0
const MAX_FALL := 25.0
const COYOTE := .10
const BUFFER := .1334
const SPRINT := 9.0
const FLIP_SPEED := 12.86   # the roll in the air: 4.5 m forward
const FLIP_TIME := .35
const STAMINA := 100.0
const COST := {"light": 8.0, "heavy": 20.0, "roll": 22.0, "flip": 22.0, "parry": 16.0, "hook": 15.0, "push": 15.0}
const SPRINT_COST := 14.0   # a second
const REGAIN := 34.0        # a second, after REST without effort
const REST := .55
const SECOND_WIND := 20.0
const ROLL_TIME := .56
const ROLL_DIST := 4.6
const LEDGE_UP := 2.1
const LEDGE_OUT := .6
const TALL := 1.66
const RADIUS := .28
const SWIM_AT := 1.18       # water this deep lifts Kit off their feet
const FLOAT_CRAWL := .92    # feet-to-surface when swimming along the top
const FLOAT_TREAD := 1.28

# one file for each ability, in scripts/kit/
var ledge: KitLedge = KitLedge.new(self)
var hook: KitHook = KitHook.new(self)
var swim: KitSwim = KitSwim.new(self)
var sword: KitSword = KitSword.new(self)
var rewind: KitRewind = KitRewind.new(self)
var call_: KitCall = KitCall.new(self)
var wall: KitWall = KitWall.new(self)

var world: Node3D          # the arena: water, safe ground, effects
var cam: Node3D
var body: KitBody
var state := "move"        # move flip roll hang climb wallrun hook swim attack parry hurt dead
var t := 0.0               # time in this state
var health := 100.0
var stamina := STAMINA
var tired := 0.0           # flashes the bar when a move was refused
var sprinting := false
var winded := false        # used up to nothing: no effort until SECOND_WIND is back
var yaw := 0.0
var invuln := 0.0
var broth := 3
var charges := 3.0
var target: Node3D         # lock-on
var hook_target: Node3D
var home := Transform3D.IDENTITY

var _shape: CollisionShape3D
var _cap: CapsuleShape3D
var _wedge := 0.0     # how long Kit has hung between two things
var _coyote := 0.0
var _buffer := 9.0
var _jumping := false
var _air_jumps := 0
var _idle_t := 9.0         # time since the last effort
var _head := Vector2.ZERO  # the keys held, and the direction of view when they were pressed
var _head_yaw := 0.0
var _rooted := 0.0         # after a fall Kit stands until the keys are let go, or this long
var _dash_air := true
var _air_hit := true
var _dir := Vector3.ZERO   # direction of the roll or hook hop
var _peak := 0.0
var _land := ""
var _land_t := 0.0
var _air_clip := ""
var _regrab := 0.0
var _want_attack := ""
var _want_t := 9.0
var _parry_t := 9.0        # since the parry was asked for
var _stop := 0.0           # hit-stop
var _hang_air := 0.0
var _drinking := 0.0
var _quiet := 0.0          # time without enemies near, before sheathing
var _safe := Vector3.ZERO  # the last firm footing: where a fall ends
var lost := false           # falling past it (Wild._catch): nothing counts as a footing meanwhile
var _dying := 0.0
var volley: Node            # the enemy whose spines last hit: one volley counts as one attack
var _step_ease := 0.0
var _hit_from := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 4
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(48)
	floor_snap_length = .32
	_cap = CapsuleShape3D.new()
	_shape = CollisionShape3D.new()
	_shape.shape = _cap
	add_child(_shape)
	_height(TALL)
	body = KitBody.new()
	add_child(body)
	body.setup(self)
	hook.ready()
	call_.ready()
	health = Game.stat("max_health")
	_safe = global_position

func _height(h: float) -> void:
	if is_equal_approx(_cap.height, h) and is_equal_approx(_cap.radius, RADIUS):
		return
	_cap.radius = RADIUS
	_cap.height = h
	_shape.position.y = h / 2 if state != "swim" else KitBody.HIP

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

## Where the direction keys point. Looking around does not bend the way: a course is set when the keys change.
func wish() -> Vector3:
	var i := Input.get_vector("left", "right", "back", "fwd")
	if _rooted > 0.0:
		_rooted = _rooted if i.length() >= .1 else 0.0
		return Vector3.ZERO
	var now: float = cam.yaw if cam else 0.0
	if Game.mouse_steers or target or i.length() < .1 or _head == Vector2.ZERO or i.normalized().dot(_head) < .95:
		_head_yaw = now
	_head = i.normalized() if i.length() >= .1 else Vector2.ZERO
	return (Vector3(-sin(_head_yaw), 0, -cos(_head_yaw)) * i.y + Vector3(cos(_head_yaw), 0, -sin(_head_yaw)) * i.x).limit_length()

## Pays for a move. Any strength left is enough to start one; at zero Kit has to breathe first.
func spend(what: String) -> bool:
	if winded or stamina <= 0.0:
		tired = 1.0
		return false
	_tire(COST[what] * Game.stat("effort"))
	return true

func _tire(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	winded = winded or stamina == 0.0
	_idle_t = 0.0

func go(s: String) -> void:
	if state == "attack" or state == "hook":
		hook.end()
	state = s
	t = 0.0
	_height(.9 if s in ["roll", "swim"] else TALL)
	_shape.position.y = KitBody.HIP if s == "swim" else _cap.height / 2

func _physics_process(dt: float) -> void:
	if Game.rewinding:
		rewind.step()
		return
	if state != "dead" and Input.is_action_just_pressed("rewind") and (not get_tree().paused or _dying > 0.0):
		if rewind.start():
			return
	if _dying > 0.0:  # time stands still for a moment after a killing blow
		_dying -= dt
		if _dying <= 0.0:
			get_tree().paused = false
			_die()
		return
	if get_tree().paused:
		return
	_timers(dt)
	if _stop > 0.0:
		_stop -= dt
		body.base.speed = 0.0
		return
	t += dt
	if sword.blow and state == "attack":
		body.base.speed = sword.blow[1]
	match state:
		"move": _move(dt)
		"flip": _flip(dt)
		"roll": _roll(dt)
		"hang": ledge.hang(dt)
		"climb": ledge.climb(dt)
		"hook": hook.step(dt)
		"wallrun": wall.step(dt)
		"swim": swim.step(dt)
		"attack": sword.step(dt)
		"parry": sword.parry(dt)
		"hurt": _hurt(dt)
		"dead": _fall(dt, 0.0)
	body.side = lerpf(body.side, .19 * wall.side if state == "wallrun" else 0.0, 1.0 - exp(-14.0 * dt))
	body.rotation.y = 0.0
	rotation.y = yaw
	if state not in ["swim", "climb", "hang", "hook", "dead"] and depth() > SWIM_AT:
		swim.enter()
	if global_position.y < -40.0:
		_pit()
	rewind.record()

func _timers(dt: float) -> void:
	invuln = maxf(0.0, invuln - dt)
	tired = maxf(0.0, tired - dt * 2.0)
	_rooted = maxf(0.0, _rooted - dt)
	_idle_t += dt
	if _idle_t > REST:
		stamina = minf(STAMINA, stamina + REGAIN * Game.stat("breath") * dt)
		winded = winded and stamina < SECOND_WIND
	_regrab = maxf(0.0, _regrab - dt)
	hook.wait = maxf(0.0, hook.wait - dt)
	call_.step(dt)
	wall.late += dt
	sword.leech_wait = maxf(0.0, sword.leech_wait - dt)
	_buffer += dt
	_want_t += dt
	_parry_t += dt
	_land_t -= dt
	if charges < 3.0:
		charges = minf(3.0, charges + dt / Game.stat("recharge"))
		rewind_changed.emit()
	if Input.is_action_just_pressed("jump"):
		_buffer = 0.0
	if Input.is_action_just_pressed("parry"):
		_parry_t = 0.0
	for a in ["light", "heavy"]:
		if Input.is_action_just_pressed(a):
			_want_attack = a
			_want_t = 0.0
	if Input.is_action_just_pressed("lock") and cam:
		cam.toggle_lock()
	if _drinking > 0.0:
		_drinking -= dt
		if _drinking <= .3 and _drinking + dt > .3:
			var was := health
			health = minf(Game.stat("max_health"), health + Game.stat("broth"))
			world.hud.notice("+%d health" % roundi(health - was), 1.8)
			health_changed.emit()

# ---------- running, jumping and falling ----------

func _move(dt: float) -> void:
	var w := wish()
	var ground := is_on_floor()
	# holding Shift after the roll runs on at full speed until the breath is gone
	if not Input.is_action_pressed("dash") or w.length() < .5 or winded or _drinking > 0.0:
		sprinting = false
	if sprinting and ground:
		_tire(SPRINT_COST * Game.stat("effort") * dt)
	var top := (SPRINT if sprinting else RUN) * Game.stat("speed") * (.45 if _drinking > 0.0 else 1.0)
	if ground:
		_coyote = 0.0
		_air_jumps = 0
		_dash_air = true
		_air_hit = true
		_hang_air = 0.0
		wall.rested()
		if t > .2 and not lost and Engine.get_physics_frames() % 6 == 0 and _firm():
			_safe = global_position
	else:
		_coyote += dt
	_steer(w * top, dt, ground, top)
	if _buffer <= BUFFER and _try_jump(ground):
		pass
	elif _jumping and velocity.y > 0.0 and not Input.is_action_pressed("jump"):
		velocity.y *= .5
		_jumping = false
	if _actions(ground):
		return
	var was := ground
	var vy := velocity.y
	_fall(dt, 0.0)
	if is_on_floor():
		if not was:
			_landed(vy)
	elif was:
		_peak = global_position.y
	_peak = maxf(_peak, global_position.y)
	_free_self(dt)
	if not is_on_floor() and velocity.y <= 0.0 and _regrab <= 0.0 and ledge.find(LEDGE_UP):
		ledge.grab()
		return
	if not is_on_floor() and wall.find():
		wall.start()
		return
	_face(w, dt)
	_animate(w, dt)

## Neither standing nor falling: wedged, say between the sand and a leaning hull. Slide out, and let a jump work.
func _free_self(dt: float) -> void:
	_wedge = _wedge + dt if not is_on_floor() and get_real_velocity().length() < .4 else 0.0
	if _wedge < .12:
		return
	_wedge = 0.0
	var out := Vector3.ZERO
	for i in get_slide_collision_count():
		out += get_slide_collision(i).get_normal() * Vector3(1, 0, 1)
	velocity = (out.normalized() if out.length() > .05 else -forward()) * 4.0 + Vector3.UP
	_coyote = 0.0
	_jumping = false

func _steer(goal: Vector3, dt: float, ground: bool, top: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var rate := top / (.10 if goal.length() > .1 else .08) * (1.0 if ground else .65)
	flat = flat.move_toward(goal, rate * dt)
	velocity.x = flat.x
	velocity.z = flat.z

func _try_jump(ground: bool) -> bool:
	if ground or _coyote <= COYOTE and not _jumping:
		_buffer = 9.0
		velocity.y = LAUNCH
		_jumping = true
		_coyote = 9.0
		floor_snap_length = 0.0
		_peak = global_position.y
		_air_clip = "jump_start"
		body.play(body.pick("jump_start"), .05, 1.0, true)
		world.puff(global_position, 5)
		Game_sound("jump")
		return true
	if not ground and wall.late <= wall.LATE:
		wall.leap()
		return true
	if _air_jumps < int(Game.stat("air_jumps")) and not ground:
		_air_jumps += 1
		_buffer = 9.0
		velocity.y = 9.5
		_jumping = true
		_air_clip = "air_jump"
		body.play(body.pick("air_jump"), .06, 1.0, true)
		world.puff(global_position, 8)
		Game_sound("jump")
		return true
	return false

## Gravity in two halves, so the measured height matches the arithmetic.
func _fall(dt: float, hold: float) -> void:
	if _hang_air > 0.0:
		_hang_air -= dt
		velocity.y = 0.0
		move_and_slide()
		return
	var g := (G_UP if velocity.y > 0.0 else G_DOWN) * (1.0 - hold)
	if not is_on_floor() or velocity.y > 0.0:
		velocity.y = maxf(velocity.y - g * dt / 2, -MAX_FALL)
	else:
		velocity.y = 0.0
	var before := velocity.y
	move_and_slide()
	floor_snap_length = .32 if velocity.y <= 0.0 else 0.0
	if not is_on_floor():
		if velocity.y >= before - .001:
			velocity.y = maxf(velocity.y - g * dt / 2, -MAX_FALL)
	else:
		_jumping = false

func _landed(vy: float) -> void:
	var fell := _peak - global_position.y
	_air_clip = ""
	world.puff(global_position, clampi(int(fell * 3), 4, 16))
	Game_sound("land")
	if fell > 4.0 and wish().length() > .3 or fell > 1.2 and Input.is_action_pressed("roll"):
		_start_roll(wish())  # a long fall turns into a roll when Kit is moving
		return
	_land = "land_hard" if fell > 6.0 else "land_soft"
	_land_t = .45 if fell > 6.0 else .24
	if wish().length() < .1 or fell > 6.0:
		body.play(body.pick(_land), .05, 1.0, true)
	else:
		_land_t = 0.0

func _face(w: Vector3, dt: float) -> void:
	var to := w
	if target and state == "move" and not sprinting:
		to = target.global_position - global_position
		to.y = 0
	if to.length() > .05:
		var goal := atan2(to.x, to.z)
		var turn := angle_difference(yaw, goal)
		yaw += turn * (1.0 - exp(-(18.0 if is_on_floor() else 9.0) * dt))
		var l := clampf(-turn * .30, -.22, .22) * (Vector2(velocity.x, velocity.z).length() / RUN)
		body.lean = lerpf(body.lean, l, 1.0 - exp(-10.0 * dt))
	else:
		body.lean = lerpf(body.lean, 0.0, 1.0 - exp(-10.0 * dt))

func _animate(w: Vector3, dt: float) -> void:
	body.plant = move_toward(body.plant, 1.0 if is_on_floor() else 0.0, dt / .10)
	_look(dt)
	if not is_on_floor():
		body.lean = lerpf(body.lean, 0.0, .1)
		if _air_clip in ["jump_start", "air_jump"] and not body.finished():
			return
		if velocity.y > 3.0:
			_air_clip = "rise"
		elif velocity.y > -5.0 and body.base.name.begins_with("rise"):
			_air_clip = "apex"
		elif velocity.y < -5.0 or _air_clip != "apex" or body.finished():
			_air_clip = "fall"
		# a long fall gets restless; near the ground the legs reach for it and the knees give
		var near: bool = _air_clip == "fall" and velocity.y < -9.0 and test_move(global_transform, velocity * .13)
		body.play(body.pick("land_soft" if near else _air_clip), .12 if near else .16 if _air_clip == "fall" else .09, 0.0 if near else 1.0 + clampf((-velocity.y - 14.0) / 14.0, 0.0, .8))
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	var sp := flat.length()
	if _land_t > 0.0 and w.length() < .1:
		return
	if sp < .4:
		body.play(body.pick("idle"), .14)
	elif target and body.armed and not sprinting:
		var f := flat.normalized().dot(forward())
		var side := flat.normalized().dot(Basis(Vector3.UP, PI / 2) * forward())
		if f > .5:
			body.play("run_s", .10, sp / RUN)
		elif f < -.5:
			body.play("back_s", .12, sp / 4.2)
		else:
			body.play("strafe_l_s" if side > 0.0 else "strafe_r_s", .12, sp / 4.6)
	elif sp > RUN * 1.18:
		body.play(body.pick("sprint"), .16, sp / SPRINT)
	else:
		body.play(body.pick("run"), .14, clampf(sp / RUN, .5, 1.4))
	# put the sword away once it has been quiet for a while
	_quiet = 0.0 if world.enemy_near(global_position, 13.0) else _quiet + dt
	if body.armed and body.upper.name == "" and (_quiet > 5.0 or Input.is_action_just_pressed("sheathe")):
		body.play_upper("sheathe")
	elif Game.owns("sword") and not body.armed and body.upper.name == "" and Input.is_action_just_pressed("sheathe"):
		body.play_upper("draw")

func _look(_dt: float) -> void:
	if target:
		body.look_at_point = target.global_position + Vector3.UP * 1.2
		return
	var near: Node3D = world.interesting(global_position, forward())
	# with nothing near, Kit looks where the player looks, and in a run mostly where the feet go
	var ahead: Vector3 = cam.look().lerp(Vector3(velocity.x, 0, velocity.z) / RUN, clampf(Vector2(velocity.x, velocity.z).length() / RUN, 0.0, .7)) if cam else Vector3.ZERO
	body.look_at_point = near.global_position + Vector3.UP * .8 if near else global_position + Vector3.UP * 1.55 + ahead * 12.0 if cam else Vector3.INF

## Moves that can start from the ground or the air. True if one did.
func _actions(ground: bool) -> bool:
	if _wants_roll(ground):
		return true
	if Input.is_action_just_pressed("hook") and hook.start():
		return true
	if _drinking > 0.0:
		return false
	if _wants_parry(ground):
		return true
	if _want_t < .20:
		return sword.start(ground)
	if Input.is_action_just_pressed("broth") and _drinking <= 0.0:
		var no := "Health is already full" if health >= Game.stat("max_health") else "No broth left: rest at a camp, or win a fight" if broth < 1 else "" if ground else "Land first"
		if no:
			world.hud.notice(no)
		else:
			broth -= 1
			_drinking = Game.stat("drink")
			body.play_upper("drink")
			health_changed.emit()
	if ground and Input.is_action_just_pressed("ring"):
		call_.ring()
	if ground and Input.is_action_just_pressed("use") and world.use(self):
		body.play_upper("use")
	return false

## Q, V or the side button. Pressed a moment too early it still counts.
func _wants_parry(ground: bool) -> bool:
	if _parry_t > .15 or not ground or _drinking > 0.0 or not Game.owns("sword"):
		return false
	_parry_t = 9.0
	if not spend("parry"):
		return false
	go("parry")
	acted.emit("parry", forward())
	if not body.armed:
		body.set_armed(true)
	body.stop_upper()
	body.play("parry", .04, 1.0, true)
	return true

# ---------- rolling ----------

## Shift or C: a roll on the ground, a somersault in the air.
func _wants_roll(ground: bool) -> bool:
	if not (Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("roll")):
		return false
	if ground and spend("roll"):
		_start_roll(wish())
		return true
	if not ground and _dash_air and spend("flip"):
		_start_flip()
		return true
	return false

func _start_flip() -> void:
	var w := wish()
	_dir = w.normalized() if w.length() > .1 else forward()
	yaw = atan2(_dir.x, _dir.z)
	_dash_air = false
	invuln = maxf(invuln, .24)
	_stop_drinking()
	go("flip")
	acted.emit("roll", _dir)
	floor_snap_length = 0.0
	body.play(body.pick("air_jump"), .05, body.length("air_jump") / FLIP_TIME, true)
	world.puff(global_position + Vector3.UP * .3, 8)
	Game_sound("roll")

func _flip(_dt: float) -> void:
	body.lean = 0.0
	body.plant = 0.0
	velocity = _dir * FLIP_SPEED
	move_and_slide()
	if t >= FLIP_TIME - .001:
		velocity = _dir * RUN * Game.stat("speed")
		_coyote = 0.0 if is_on_floor() else 9.0
		_peak = global_position.y
		go("move")
		if not is_on_floor():
			_air_clip = "fall"
	elif _regrab <= 0.0 and is_on_wall() and ledge.find(LEDGE_UP):
		ledge.grab()

func _start_roll(w: Vector3) -> void:
	_dir = w.normalized() if w.length() > .1 else forward()
	yaw = atan2(_dir.x, _dir.z)
	invuln = maxf(invuln, .36)
	_stop_drinking()
	go("roll")
	acted.emit("roll", _dir)
	body.play(body.pick("roll"), .12, 1.0, true)
	Game_sound("roll")

func _roll(dt: float) -> void:
	body.lean = 0.0
	body.plant = 0.0
	# most of the distance is covered while the back is on the ground
	var u := clampf(t / ROLL_TIME, 0.0, 1.0)
	var v := ROLL_DIST / ROLL_TIME * (1.18 - .36 * u)
	var flat := _dir * v
	velocity = Vector3(flat.x, velocity.y, flat.z)
	_fall(dt, 0.0)
	if t < ROLL_TIME:
		if _buffer <= BUFFER and t > .34 and is_on_floor() and _room_above():
			sprinting = Input.is_action_pressed("dash")
			go("move")
			_try_jump(true)
		return
	if not _room_above():  # still under something low: keep rolling
		_start_roll(_dir)
		return
	_peak = global_position.y
	sprinting = Input.is_action_pressed("dash") and wish().length() > .5 and not winded
	go("move")

func _room_above() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .5, global_position + Vector3.UP * (TALL + .02), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _process(_dt: float) -> void:
	if state == "hook" and is_instance_valid(hook_target) and t >= .16:
		hook.draw()

## How far the feet are under water; negative when dry.
func depth() -> float:
	return world.water_at(global_position) - global_position.y

# ---------- being hurt ----------

## Returns "hit", "parried" or "missed".
func take_hit(amount: float, from: Vector3, can_parry := true) -> String:
	if state == "dead" or _dying > 0.0 or Game.rewinding:
		return "missed"
	var d := from - global_position
	d.y = 0
	if can_parry and sword.parrying() and forward().angle_to(d) < 1.6:
		sword.on_parry()
		return "parried"
	if invuln > 0.0:
		return "missed"
	_hit_from = from
	health -= amount * Game.stat("taken")
	invuln = .80
	_stop_drinking()
	hurt_taken.emit()
	health_changed.emit()
	Game_sound("hurt")
	if cam:
		cam.shake(.2)
	if health <= 0.0:
		health = 0.0
		health_changed.emit()
		if not Game.owns("rewind"):
			_die.call_deferred()
			return "hit"
		_dying = 1.5
		get_tree().paused = true
		return "hit"
	if state in ["hang", "climb", "swim"]:
		return "hit"
	hook.end()
	go("hurt")
	yaw = atan2(d.x, d.z)
	velocity = -d.normalized() * 5.0 + Vector3.UP * 2.0
	body.flesh.punch(global_position + Vector3.UP * 1.25 + d.normalized() * .2, -d.normalized() * 7.0)
	body.play(body.pick("hurt"), .03, 1.0, true)
	return "hit"

func _hurt(dt: float) -> void:
	_steer(Vector3.ZERO, dt, is_on_floor(), RUN * .5)
	_fall(dt, 0.0)
	if t >= .30:
		go("move")

func _stop_drinking() -> void:
	if _drinking > .3:  # interrupted before the swallow: the portion is not lost
		broth += 1
		health_changed.emit()
	_drinking = 0.0
	if body.upper.name == "drink":
		body.stop_upper()

func _die() -> void:
	hook.end()
	go("dead")
	body.look_at_point = Vector3.INF
	body.pitch = 0.0
	body.play("die", .08, 1.0, true)
	body.limp(true)
	var from: Vector3 = _hit_from - global_position
	from.y = 0
	body.flesh.punch(global_position + Vector3.UP * 1.3, -from.normalized() * 6.0 + Vector3.UP * 1.5)
	world.kit_died()

## Safe to come back to: level, still, dry, away from any edge, and nobody striking here.
func _firm() -> bool:
	if get_floor_normal().y < .95 or depth() > .3 or Game.attackers.keys().any(func(e): return is_instance_valid(e) and e.global_position.distance_to(global_position) < 5.0):
		return false
	for i in 6:
		var p := global_position + Vector3(.9, 0, 0).rotated(Vector3.UP, i * TAU / 6.0)
		var under := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * .5, p + Vector3.DOWN * .5, 1))
		if under.is_empty() or under.collider.is_in_group("mover"):
			return false
	return true

## The end of a fall: back on the last footing, a little the worse for it. Returns the health it cost.
func _pit() -> float:
	var was := health
	health = minf(health, maxf(1.0, health - 15.0))
	health_changed.emit()
	place(_safe)
	invuln = 1.0
	_rooted = 1.0
	body.play(body.pick("land_hard"), 0.0, 1.0, true)
	return was - health

func place(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_safe = at
	lost = false
	rewind.past.clear()
	_want_t = 9.0
	_parry_t = 9.0
	_buffer = 9.0
	_stop = 0.0
	hook.end()
	body.pitch = 0.0
	_peak = at.y
	wall.rested()
	stamina = STAMINA
	winded = false
	sprinting = false
	body.limp(false)
	go("move")
	reset_physics_interpolation()

func revive(at: Vector3) -> void:
	place(at)
	target = null
	refill()
	invuln = 1.0
	body.play(body.pick("idle"), 0.0, 1.0, true)

func refill() -> void:
	health = Game.stat("max_health")
	broth = 3
	charges = 3.0
	health_changed.emit()
	rewind_changed.emit()

func Game_sound(n: String) -> void:
	world.sound(n, global_position)
