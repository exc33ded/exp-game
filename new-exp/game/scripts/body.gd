class_name KitBody
extends Node3D
## Bone control. Samples Kit's clips, blends them, then corrects the result against the real world:
## feet settle on slopes and steps, the head follows a target. Faces +Z.

const LEDGE := Vector2(1.63, .29)  # height and distance of the edge the hanging clip was made for (art/clips.py)
const HIP := .874
# joints that carry weight: bone, parent, softness, radius (scripts/flesh.gd)
const JOINTS := [["pelvis", -1, 0.0, .11], ["thigh_l", 0, 0.0, .08], ["thigh_r", 0, 0.0, .08], ["spine_03", 0, .22, .12],
	["upperarm_l", 3, .3, .07], ["upperarm_r", 3, .3, .07], ["head", 3, .5, .10], ["lowerarm_l", 4, .8, .05], ["hand_l", 7, 1.0, .05],
	["lowerarm_r", 5, .8, .05], ["hand_r", 9, 1.0, .05], ["calf_l", 1, 0.0, .06], ["foot_l", 11, 0.0, .06], ["calf_r", 2, 0.0, .06], ["foot_r", 13, 0.0, .06]]
const BRACE := [0, 1, 2, 3, 4, 5]
const FOLD := [[1, 12, .5], [2, 14, .5], [4, 8, .4], [5, 10, .4], [6, 0, .8], [6, 4, .8], [6, 5, .8], [11, 13, .35], [3, 11, .6], [3, 13, .6]]
const GAITS := ["run", "run_s", "sprint", "sprint_s", "back_s", "strafe_l_s", "strafe_r_s"]  # steps at the same share of the clip
const UPPER_ROOT := "spine_01"
# when the hand owns the sword instead of the scabbard: clip -> [time, true if in the hand after it]
const SWORD := {"draw": [.33, true], "sheathe": [.64, false], "draw_cut": [.18, true]}

# the blade in the rest pose, from art/kit_frames.json
const BLADE := [Vector3(-0.3905, 0.9025, 0.2921), Vector3(-0.1951, 1.1233, 0.5841)]

var sk: Skeleton3D
var clips := {}      # name -> {anim, rot: track per bone, pos: hip track}
var base := {"name": "", "t": 0.0, "speed": 1.0}
var upper := {"name": "", "t": 0.0, "speed": 1.0}
var armed := false   # the sword is in the hand
var plant := 1.0     # how strongly feet follow the ground
var look_at_point := Vector3.INF
var pitch := 0.0     # swimming: tilt of the whole body around the hips
var lean := 0.0
var side := 0.0      # the drawn body moved sideways, towards a wall it runs along
var sink := 0.0      # offset of the drawn body from the physics body, used to ease small steps
var out_rot: Array[Quaternion] = []
var out_hip := Vector3.ZERO
var events: Array = []

# A new clip takes over at once; the difference to the old motion, with its speed, dies away on its own.
# So an arm that swings when the clip changes swings on ("inertialization").
var _swap := 0.0                 # > 0: a new clip has started, take the difference; seconds until it is gone
var _calm := 50.0                # how fast it dies away
var _off: Array[Vector3] = []    # per bone, axis times angle; the last entry is the hip's place
var _off_v: Array[Vector3] = []
var _was_rot: Array[Quaternion] = []   # the picture before out_rot
var _was_hip := Vector3.ZERO
var tip := 0.0                   # chest forward when speeding up, back when braking
var _pace := Vector3.ZERO
var _upper_w := 0.0
var _is_upper: Array[bool] = []
var _rest: Array[Quaternion] = []
var _hip := -1
var _look := Vector2.ZERO
var _foot := {"l": 0.0, "r": 0.0}
var _drop := 0.0
var _b := {}
var _mesh := {}
var _owner: CollisionObject3D
var flesh: Flesh

