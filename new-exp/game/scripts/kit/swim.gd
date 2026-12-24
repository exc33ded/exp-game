class_name KitSwim
extends KitPart
## Swimming on the surface and below it.

var under := false
var _kick := 0.0  # time left of the kick

func enter() -> void:
	var fast := k.velocity.y < -11.5
	k.world.splash(k.global_position, 26 if fast else 8)
	k.Game_sound("splash")
	k._stop_drinking()
	k.hook.end()
	k.go("swim")
	under = fast
	_kick = 0.0
	k.target = null
	if k.body.armed:
		k.body.set_armed(false)
	k.body.play("dive" if fast else "tread", .12, 1.0, true)

func step(dt: float) -> void:
	var w := k.wish()
	var top: float = k.world.water_at(k.global_position)
	k.body.plant = 0.0
	k.body.lean = lerpf(k.body.lean, 0.0, 1.0 - exp(-8.0 * dt))
	k.body.look_at_point = Vector3.INF
	_kick = maxf(0.0, _kick - dt)
	var speed := 3.1 * Game.stat("speed")
	if Input.is_action_just_pressed("dash") and _kick <= 0.0 and k.spend("push"):
		_kick = .5
		k._dir = k.forward()
		k.body.play("swim_dash", .08, 1.0, true)
		k.Game_sound("dash")
	var v := Vector3.ZERO
	var tilt := 0.0
	if under:
		var look: Vector3 = k.cam.look() if k.cam else k.forward()
		var f: float = Input.get_axis("back", "fwd")
		v = w * speed + Vector3.UP * look.y * f * speed
		if Input.is_action_pressed("jump"):
			v.y = 3.0
		elif Input.is_action_pressed("roll"):
			v.y = -3.0
		elif w.length() < .1:
			v.y = 1.8
		if _kick > 0.0:
			v = (k._dir * 7.5 + Vector3.UP * v.y) * (.4 + _kick)
		if k.global_position.y + k.FLOAT_TREAD > top - .12 and v.y > 0.0 and (k.body.base.name != "dive" or k.body.finished()):
			under = false
			k.world.splash(Vector3(k.global_position.x, top, k.global_position.z), 6)
	else:
		v = w * speed
		if _kick > 0.0:
			v = k._dir * 7.0 * (.4 + _kick)
		var float_at := top - (k.FLOAT_CRAWL if w.length() > .1 or _kick > 0.0 else k.FLOAT_TREAD) + .03 * sin(Time.get_ticks_msec() * .002)
		v.y = clampf((float_at - k.global_position.y) * 7.0, -3.0, 3.0)
		if Input.is_action_just_pressed("roll"):
			under = true
			k._buffer = 9.0
			k.t = 0.0
			k.body.play("dive", .10, 1.0, true)
			k.world.splash(Vector3(k.global_position.x, top, k.global_position.z), 10)
	if under and k.body.base.name == "dive" and not k.body.finished():
		v.y = minf(v.y, -3.4)
		v += k.forward() * .8
	k.velocity = k.velocity.lerp(v, 1.0 - exp(-(5.0 if k.t > .3 else 2.5) * dt))
	k.move_and_slide()
	if w.length() > .1:
		var turn := angle_difference(k.yaw, atan2(w.x, w.z))
		k.yaw += turn * (1.0 - exp(-5.0 * dt))
		k.body.lean = lerpf(k.body.lean, clampf(-turn * .5, -.4, .4), 1.0 - exp(-5.0 * dt))
	var flat := Vector2(k.velocity.x, k.velocity.z).length()
	if under and (flat > .5 or absf(k.velocity.y) > 1.0):
		tilt = -atan2(k.velocity.y, maxf(flat, .6)) * .85
	k.body.pitch = lerpf(k.body.pitch, tilt, 1.0 - exp(-6.0 * dt))
	if k.body.finished() or not k.body.base.name in ["dive", "swim_dash"]:
		var going := w.length() > .1 or under and absf(k.velocity.y) > 1.2
		if not going:
			k.body.play("tread", .30)
		elif under:
			k.body.play("breast", .28, 1.05)
		else:
			k.body.play("crawl", .28, clampf(flat / 3.1, .6, 1.3))
	if fmod(k.t, .5) < dt and flat > 1.0 and not under:
		k.world.splash(Vector3(k.global_position.x, top, k.global_position.z) + k.forward() * .5, 3)
	# out of the water: up a ledge, or by walking up the shore
	if not under and k._regrab <= 0.0 and w.length() > .3 and k.ledge.find(k.LEDGE_UP + .3):
		k.body.pitch = 0.0
		k.ledge.grab()
		k._buffer = 0.0 if Input.is_action_pressed("jump") else 9.0
	elif k._buffer <= k.BUFFER and not under:
		k._buffer = 9.0
		k.body.pitch = 0.0
		k.go("move")
		k.velocity.y = 8.0
		k._jumping = true
		k._coyote = 9.0
		k._air_clip = "jump_start"
		k._peak = k.global_position.y
		k.body.play("jump_start", .08, 1.0, true)
		k.world.splash(k.global_position + Vector3.UP, 8)
	else:
		var ground := _ground_y()
		if top - ground < k.SWIM_AT - .12 and k.global_position.y - ground < .5:
			k.body.pitch = 0.0
			k.global_position.y = maxf(k.global_position.y, ground)
			k._coyote = 0.0
			k._peak = k.global_position.y
			k.go("move")

func _ground_y() -> float:
	var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP * 1.0, k.global_position + Vector3.DOWN * 3.0, 1)
	var h := k.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if h else -99.0
