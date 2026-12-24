extends Enemy
## Kiteray: a manta ray that circles overhead and dives. Special: drops on the spot with a wave along the ground.

const DIVE := 16.0
const SIZE := .30
const WING := [["Root", -1, 0.0, .2], ["TopFlipper.L", 0, .4, .1], ["TopFlipper.R", 0, .4, .1], ["Head", 0, .3, .2], ["MidFlipper.L", 1, .7, .1], ["BottomFlipper.L", 4, 1.2, .1],
	["MidFlipper.R", 2, .7, .1], ["BottomFlipper.R", 6, 1.2, .1], ["Spine2", 0, .8, .1], ["Spine3", 8, 1.1, .1], ["Spine4", 9, 1.5, .1], ["Tail", 10, 2.0, .08]]

var _fold := 0.0            # 0 wings open, 1 folded

func _init() -> void:
	_start = "circle"
	_open = "grounded"
	_sight_up = 12.0
	_round = true

func _build() -> void:
	collision_mask = 1
	_shape.position.y = 0.0
	_rig(SIZE)
	flesh = Flesh.new(_sk, WING, [0, 1, 2, 3], [])

func _anim(_n: String) -> void:
	_ap.play(_clips.Swim, .2)

func _pose(_dt: float, _flat: Vector3) -> void:
	_flap()

func _hop(away: Vector3, _side_way: Vector3) -> Vector3:
	return away * 14.0

func _flinch(push: Vector3) -> void:
	velocity = push
	if state == "circle":
		velocity += Vector3.DOWN * 4.0
		_to("grounded")
	elif state != "grounded":
		_to("hurt")

func _shrink(s: float) -> void:
	_model.scale = Vector3.ONE * SIZE * s