func setup(who: CollisionObject3D) -> void:
	_owner = who
	var scene: Node3D = load("res://models/kit.glb").instantiate()
	add_child(scene)
	sk = scene.find_children("*", "Skeleton3D")[0]
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer")[0]
	for b in sk.get_bone_count():
		_b[sk.get_bone_name(b)] = b
		_rest.append(sk.get_bone_rest(b).basis.get_rotation_quaternion())
		var p := b
		while p >= 0 and sk.get_bone_name(p) != UPPER_ROOT:
			p = sk.get_bone_parent(p)
		_is_upper.append(p >= 0)
	_hip = _b["pelvis"]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		var c := {"anim": a, "rot": PackedInt32Array(), "pos": -1, "loop": a.loop_mode != Animation.LOOP_NONE}
		c.rot.resize(sk.get_bone_count())
		c.rot.fill(-1)
		for t in a.get_track_count():
			var bone: int = _b.get(String(a.track_get_path(t).get_concatenated_subnames()), -1)
			if bone < 0:
				continue
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				c.rot[bone] = t
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and bone == _hip:
				c.pos = t
		clips[n.trim_suffix("-loop")] = c
	ap.queue_free()
	out_rot = _rest.duplicate()
	out_hip = sk.get_bone_rest(_hip).origin
	_still()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		_mesh[String(m.name)] = m
		for s in m.mesh.get_surface_count():
			var src: Material = m.mesh.surface_get_material(s)
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var kind := src.resource_name.trim_prefix("K_")
			mat.roughness = {"skin": .55, "eye": .12, "hair": .6, "metal": .32, "leather": .55, "cloth": .92}.get(kind, .8)
			mat.metallic = .7 if kind == "metal" else 0.0
			mat.rim_enabled = kind in ["skin", "cloth", "hair"]
			mat.rim = .25
			mat.rim_tint = .7
			if kind == "skin":
				mat.albedo_color = Color(1.35, 1.3, 1.28)
			m.set_surface_override_material(s, mat)
	_mesh.flask.visible = false
	flesh = Flesh.new(sk, JOINTS, BRACE, FOLD)
	play("idle", 0.0)
	_show_sword()

func has_clip(n: String) -> bool:
	return n in clips

func length(n: String) -> float:
	return clips[n].anim.length

## Full-body clip. Asking for the clip that already plays only changes its speed, unless restart is set.
func play(n: String, fade := .10, speed := 1.0, restart := false, at := 0.0) -> void:
	if n == base.name and not restart:
		base.speed = speed
		return
	assert(n in clips, "no clip " + n)
	if n in GAITS and base.name in GAITS:
		at = base.t / length(base.name) * length(n)  # the same foot stays in front
	_swap = maxf(fade, .0001)
	base = {"name": n, "t": at, "speed": speed}

## Arms and back only, over whatever the legs are doing.
func play_upper(n: String, speed := 1.0) -> void:
	upper = {"name": n, "t": 0.0, "speed": speed}

func stop_upper() -> void:
	upper.name = ""

## Slow motion while the game itself stands: dt is real time. The soft joints only live in game time, so they follow the clip.
func crawl(dt: float) -> void:
	flesh.reset()
	advance(dt * .15)
	pose(0.0)

func finished() -> bool:
	return not clips[base.name].loop and base.t >= clips[base.name].anim.length

func suffix() -> String:
	return "_s" if armed else ""

## Clip that matches the sword's state, when the art has both.
func pick(n: String) -> String:
	return n + "_s" if armed and n + "_s" in clips else n

