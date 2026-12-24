extends Enemy
## Bilge Urchin: sits, swells and spits three spines. Special: throws all of them out at once.

var _aim: MeshInstance3D
var _drawn := Vector3.ONE

func _init() -> void:
	_round = true

func _build() -> void:
	_model.position.y = .42
	_parts.spine.visible = false
	_aim = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(.025, .025, 1)
	_aim.mesh = b
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.albedo_color = Color(1, .35, .25, .7)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim.material_override = am
	_aim.visible = false
	add_child(_aim)

func _skin(src: BaseMaterial3D) -> Material:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/creature.gdshader")
	mat.set_shader_parameter("tint", Color.WHITE)
	mat.set_shader_parameter("painted", true)
	mat.set_shader_parameter("rough", src.roughness)
	return mat

func _to(s: String) -> void:
	super(s)
	_aim.visible = false

func _free() -> bool:
	return super() or state == "idle" or state == "recover" and t > .9

func _hop(away: Vector3, side: Vector3) -> Vector3:
	return away * 6.0 + side * 8.0

func _think(dt: float, d: Vector3, _dist: float, awake: bool) -> void:
	var see := d + Vector3.UP * .6
	var swell := 1.0
	var tip := 0.0       # leaning back (-) or thrown forward (+)
	var spikes := 1.0
	match state:
		"idle", "recover", "hurt":
			_turn_to(d, 2.4, dt)
			if state != "idle" and t > (k.recover if state == "recover" else .4):
				_to("idle")
			_behind = _behind + dt if awake and d.length() < 3.2 else 0.0
			if state == "idle" and _behind > .5 and _try_special("burst"):
				_behind = 0.0
				return
			if state == "idle" and awake and d.length() < k.reach and d.length() > 1.0 and _may_attack() and _sees(hero.global_position + Vector3.UP):
				_claim()
			swell = 1.0 + .03 * sin(t * 4.0)
			if state == "hurt":
				swell = 1.0 - .25 * sin(clampf(t / .4, 0, 1) * PI)
		"windup":
			_turn_to(d, 2.4 if t < .65 else 0.0, dt)
			swell = 1.0 + .38 * smoothstep(0.0, .8, t) + .03 * sin(t * 50.0)
			tip = -.55 * smoothstep(.1, .8, t)
			if counter == "brace":
				spikes = 1.35
			if t < .65:
				_dive = see.normalized() if counter != "lead" else (world.adapt.dodge_spot(self, 4.0) + Vector3.UP * .6 - global_position).normalized()
			_show_aim(see)
			if t >= k.windup:
				_to("hold" if counter == "feint" else "attack")
				world.sound("spit", global_position)
		"tell":  # shivers and pulls its spines in
			swell = .78 + .05 * sin(t * 60.0)
			spikes = .55
			if t >= SPECIAL.burst[0]:
				_to("special")
				world.sound("spit", global_position)
				world.ring(global_position, SPECIAL.burst[2])
		"special":  # and throws them out as far as they go
			swell = 1.25
			spikes = 2.9 if t < .26 else 1.4
			if t > .08 and t < .22:
				_blast(SPECIAL.burst[2])
			if t > .45:
				_to("recover")
		"hold":  # a cough with nothing in it, then it fills up again
			_turn_to(d, 2.4 if t < _hold - .25 else 0.0, dt)
			swell = lerpf(.80, 1.42, smoothstep(.12, .5, t)) + .03 * sin(t * 50.0)
			tip = .35 if t < .12 else -.6 * smoothstep(.12, .5, t)
			if t < _hold - .25:
				_dive = see.normalized()
			elif t - dt < _hold - .25:
				_glint()
			_show_aim(see)
			if t >= _hold:
				_to("attack")
				world.sound("spit", global_position)
		"brace":
			_turn_to(d, 1.2, dt)
			swell = .92 + .02 * sin(t * 70.0)
			spikes = 1.35
			if hero.state == "hook" and hero.hook_target == self:
				t = minf(t, .2)
			if t > 1.0:
				_to("recover")
		"evade":  # rolls away like a ball
			_slide(Vector3(velocity.x, 0, velocity.z) * (1.0 if t < .20 else .85), dt)
			var over := Vector3.UP.cross(velocity)
			if over.length() > .5:
				_model.global_rotate(over.normalized(), over.length() / .42 * dt * .8)
			if t > .38:
				_strike_back()
		"attack":
			swell = 1.38 - .5 * smoothstep(0.0, .12, t)
			tip = .45 - .5 * fmod(t, .09) / .09 if t < .27 else 0.0  # a kick for every spine
			for i in 3:
				var at := i * .09
				if t - dt <= at and t > at:  # the first tick has t - dt == 0, so "<" would swallow the first spine
					world.shoot(self, global_position + Vector3.UP * .45 + _dive * .5, _dive * 12.0, k.dmg / 3.0)
			if t > .35:
				_to("recover")
		"stagger":
			swell = .85
			if t > 1.5:
				_to("idle")
		"dead":
			swell = maxf(.05, 1.0 - t * 1.6)
			_fade_away()
	if state != "evade":
		_model.rotation = Vector3(lerp_angle(_model.rotation.x, tip, 1.0 - exp(-25.0 * dt)), lerp_angle(_model.rotation.y, 0.0, .3), lerp_angle(_model.rotation.z, 0.0, .3))
	_parts.spines.scale = _parts.spines.scale.lerp(Vector3.ONE * spikes, 1.0 - exp(-25.0 * dt))
	_drawn = _drawn.lerp(Vector3(swell, 2.0 - swell if state != "dead" else swell * .4, swell), 1.0 - exp(-20.0 * dt))
	_model.scale = _drawn

func _show_aim(see: Vector3) -> void:
	var l := minf(see.length(), 14.0)
	_aim.scale = Vector3(1, 1, l)
	_aim.global_transform = Transform3D(Basis.looking_at(_dive).scaled_local(Vector3(1, 1, l)), global_position + Vector3.UP * .45 + _dive * l / 2)
	if not _aim.visible:
		_aim.visible = true
		_aim.reset_physics_interpolation()
