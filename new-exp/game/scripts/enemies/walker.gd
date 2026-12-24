class_name Walker
extends Enemy
## An enemy on two legs with bones: walks up, circles, strikes, and stands on its own feet.
## Extend it for a new one: a size, a special, and clips if they differ.

# clip pieces of the walking kinds: [clip, from, to, seconds]
const PIECES := {
	"windup": ["Sword", 0.0, .235, .34], "attack": ["Sword", .235, .83, .50], "feint": ["Sword", .10, .30, .16], "coil": ["Duck", 0.0, .26, .30],
	"brace": ["Duck", 0.0, .33, .16], "evade": ["Jump", .10, .33, .20], "leap": ["Jump", .12, .33, .16], "hurt": ["HitReact", 0.0, .58, .36],
	"stagger": ["Duck", .15, 1.25, 1.5], "guard_hit": ["HitReact", 0.0, .40, .22], "chop": ["Sword", .05, .52, .56], "lift": ["Sword", .02, .20, .5],
}
# joints with weight (scripts/flesh.gd)
const JOINTS := [["Body", -1, 0.0, .13], ["UpperLeg.L", 0, 0.0, .09], ["UpperLeg.R", 0, 0.0, .09], ["Torso", 0, .35, .16], ["UpperArm.L", 3, .45, .10], ["UpperArm.R", 3, .45, .10],
	["Head", 3, .9, .16], ["LowerArm.L", 4, 1.0, .08], ["Middle1.L", 7, 1.5, .08], ["LowerArm.R", 5, 1.0, .08], ["Middle1.R", 9, 1.5, .08],
	["LowerLeg.L", 1, 0.0, .07], ["LowerLeg.L_end", 11, 0.0, .08], ["LowerLeg.R", 2, 0.0, .07], ["LowerLeg.R_end", 13, 0.0, .08]]
const FOLD := [[1, 12, .5], [2, 14, .5], [4, 8, .4], [5, 10, .4], [6, 0, .8], [6, 4, .8], [6, 5, .8], [11, 13, .4], [8, 0, .6], [10, 0, .6]]

var _size := 1.27
var _turn := 330.0          # degrees a second
var _far_special := ""      # used against someone 3.4 to 7.5 m away
var _feet := {}
var _hips := 0.0            # smoothed height of the hips; 0 = not standing yet
var _own_feet := 0.0        # 0 the clip moves the feet, 1 they stand where they were put down and step

# ---------- each walker answers these ----------

func _launch() -> void:  # the special begins
	pass

func _special(_dt: float, _flat: Vector3, _dist: float) -> void:  # every tick of it
	pass

func _cornered() -> bool:  # true if it does something about someone at its back
	return false

func _struck() -> void:  # the end of an ordinary blow
	pass

func _piece(n: String) -> Array:
	return PIECES[n]

# ---------- shared ----------

func _build() -> void:
	_rig(_size)
	flesh = Flesh.new(_sk, JOINTS, [0, 1, 2, 3, 4, 5], FOLD)
	for s: String in ["L", "R"]:
		_feet[s] = {"at": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO, "u": 1.0, "side": _size * (.168 if s == "L" else -.168)}

func _anim(n: String) -> void:
	if _ap == null or n == "":
		return
	if n in ["idle", "walk"]:
		var clip: String = _clips["Idle" if n == "idle" else "Walk"]
		if _ap.current_animation != clip:
			_ap.play(clip, .18)
		_ap.speed_scale = 1.0
		return
	var c: Array = _piece(n)
	_ap.speed_scale = 1.0
	_ap.stop(true)
	_ap.play_section(_clips[c[0]], c[1], c[2], .06, (c[2] - c[1]) / c[3])