func advance(dt: float) -> void:
	for l: Dictionary in [base, upper]:
		if l.name == "":
			continue
		var before: float = l.t
		l.t += dt * l.speed
		var c: Dictionary = clips[l.name]
		if c.loop:
			l.t = fposmod(l.t, c.anim.length)
		if l.name in SWORD and before < SWORD[l.name][0] and l.t >= SWORD[l.name][0]:
			armed = SWORD[l.name][1]
			_show_sword()
			events.append("sword")
	_mesh.flask.visible = upper.name == "drink" and upper.t > .27 and upper.t < 1.0
	if upper.name != "" and upper.t >= clips[upper.name].anim.length:
		upper.name = ""
	_upper_w = move_toward(_upper_w, 1.0 if upper.name != "" else 0.0, dt / .12)
	var c: Dictionary = clips[base.name]
	var u: Dictionary = clips.get(upper.name, {})
	if not u.is_empty():
		_last_upper = u
		_last_upper_t = upper.t
	var n := out_rot.size()
	var last := out_rot.duplicate()
	var last_hip := out_hip
	var new := _swap > 0.0
	var before_t := maxf(0.0, base.t - dt * base.speed)
	if new:
		_calm = 3.4 / _swap
		_swap = 0.0
	for b in n:
		var q := _sample(c, b, base.t)
		if _is_upper[b] and _upper_w > 0.0 and not _last_upper.is_empty():
			q = q.slerp(_sample(_last_upper, b, _last_upper_t), _upper_w)
		if new:
			_off[b] = _angles(last[b] * q.inverse())
			_off_v[b] = ((_angles(last[b] * _was_rot[b].inverse()) - _angles(_sample(c, b, base.t) * _sample(c, b, before_t).inverse())) / maxf(dt, .001)).limit_length(12.0) if _calm < 200.0 else Vector3.ZERO
		_settle(b, dt)
		var a := _off[b].length()
		out_rot[b] = Quaternion(_off[b] / a, a) * q if a > .0005 else q
	var hip := _hip_at(c, base.t)
	if new:
		_off[n] = last_hip - hip
		_off_v[n] = ((last_hip - _was_hip - hip + _hip_at(c, before_t)) / maxf(dt, .001)).limit_length(3.0) if _calm < 200.0 else Vector3.ZERO
	_settle(n, dt)
	out_hip = hip + _off[n]
	_was_rot = last
	_was_hip = last_hip

## Critically damped: gone as fast as possible without swinging past, whatever the frame rate.
func _settle(i: int, dt: float) -> void:
	if _off[i] == Vector3.ZERO and _off_v[i] == Vector3.ZERO:
		return
	var j := _off_v[i] + _off[i] * _calm
	var e := exp(-_calm * dt)
	_off[i] = (_off[i] + j * dt) * e
	_off_v[i] = (_off_v[i] - j * _calm * dt) * e
	if _off[i].length_squared() < 1e-8 and _off_v[i].length_squared() < 1e-5:
		_off[i] = Vector3.ZERO
		_off_v[i] = Vector3.ZERO

