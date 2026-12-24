class_name Wild
extends World
## A place outside the village: groups of enemies that wait along the way, a checkpoint behind each fight won,
## things to read, and a bell. The place says where its groups are: groups(), far(), wake().

var near := 46.0                            # a group is there from this distance on
var home_yaw := PI
var done: Array = []                        # groups beaten
var _asleep: Array = []                     # not there yet; they come when Kit gets near
var _group := {}                            # enemy: its group
var _told: Array = []                       # what is still to be said
var _told_at := Vector3.ZERO
var _warm := 0.0                            # colours of a memory
var _check := Vector3.ZERO
var _bell_mesh: Node3D
var _bell_t := 9.0
var _gone := false

# ---------- each place answers these ----------

func groups() -> int:
	return 0

## How far Kit is from this group.
func far(_i: int) -> float:
	return INF

## Its enemies: [kind, place, turn in degrees; 180 = looking onward]
func wake(_i: int) -> Array:
	return []

## Where Kit comes back to after this fight.
func behind(_i: int) -> Vector3:
	return _check

func _woke(_e: Enemy, _i: int) -> void:
	pass

# ---------- fights ----------

func _sleepers() -> void:
	for i in groups():
		done.append(false)
		_asleep.append(true)

func _spawn_group(i: int) -> void:
	_asleep[i] = false
	for q: Array in wake(i):
		var p: Vector3 = q[1]
		var e := spawn(q[0], p - Vector3.UP * height(p.x, p.z), false)
		e.yaw = deg_to_rad(q[2])
		_group[e] = i
		_woke(e, i)

func _on_died(e: Enemy) -> void:
	super(e)
	var i: int = _group.get(e, 0)
	_group.erase(e)
	if i not in _group.values():
		done[i] = true
		_check = behind(i)

func _watch() -> void:
	_catch(get_physics_process_delta_time())
	for i in groups():
		var d := far(i)
		if _asleep[i] and not done[i] and d < near:
			_spawn_group(i)
		elif not done[i] and not _asleep[i] and i not in _group.values() and d > near + 8.0:
			_asleep[i] = true       # beaten before the rest: back again next time
	if speech and hero.global_position.distance_to(_told_at) > 9.0:
		speech = []
		_told = []
		_warm = 0.0

## A rest: heals, refills, and those who were beaten get up again once Kit has gone.
func _rest() -> void:
	hero.refill()
	done.fill(false)

func kit_died() -> void:
	await get_tree().create_timer(1.9).timeout
	for e in foes.duplicate():
		e.queue_free()
	foes.clear()
	_group.clear()
	Game.attackers.clear()
	_asleep.fill(true)
	hero.revive(_check)
	hero.yaw = home_yaw
	cam.yaw = home_yaw - PI
	cam.snap()

# ---------- falls ----------

const FALL := 5.0            # so far below the last footing it is a fall, not a drop
const GRASP := .8            # time to take it back with R once Kit is on the way down

var _lost := 0.0
var _falls := 0

## Is what lies below here a place Kit may drop to? The wrecks have some that are not.
func _meant(_p: Vector3) -> bool:
	return true

## A fall ends on the last firm footing. First there is time to rewind it, in the air or lying on the ground.
func _catch(dt: float) -> void:
	var h := hero
	var air := not h.is_on_floor()
	var under := h._safe.y - h.global_position.y
	h.lost = h._dying <= 0.0 and h.state not in ["dead", "hook", "hang", "climb", "wallrun", "swim"] and under > (1.5 if air else FALL) and not _meant(h.global_position)
	_lost = _lost + dt if h.lost else 0.0
	if _lost < GRASP or air and under < 10.0:
		return
	_lost = 0.0
	_falls += 1
	var cost := h._pit()
	_face_on()
	_blink()
	sound("grab", h.global_position, .8)
	hud.notice("Fell: back to the last safe footing" + (", -%d health" % roundi(cost) if cost >= 1.0 else "") + (". Broth or a rest gives it back" if _falls <= 3 else ""), 4.0)

func fall_prompt() -> String:
	return "R   Hold: take the fall back" if _lost > .05 and hero.rewind.ready_now() else ""

## Kit and the view turn to where the way goes on.
func _face_on() -> void:
	var to: Vector3 = hero.call_.next()
	if to == Vector3.INF:
		return
	hero.yaw = atan2(to.x - hero.global_position.x, to.z - hero.global_position.z)
	cam.yaw = wrapf(hero.yaw + PI, -PI, PI)
	cam.pitch = -.08
	cam.snap()

## The dark of a blink, clearing at once.
func _blink() -> void:
	if quiet:
		return
	var l := CanvasLayer.new()
	l.layer = 40
	var c := ColorRect.new()
	c.color = Color(.03, .13, .14, 1)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_child(c)
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(c, "color:a", 0.0, .45).set_delay(.08)
	tw.tween_callback(l.queue_free)

# ---------- things to read ----------

func _tell(lines: Array, memory := false) -> void:
	_told = lines.duplicate()
	_told_at = hero.global_position
	_warm = 1.0 if memory else 0.0
	speech = _told.pop_front()

func _go_on() -> void:
	if _told.is_empty():
		speech = []
		_warm = 0.0
	else:
		speech = _told.pop_front()

func _by(p: Vector3, r := 1.9) -> bool:
	return hero.global_position.distance_to(p) < r

# ---------- look ----------

func _process(dt: float) -> void:
	if quiet:
		return
	_draw_trail()
	_bell_t += dt
	_bell_mesh.rotation.z = .5 * sin(_bell_t * 9.0) * exp(-_bell_t * 1.6)
	var now := _env.adjustment_saturation
	_env.adjustment_saturation = .45 if Game.rewinding else move_toward(now, lerpf(1.08, 1.3, _warm), dt)
	_env.ambient_light_color = _env.ambient_light_color.lerp(Color("#9fd2cc").lerp(Color("#ffc98a"), _warm), 1.0 - exp(-dt * 2.0))

## A post with a bell on it; returns the bell.
func _bell_post(at: Vector3) -> Node3D:
	_solid(at + Vector3.UP, Vector3(.2, 2.4, .2), null, 8)
	if quiet:
		return null
	var pm := _prop("post")
	pm.position = at
	add_child(pm)
	var b := _prop("bell")
	b.position = at + Vector3(.6, 1.98, 0)
	b.scale = Vector3.ONE * 1.25
	add_child(b)
	return b

## A ship from the free pack, for the distance.
func _wreck(at: Vector3, turn: Vector3, k: float) -> void:
	var m: Node3D = load("res://models/ship.glb").instantiate()
	m.position = at
	m.scale = Vector3.ONE * k
	m.rotation_degrees = turn
	add_child(m)
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in g.mesh.get_surface_count():
			var mat: BaseMaterial3D = g.mesh.surface_get_material(i).duplicate()
			mat.albedo_color = mat.albedo_color * Color("#9fb3ab")
			mat.roughness = .95
			g.set_surface_override_material(i, mat)