func _think(dt: float, d: Vector3, dist: float, awake: bool) -> void:
	var flat := Vector3(d.x, 0, d.z)
	var turn := deg_to_rad(_turn)
	match state:
		"idle":
			_slide(Vector3.ZERO, dt)
			if awake and dist < 13.0:
				_to("chase")
		"chase":
			if not awake or dist > 20.0 and not called:
				_to("return")
				return
			if not called and not _line and _unseen > .3 and dist < 1.2:
				_to("search")
				return
			var way := _way(flat, dt) if not _line or _detour > 0.0 or dist > 4.2 else flat.normalized()
			_turn_to(flat if _line and _path.is_empty() else way, turn, dt)
			_behind = _behind + dt if dist < 2.8 and forward().angle_to(flat) > 1.3 else maxf(0.0, _behind - dt)
			if _cornered():
				return
			if dist > 3.4 and dist < 7.5 and forward().angle_to(flat) < .5 and _wait < .8 and _try_special(_far_special):
				return
			if dist > 2.0 and dist < 7.0 and _retry <= 0.0 and _cool <= 0.0 and counter == "" and world.adapt.opening() and _waiting() and _may_attack():
				_retry = 1.5
				if randf() < world.adapt.trust.get("lunge", 1.0):  # Kit has rolled away from the other one: after them
					_begin("far")
					return
			var near: float = k.reach * .85
			var v := Vector3.ZERO
			var strafing := false
			if not _line:  # no use keeping a distance to a wall
				v = way * k.speed * (1.6 if dist > 7.0 else 1.0)
			elif dist < 9.0 and _waiting() and not (world.adapt.opening() or _idle_wait > world.adapt.PATIENCE):  # stands where Kit will dodge to
				var post: Vector3 = world.adapt.post(self) - global_position
				post.y = 0
				v = (_way(post, dt) if post.length() > 2.0 else post.normalized()) * k.speed * minf(1.0, post.length()) if post.length() > .4 else Vector3.ZERO
				strafing = true
			elif _wait > 0.0 or Game.attackers.size() >= 2:  # keep a distance and circle until it is this one's turn
				if dist > 4.2:
					v = way * k.speed
				elif dist < 2.9:
					v = -flat.normalized() * k.speed * .55
				else:
					v = flat.normalized().cross(Vector3.UP) * _side * k.speed * .45
					strafing = true
				if is_on_wall():
					_side = -_side
			elif dist > near:
				v = way * k.speed * (1.6 if dist > 7.0 else 1.0)
				if dist > 3.0 and dist < 6.0 and _retry <= 0.0 and forward().angle_to(flat) < .5 and _may_attack():
					_retry = 1.5
					if counter == "" and _cool <= 0.0 and world.adapt.answer(self, ["far"]):
						_begin("far")
						return
			elif forward().angle_to(flat) < .5 and _may_attack():
				_claim()
				return
			var real := Vector2(velocity.x, velocity.z).length()
			if real > .5 and not strafing and v.dot(forward()) > 0.0:
				var run: bool = real > 2.4
				if _ap.current_animation != _clips["Run" if run else "Walk"]:
					_ap.play(_clips["Run" if run else "Walk"], .2)
				_ap.speed_scale = clampf(real / (3.3 if run else 1.5), .6, 1.7)
			else:
				_anim("idle")
			_slide(v, dt)
		"search":  # looks to both sides where it lost Kit, then gives up
			_slide(Vector3.ZERO, dt)
			yaw += cos(t * 2.1) * 1.9 * dt
			if _line and awake or _unseen < .2:
				_to("chase")
			elif t > 3.0:
				_aware = false
				_to("return")
		"windup":
			if t < k.windup * .8:
				_goal = hero.global_position if counter != "lead" else world.adapt.dodge_spot(self, 2.6)
			_turn_to(_goal - global_position if counter == "lead" else flat, turn * (.8 if t < k.windup * .8 else 0.0), dt)
			_slide(Vector3.ZERO, dt)
			if t >= k.windup:
				_to("attack" if counter == "" else "hold" if counter in ["feint", "late"] else "leap")
				world.sound("swing_big", global_position)
		"tell":
			var w: float = SPECIAL[special][0]
			if t < w * .75:
				_goal = global_position + flat.limit_length(7.5)
				_turn_to(flat, turn, dt)
			_slide(Vector3.ZERO, dt)
			if t >= w:
				_dive = forward()
				_to("special")
				world.sound("swing_big", global_position)
				_launch()
		"special":
			_special(dt, flat, dist)
		"hold":
			if t < _hold - .25:
				_goal = hero.global_position
				_turn_to(flat, turn * .8, dt)
			elif t - dt < _hold - .25:
				_glint()
			_slide(Vector3.ZERO, dt)
			if t >= _hold:
				_to("attack" if counter == "feint" else "leap")
				world.sound("swing_big", global_position)
		"leap":
			var go := _goal - global_position
			go.y = 0
			_turn_to(go, 9.0, dt)
			_slide(go.normalized() * (11.0 if go.length() > k.reach * .6 else 0.0), dt)
			if t > .35 or t > .10 and go.length() < k.reach * .6 + .2:
				_to("attack")
		"brace":
			_turn_to(flat, turn * .5, dt)
			_slide(Vector3.ZERO, dt)
			if hero.state == "hook" and hero.hook_target == self:
				t = minf(t, .2)  # wait for the arrival
			if t > 1.0:
				_to("recover")
		"evade":
			_turn_to(flat, 9.0, dt)
			_slide(Vector3(velocity.x, 0, velocity.z) * (1.0 if t < .20 else .80), dt)
			if t > .38:
				_strike_back()
		"attack":
			_slide(forward() * (3.2 if t < .14 else 0.0), dt)
			if t > .08 and t < .08 + ACTIVE and not _hit:
				if dist < k.reach + .28 and (forward().angle_to(flat) < 1.05 or dist < .6) and absf(hero.global_position.y - global_position.y) < 1.4:
					_deal()
			if t - dt < .12 and t >= .12:
				_struck()
			if t > .40:
				_to("recover")
		"recover":
			_slide(Vector3.ZERO, dt)
			if t >= k.recover:
				_wait = randf_range(.5, 1.6) * _pause()
				_side = -_side
				_to("chase")
		"hurt":
			_slide(Vector3(velocity.x, 0, velocity.z) * .88, dt)
			if t > .32:
				_wait = maxf(_wait, .25)
				_to("chase")
		"stagger":
			_slide(Vector3(velocity.x, 0, velocity.z) * .88, dt)
			if t > 1.5:
				guard = k.guard
				_to("chase")
		"return":
			var h := home - global_position
			h.y = 0
			var back := _way(h, dt)
			_turn_to(back, turn, dt)
			_slide(back * k.speed, dt)
			if h.length() < .6:
				_to("idle")
			elif awake and dist < 11.0 and t > 1.0:
				_to("chase")
		"dead":
			_slide(Vector3(velocity.x, 0, velocity.z) * .9, dt)
			_fade_away()