static func _angles(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var s := Vector3(q.x, q.y, q.z)
	var l := s.length()
	return s / l * 2.0 * atan2(l, q.w) if l > 1e-6 else Vector3.ZERO

func _still() -> void:  # no difference left to die away
	_off.resize(out_rot.size() + 1)
	_off.fill(Vector3.ZERO)
	_off_v.resize(out_rot.size() + 1)
	_off_v.fill(Vector3.ZERO)
	_was_rot = out_rot.duplicate()
	_was_hip = out_hip
	_swap = 0.0

var _last_upper := {}
var _last_upper_t := 0.0

func _sample(c: Dictionary, b: int, t: float) -> Quaternion:
	return c.anim.rotation_track_interpolate(c.rot[b], t) if c.rot[b] >= 0 else _rest[b]

func _hip_at(c: Dictionary, t: float) -> Vector3:
	return c.anim.position_track_interpolate(c.pos, t) if c.pos >= 0 else sk.get_bone_rest(_hip).origin

func _show_sword() -> void:
	_mesh.sword_hand.visible = armed
	_mesh.sword_hip.visible = not armed and Game.owns("sword")

func set_armed(on: bool) -> void:
	armed = on
	_show_sword()

## Limp from now on, or in control again.
func limp(on: bool) -> void:
	flesh.grip = 0.0 if on else 1.0
	if not on:
		flesh.reset()

func hook_on_belt(on: bool) -> void:
	_mesh.hook_hip.visible = on

func hand(side: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_b["middle_01_" + side]).origin

func blade() -> Array:
	var b: int = _b.hand_r
	var m := sk.global_transform * sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()
	return [m * BLADE[0], m * BLADE[1]]

func bone_at(n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_b[n]).origin

## Everything needed to show this exact pose again (for the rewind).
func capture() -> Dictionary:
	return {"rot": out_rot.duplicate(), "hip": out_hip, "armed": armed, "pitch": pitch, "lean": lean, "side": side, "base": base.duplicate(), "plant": plant}

func restore(p: Dictionary) -> void:
	out_rot = p.rot.duplicate()
	out_hip = p.hip
	pitch = p.pitch
	lean = p.lean
	side = p.side
	plant = p.plant
	base = p.base.duplicate()
	flesh.reset()
	upper.name = ""
	_upper_w = 0.0
	_still()
	if armed != p.armed:
		set_armed(p.armed)

func _process(dt: float) -> void:
	if sk == null:
		return
	if not Game.rewinding and not get_tree().paused:
		advance(dt)
	pose(dt)

func pose(dt: float) -> void:
	for b in out_rot.size():
		sk.set_bone_pose_rotation(b, out_rot[b])
		sk.set_bone_pose_scale(b, Vector3.ONE)  # set_bone_global_pose leaves rounding errors that would add up
	sk.set_bone_pose_position(_hip, out_hip)
	var turn := Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, lean)
	var pivot := Vector3(0, HIP if pitch != 0.0 else 0.0, 0)
	transform = Transform3D(turn, pivot - turn * pivot + Vector3(side, sink, 0))
	var live: bool = not Game.rewinding and not get_tree().paused
	if live:  # the chest goes first into a run and comes last out of it
		var speed: Vector3 = _owner.get("velocity")
		_pace = _pace.lerp(speed, 1.0 - exp(-7.0 * dt))
		tip = lerpf(tip, clampf((_owner.global_basis.inverse() * (speed - _pace)).z * .045, -.20, .20) * plant, 1.0 - exp(-14.0 * dt))
	if flesh.grip > 0.0:
		if absf(tip) > .002:
			_turn(_b[UPPER_ROOT], Basis(Vector3.RIGHT, tip))
		_look_live(dt)
	if live:
		# hands that hold something follow the clip exactly; a sword blow only loses a little of its snap
		var st: String = _owner.get("state") if _owner.get("state") else ""
		flesh.exact = move_toward(flesh.exact, 1.0 if st in ["hang", "climb", "hook", "swim"] or upper.name != "" else .55 if st in ["attack", "parry"] else 0.0, dt / .08)
		flesh.frame = _owner.get_global_transform_interpolated() * (_owner.global_transform.affine_inverse() * sk.global_transform)
		flesh.step(dt)
	if not Game.rewinding:
		flesh.apply()
	if flesh.grip <= 0.0:
		return
	if plant > 0.0 or _drop != 0.0:
		_feet_live(dt)

func _look_live(dt: float) -> void:
	var want := Vector2.ZERO
	if look_at_point != Vector3.INF:
		var d := global_basis.inverse() * (look_at_point - bone_at("head"))
		var yaw := atan2(d.x, d.z)
		if absf(yaw) < 2.0:
			want = Vector2(clampf(yaw, -1.0, 1.0), clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -.5, .5))
	_look = _look.lerp(want, 1.0 - exp(-8.0 * dt))
	if _look.length() < .004:
		return
	for part: Array in [["neck_01", .4], ["head", .6]]:
		_turn(_b[part[0]], Basis(Vector3.UP, _look.x * part[1]) * Basis(Vector3.RIGHT, _look.y * part[1]))

## Turn a bone in body space, keeping its position.
func _turn(b: int, r: Basis) -> void:
	var to_sk := (sk.global_basis.inverse() * global_basis).orthonormalized()
	var g := sk.get_bone_global_pose(b)
	g.basis = to_sk * r * to_sk.inverse() * g.basis
	sk.set_bone_global_pose(b, g)

