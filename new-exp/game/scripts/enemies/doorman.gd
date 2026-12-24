extends Walker
## Doorman: a shark behind a ship's cabin door. Specials: a charge, and a spin against whoever is behind it.

const SHOVE := {"windup": ["Punch", 0.0, .19, .40], "attack": ["Punch", .19, .75, .50], "feint": ["Punch", .05, .26, .16]}  # the door is in the left hand

# snout, back of the head, cheeks and crown, in the space of the head bone
const FACE := [Vector3(0, .0016, -.0045), Vector3(0, .0016, .0017), Vector3(.0018, .001, -.002), Vector3(-.0018, .001, -.002), Vector3(0, .0053, 0)]

var _door: Node3D
var _clear := 0.0           # how far the door is held off to keep the face behind it
var _door_to := Transform3D.IDENTITY

func _init() -> void:
	_size = 1.36
	_turn = 215.0
	_far_special = "charge"
	_steady = true

func _build() -> void:
	super()
	for m: MeshInstance3D in _parts.values():
		if m.name.contains("Sword"):
			m.visible = false  # both hands belong to the door
	_door = _make_door()
	add_child(_door)

func _piece(n: String) -> Array:
	return SHOVE[n] if n in SHOVE else super(n)

## Whoever repeats a move finds the door set firmly again.
func _begin(habit: String) -> void:
	guard = k.guard
	super(habit)

func _hop(away: Vector3, _side_way: Vector3) -> Vector3:
	return away * 10.0

func _cornered() -> bool:
	if _behind <= .35:
		return false
	_next = minf(_next, 0.0)  # always has an answer to someone at its back
	if not _try_special("spin"):
		return false
	_behind = 0.0
	return true

func _struck() -> void:
	world.puff(global_position + forward() * 1.4, 12)
	world.sound("slam", global_position)

func _launch() -> void:
	if special == "charge":
		_ap.play(_clips.Run, .1)
		_ap.speed_scale = 1.8

func _special(dt: float, flat: Vector3, dist: float) -> void:
	if special == "charge":
		_slide(_dive * 10.0, dt)
		if dist < 1.5 and forward().angle_to(flat) < 1.2:
			_blast(1.6)
		if t > .15 and Vector2(velocity.x, velocity.z).length() < 4.0 and is_on_wall():
			world.sound("slam", global_position)
			world.puff(global_position + _dive * .8, 16)
			_kick_v.x -= 4.0
			_to("stagger")
		elif t > .85 or t > .15 and Vector2(velocity.x, velocity.z).length() < 1.0:
			_to("recover")
	else:
		yaw += TAU / .40 * dt
		_slide(Vector3.ZERO, dt)
		if t > .06:
			_blast(SPECIAL.spin[2])
		if t >= .40:
			_to("recover")

func _after_flesh(dt: float) -> void:
	super(dt)
	if _door:
		_hold_door(dt)

func _collapse() -> void:
	super()
	var d := global_position - hero.global_position
	d.y = 0
	world.drop(_door, d.normalized() * 2.5)
	_door = null

## The door has its own weight: it chases the place the state asks for, and the left arm follows the door.
func _hold_door(dt: float) -> void:
	var at := Vector3(.10, .98, .72)
	var turn := Vector3(.06, 0, 0)
	match state:
		"windup":
			at = Vector3(.30, 1.12, .34)
			turn = Vector3(-.30, .55, .12)
		"attack":
			at = Vector3(.0, .92, 1.15) if t < .22 else Vector3(.1, .86, .85)
			turn = Vector3(.50, -.15, 0) if t < .22 else Vector3(.35, 0, 0)
		"brace":
			at = Vector3(0, .92, .70)
		"tell":
			at = Vector3(.0, 1.0, .50) if special == "charge" else Vector3(.62, 1.05, .10)
			turn = Vector3(-.22 + .05 * sin(t * 40.0), 0, 0) if special == "charge" else Vector3(0, 1.3, 0)
		"special":
			at = Vector3(0, .98, .80) if special == "charge" else Vector3(.95, 1.0, .25)
			turn = Vector3(.16, 0, 0) if special == "charge" else Vector3(0, 1.45, 0)
		"recover", "evade":  # hangs at the side: this is the opening
			at = Vector3(.66, .90, .12)
			turn = Vector3(.10, 1.15, .10)
		"stagger":
			at = Vector3(.72, .84, -.05)
			turn = Vector3(.35 + .1 * sin(t * 9.0), 1.35, .30)
	var fast := 26.0 if state in ["attack", "special"] else 11.0
	var k_ := 1.0 - exp(-fast * dt)
	at += Vector3(0, .02 * sin(Time.get_ticks_msec() * .004), 0) + Vector3(_kick.z, 0, -_kick.x) * -.25
	_door_to = Transform3D(Basis(_door_to.basis.get_rotation_quaternion().slerp(Basis.from_euler(turn).get_rotation_quaternion(), k_)), _door_to.origin.lerp(at, k_))
	_door.transform = _door_to
	var into := _door.global_transform.affine_inverse() * _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("Head"))
	var need := 0.0
	for q: Vector3 in FACE:
		var f := into * q
		if absf(f.x) < .60 and absf(f.y) < .95:
			need = maxf(need, f.z + .10)
	_clear = maxf(need, lerpf(_clear, need, 1.0 - exp(-6.0 * dt)))
	_door.translate_object_local(Vector3(0, 0, _clear))
	var arm := func(s: String, spot: Vector3) -> void:
		KitBody.bend(_sk, _sk.find_bone("UpperArm." + s), _sk.find_bone("LowerArm." + s), _sk.find_bone("Middle1." + s), _sk.global_transform.affine_inverse() * (_door.global_transform * spot))
	arm.call("L", Vector3(.28, .12, -.36))
	if state not in ["recover", "stagger", "evade"] and special != "spin":
		arm.call("R", Vector3(-.32, -.10, -.36))

## A ship's cabin door, held by its bearer's left arm.
func _make_door() -> Node3D:
	var d := Node3D.new()
	var put := func(size: Vector3, at: Vector3, col: Color, metal := 0.0) -> void:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		m.mesh = b
		m.position = at
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = .8 - .45 * metal
		mat.metallic = metal
		mat.emission_enabled = true
		mat.emission = Color(1, .85, .7)
		mat.emission_energy_multiplier = 0.0
		m.material_override = mat
		_mats.append(mat)
		d.add_child(m)
	var oak := Color("#7a4f2a")
	var dark := Color("#563519")
	var iron := Color("#59626a")
	put.call(Vector3(1.02, 1.72, .07), Vector3.ZERO, oak)
	for i in 4:  # gaps between the planks
		put.call(Vector3(.018, 1.70, .076), Vector3(-.31 + .205 * i, 0, 0), dark)
	for y: float in [-.62, .62]:
		put.call(Vector3(1.05, .14, .11), Vector3(0, y, 0), dark)
		put.call(Vector3(.62, .07, .125), Vector3(-.20, y, 0), iron, 1.0)
	for x: float in [-.51, .51]:
		put.call(Vector3(.05, 1.74, .10), Vector3(x, 0, 0), iron, 1.0)
	put.call(Vector3(.24, .15, .10), Vector3(0, .28, .01), Color("#e0922e"))   # the cabin number
	put.call(Vector3(.09, .09, .20), Vector3(.38, -.08, .02), Color("#e0922e"))  # the knob
	return d