func _pose(dt: float, flat: Vector3) -> void:
	_model.rotation = Vector3(_kick.x, 0, _kick.z)
	_walk_feet(dt, flat)
	flesh.grip = move_toward(flesh.grip, .45 if state == "stagger" else 1.0, dt * 1.8)

func _after_flesh(_dt: float) -> void:
	if state != "dead":
		return
	for s: String in _feet:  # these bones do not hang on the shins
		var f := _sk.find_bone("Foot." + s)
		var g := _sk.get_bone_global_pose(f)
		g.origin = _sk.get_bone_global_pose(_sk.find_bone("LowerLeg.%s_end" % s)).origin
		_sk.set_bone_global_pose(f, g)

## Walking straight ahead the clip leads the feet. In every other case (sidestep, turn, stop, blow) a foot stays
## on its spot and takes a step when the body has left it behind.
func _walk_feet(dt: float, flat: Vector3) -> void:
	var sp := flat.length()
	var clip_leads: bool = state in ["chase", "return"] and sp > .5 and flat.dot(forward()) > sp * .85 or not is_on_floor() or state in ["leap", "evade", "special"]
	_own_feet = move_toward(_own_feet, 0.0 if clip_leads else 1.0, dt / .12)
	for s: String in _feet:
		var f: Dictionary = _feet[s]
		var other: Dictionary = _feet["R" if s == "L" else "L"]
		var b := _sk.find_bone("Foot." + s)
		var g := _sk.get_bone_global_pose(b)
		var now := _sk.global_transform * g.origin
		if _own_feet == 0.0 or f.at.distance_to(now) > 1.5:
			f.at = now
			f.u = 1.0
			if now.y < global_position.y + .02:  # the clip would push it into the sand
				_foot_to(s, Vector3(now.x, global_position.y + .02, now.z))
			continue
		var stance := (.10 if s == "L" else -.10) * (1.0 if state in ["windup", "attack", "tell", "brace", "recover"] else .4)
		var home_ := global_position + global_basis * Vector3(f.side * 1.25, 0, stance) + flat * .16
		var wide := .15 + sp * .05
		if f.u >= 1.0 and other.u > .75 and Vector2(home_.x - f.at.x, home_.z - f.at.z).length() > wide:
			f.u = 0.0
			f.from = f.at
		if f.u < 1.0:
			f.u = minf(1.0, f.u + dt / clampf(.26 - sp * .03, .13, .26))
			f.to = home_ + flat * .05
			f.at = f.from.lerp(f.to, smoothstep(0.0, 1.0, f.u))
			f.at.y += sin(f.u * PI) * (.10 + sp * .015)
			if f.u >= 1.0:
				_kick_v += Vector3(.25, 0, .35 if s == "L" else -.35)  # the weight lands on it
		f.at = now + (f.at - now).limit_length(.75)  # a leg is only so long
		var goal: Vector3 = now.lerp(f.at, _own_feet)
		if f.u >= 1.0:
			goal.y = lerpf(now.y, global_position.y + .02, _own_feet)
		_foot_to(s, goal)
	if not is_on_floor():
		_model.position.y = move_toward(_model.position.y, 0.0, dt)
		_hips = 0.0
		return
	# the hips glide at the height at which the lower foot carries them
	var low := 9.0
	for s: String in _feet:
		low = minf(low, (_sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("Foot." + s)).origin).y - global_position.y - .027)
	var hips := (_sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("Body")).origin).y - global_position.y
	_hips = lerpf(_hips, hips - low, 1.0 - exp(-(7.0 if clip_leads else 16.0) * dt)) if _hips > 0.0 else hips
	_model.position.y = clampf(_model.position.y + _hips - hips, -.5, .1)

## Bends the leg so that the foot gets to `goal`, or as near as the leg reaches.
func _foot_to(s: String, goal: Vector3) -> void:
	var b := _sk.find_bone("Foot." + s)
	var shin := _sk.find_bone("LowerLeg.%s_end" % s)
	var g := _sk.get_bone_global_pose(b)
	var gap := _sk.get_bone_global_pose(shin).origin - g.origin
	KitBody.bend(_sk, _sk.find_bone("UpperLeg." + s), _sk.find_bone("LowerLeg." + s), shin, _sk.global_transform.affine_inverse() * goal + gap)
	g.origin = _sk.get_bone_global_pose(shin).origin - gap
	_sk.set_bone_global_pose(b, g)

## Nothing holds the bones any more.
func _collapse() -> void:
	flesh.grip = 0.0
	var d := global_position - hero.global_position
	d.y = 0
	for i in 2:
		flesh.punch(global_position + Vector3.UP * (.7 + .6 * i), d.normalized() * 5.5 + Vector3.UP * 1.6)

func _shrink(_s: float) -> void:
	_model.position.y -= .02  # sinks into the sand