func _feet_live(dt: float) -> void:
	var space := get_world_3d().direct_space_state if not get_tree().paused else null
	var up := sk.global_basis.inverse() * Vector3.UP
	var normal := {}
	var root := global_position.y - sink
	for s: String in ["l", "r"]:
		var want := 0.0
		normal[s] = Vector3.UP
		if space and plant > 0.0:
			var a := bone_at("foot_" + s).lerp(bone_at("ball_" + s), .5)
			var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, root + .55, a.z), Vector3(a.x, root - .45, a.z), 1)
			q.exclude = [_owner.get_rid()]
			var hit := space.intersect_ray(q)
			if hit and hit.normal.y > .6:
				want = clampf(hit.position.y - root, -.35, .45) * plant
				normal[s] = hit.normal
		elif space == null:
			want = _foot[s]
		_foot[s] = lerpf(_foot[s], want, 1.0 - exp(-22.0 * dt))
	_drop = minf(0.0, minf(_foot.l, _foot.r))
	if absf(_foot.l) + absf(_foot.r) < .002:
		_drop = 0.0
		return
	var goal := {}
	for s: String in ["l", "r"]:
		goal[s] = sk.get_bone_global_pose(_b["foot_" + s]).origin + up * _foot[s]
	var h := sk.get_bone_global_pose(_hip)
	h.origin += up * _drop
	sk.set_bone_global_pose(_hip, h)
	for s: String in ["l", "r"]:
		var foot: Basis = sk.get_bone_global_pose(_b["foot_" + s]).basis
		reach("thigh_" + s, "calf_" + s, "foot_" + s, goal[s])
		var n: Vector3 = (sk.global_basis.inverse() * normal[s]).normalized()
		var lift: float = bone_at("ball_" + s).y - root - _foot[s]
		var g := sk.get_bone_global_pose(_b["foot_" + s])
		g.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(up, n), clampf(1.0 - lift / .12, 0.0, 1.0) * plant)) * foot
		sk.set_bone_global_pose(_b["foot_" + s], g)

## Two-bone solve in skeleton space; the joint keeps bending the way the clip bends it.
func reach(root: String, mid: String, tip: String, goal: Vector3) -> void:
	bend(sk, _b[root], _b[mid], _b[tip], goal)

static func bend(sk: Skeleton3D, root: int, mid: int, tip: int, goal: Vector3) -> void:
	var a := sk.get_bone_global_pose(root)
	var b := sk.get_bone_global_pose(mid)
	var c := sk.get_bone_global_pose(tip).origin
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c)
	var v := goal - a.origin
	var d := clampf(v.length(), absf(l1 - l2) + (l1 + l2) * .02, (l1 + l2) * .9995)
	var x := v.normalized()
	var old := (c - a.origin).normalized()
	var pole := Basis(Quaternion(old, x)) * (b.origin - a.origin)
	pole = (pole - x * pole.dot(x))
	if pole.length() < (l1 + l2) * .0005:
		return
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a.origin + x * l1 * ca + pole.normalized() * l1 * sqrt(1.0 - ca * ca)
	var q1 := Basis(Quaternion((b.origin - a.origin).normalized(), (knee - a.origin).normalized()))
	sk.set_bone_global_pose(root, Transform3D(q1 * a.basis, a.origin))
	var shin := q1 * (c - b.origin)
	sk.set_bone_global_pose(mid, Transform3D(Basis(Quaternion(shin.normalized(), (a.origin + x * d - knee).normalized())) * q1 * b.basis, knee))

## Path of the body while climbing: the same curve the clip was solved against (art/clips.py climb_root).
static func climb_root(p: float) -> Vector2:
	return Vector2(LEDGE.x * smoothstep(0.0, .72, p), .62 * smoothstep(.42, 1.0, p))