func _think(dt: float, d: Vector3, dist: float, awake: bool) -> void:
	var fold := 0.0
	var tilt := 0.0
	match state:
		"circle":
			_orbit += dt * .75 * _side
			var c := hero.global_position if awake else home
			var goal := c + Vector3(cos(_orbit) * 5.5, 4.0 + .3 * sin(t * 1.7), sin(_orbit) * 5.5)
			velocity = velocity.lerp((goal - global_position).limit_length(1.0) * (k.speed if dist < 9.0 else 9.5), 1.0 - exp(-3.0 * dt))
			move_and_slide()
			_turn_to(velocity, 3.0, dt)
			if t > .8 and awake and dist < 7.0 and _try_special("slam"):
				return
			if t > .8 and awake and dist < k.reach and _may_attack() and _sees(hero.global_position + Vector3.UP):
				_claim()
		"windup":
			velocity = velocity.lerp(Vector3.UP * .8 if counter in ["", "feint", "lead"] else Vector3.UP * 3.2 - forward() * (3.5 if counter == "brace" else 0.0), 1.0 - exp(-6.0 * dt))  # from the ground it has to climb first
			move_and_slide()
			var to: Vector3 = (hero.global_position if counter != "lead" else world.adapt.dodge_spot(self, 3.6)) + Vector3.UP * .5
			_turn_to(d if counter != "lead" else to - global_position, 7.0, dt)
			fold = smoothstep(0.0, .5, t) if counter != "brace" else 1.0
			tilt = -.75 * smoothstep(.05, .4, t) + 1.3 * smoothstep(k.windup - .16, k.windup, t)  # rears up, then tips over
			# leads a runner by most of the time the dive takes; a change of course after the wing-fold beats it
			to += Vector3(hero.velocity.x, 0, hero.velocity.z).limit_length(9.0) * to.distance_to(global_position) / DIVE * .85
			if t < k.windup - .08:
				_dive = (to - global_position).normalized()
			if t >= k.windup:
				_to("hold" if counter == "feint" else "attack")
				world.sound("swing_big", global_position)
		"tell":  # climbs over Kit's head and hangs there
			if t < SPECIAL.slam[0] * .7:
				_goal = hero.global_position
			velocity = velocity.lerp(((_goal + Vector3.UP * 5.5 - global_position) * 5.0).limit_length(13.0), 1.0 - exp(-9.0 * dt))
			move_and_slide()
			_turn_to(d, 5.0, dt)
			tilt = -.5
			if t >= SPECIAL.slam[0]:
				_to("special")
				world.sound("swing_big", global_position)
		"special":
			fold = 1.0
			tilt = 1.35
			velocity = Vector3(0, -21.0, 0)
			move_and_slide()
			if is_on_floor() or t > .8:
				_blast(SPECIAL.slam[2], true)
				world.ring(global_position, SPECIAL.slam[2])
				world.puff(global_position, 18)
				world.sound("slam", global_position)
				_to("grounded")
				t = -.6  # lies there longer than after a dive
		"hold":  # drops, catches itself with open wings, rears up again
			velocity = velocity.lerp(_dive * 10.0 if t < .14 else Vector3.UP * 3.5, 1.0 - exp(-14.0 * dt))
			move_and_slide()
			_turn_to(d, 7.0, dt)
			fold = 1.0 if t < .12 else smoothstep(.30, .55, t)
			tilt = .6 if t < .12 else -.9
			if t < _hold - .25:
				_dive = (hero.global_position + Vector3.UP * .5 - global_position).normalized()
			elif t - dt < _hold - .25:
				_glint()
			if t >= _hold:
				_to("attack")
				world.sound("swing_big", global_position)
		"brace":  # shuts like a shell
			velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * dt)) if _aloft else Vector3(velocity.x * .85, velocity.y - 25.0 * dt, velocity.z * .85)
			move_and_slide()
			_turn_to(d, 4.0, dt)
			fold = 1.6
			tilt = -.5
			if hero.state == "hook" and hero.hook_target == self:
				t = minf(t, .2)
			if t > 1.0:
				_to("grounded")
		"evade":  # flutters off backwards
			velocity = Vector3(velocity.x * (1.0 if t < .20 else .60), 5.0, velocity.z * (1.0 if t < .20 else .60))
			move_and_slide()
			_turn_to(d, 7.0, dt)
			tilt = -.6
			if t > .38:
				_strike_back()
		"attack":
			fold = 1.0
			tilt = atan2(-_dive.y, Vector2(_dive.x, _dive.z).length())
			velocity = _dive * DIVE
			move_and_slide()
			if not _hit and global_position.distance_to(hero.global_position + Vector3.UP * .8) < 1.15:
				_deal()
			if state == "attack" and (get_slide_collision_count() > 0 or t > 1.3):
				world.puff(global_position, 10)
				world.sound("land", global_position)
				_to("grounded")
		"grounded", "stagger", "hurt":
			velocity = Vector3(velocity.x * .85, velocity.y - 25.0 * dt, velocity.z * .85)
			move_and_slide()
			tilt = .1 * sin(t * 20.0)
			fold = .35 + .2 * sin(t * 14.0)
			if t > (.5 if state == "hurt" else 1.5):
				_wait = randf_range(1.5, 3.0) * _pause()
				_to("circle")
		"dead":
			velocity = Vector3(velocity.x * .95, velocity.y - 25.0 * dt, velocity.z * .95)
			move_and_slide()
			fold = .8
			tilt = PI * smoothstep(0.0, .5, t)
			_fade_away()
	_fold = lerpf(_fold, minf(fold, 1.2), 1.0 - exp(-12.0 * dt))
	_model.rotation.x = lerp_angle(_model.rotation.x, tilt, 1.0 - exp(-10.0 * dt))
	_model.position.y = lerpf(_model.position.y, -.55 if is_on_floor() and state in ["grounded", "stagger", "hurt", "brace"] else 0.0, 1.0 - exp(-10.0 * dt))  # lies on the sand

## Wings: open and beating, or folded for the dive.
func _flap() -> void:
	for s: String in ["L", "R"]:
		var b := _sk.find_bone("TopFlipper." + s)
		var g := _sk.get_bone_global_pose(b)
		var out := (_sk.global_basis.inverse() * _model.global_basis).orthonormalized()
		g.basis = out * Basis(Vector3.BACK, _fold * (.7 if s == "L" else -.7)) * out.inverse() * g.basis
		_sk.set_bone_global_pose(b, g)
