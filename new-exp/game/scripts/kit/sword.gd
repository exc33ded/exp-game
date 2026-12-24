class_name KitSword
extends KitPart
## Sword blows and the parry. All numbers of a blow stand in ATTACKS.

# clip, speed, damage, guard damage, total, hit starts, step, hit-stop, reach, half angle, knock
const ATTACKS := {
	"light1": ["light1", 1.15, 10, 5, .40, .12, .6, .04, 2.1, 75, .4],
	"light2": ["light2", 1.15, 10, 5, .40, .12, .5, .04, 2.1, 80, .4],
	"light3": ["light3", 1.09, 16, 10, .55, .18, .8, .07, 2.3, 55, 1.5],
	"heavy": ["heavy", 1.0, 28, 30, 1.00, .45, .9, .10, 2.4, 95, 1.2],
	"air": ["air_attack", 1.0, 14, 5, .45, .10, 0, .04, 2.2, 80, .4],
	"draw": ["draw_cut", 1.25, 10, 5, .45, .22, .5, .04, 2.1, 85, .4],
}

var blow := []  # the row of ATTACKS under way
var id := ""
var _combo := 0
var _struck := {}
var leech_wait := 0.0

const PARRY_GAIN := 30.0    # stamina for a parry that meets its blow: more than it cost

func start(ground: bool) -> bool:
	var kind := k._want_attack
	k._want_t = 9.0
	if not Game.owns("sword"):
		return false
	if not ground:
		if not k._air_hit or kind != "light":
			return false
		if not k.spend("light"):
			return false
		k._air_hit = false
		k._hang_air = .15
		if not k.body.armed:
			k.body.set_armed(true)
		_swing("air")
		return true
	if not k.spend("heavy" if kind == "heavy" and k.body.armed else "light"):
		return false
	if not k.body.armed:
		_combo = 1
		_swing("draw")
	elif kind == "heavy":
		_combo = 0
		_swing("heavy")
	else:
		_combo = _combo % 3 + 1 if k.state == "attack" else 1
		_swing("light%d" % _combo)
	return true

func _swing(which: String) -> void:
	k._stop_drinking()
	k.body.stop_upper()
	blow = ATTACKS[which]
	id = which
	_struck = {}
	k.go("attack")
	var foe: Node3D = k.target if k.target else k.world.nearest_enemy(k.global_position, k.forward(), 4.0)
	var w := k.wish()
	if foe:
		var d := foe.global_position - k.global_position
		k.yaw = atan2(d.x, d.z)
	elif w.length() > .1:
		k.yaw = atan2(w.x, w.z)
	k._dir = k.forward() * (blow[6] if foe == null or foe.global_position.distance_to(k.global_position) > 1.5 else 0.0)
	k.body.lean = 0.0
	k.body.play(blow[0], .05, blow[1], true)
	k.acted.emit(which, k.forward())
	k._quiet = 0.0

func step(dt: float) -> void:
	var hit_at: float = blow[5]
	var total: float = blow[4]
	var ground := k.is_on_floor()
	k.body.plant = move_toward(k.body.plant, 1.0 if ground else 0.0, dt / .1)
	if id == "air":
		k._steer(k.wish() * k.RUN * .6, dt, false, k.RUN)
		k._fall(dt, 0.0)
	else:
		var step := k._dir / hit_at if k.t < hit_at + .03 else Vector3.ZERO
		k.velocity = Vector3(step.x, k.velocity.y, step.z)
		k._fall(dt, 0.0)
	if k.t >= hit_at and k.t < hit_at + .12:
		if k.t - dt < hit_at:
			k.Game_sound("swing" if id != "heavy" else "swing_big")
		_strike()
	var can_leave := k.t < hit_at or k.t > hit_at + .12
	if can_leave and (k._wants_roll(ground) or k._wants_parry(ground)):
		return
	if k.t >= total:
		if k._want_t < .30 and ground and start(true):
			return
		_combo = 0
		k._peak = k.global_position.y
		k.go("move")

func _strike() -> void:
	for e: Node3D in k.get_tree().get_nodes_in_group("enemy") + k.get_tree().get_nodes_in_group("practice"):
		if e in _struck or not e.alive():
			continue
		var d := e.global_position - k.global_position
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() > blow[8] + e.radius or absf(d.y + e.mid() - 1.0) > 1.5:
			continue
		if flat.length() > .7 and rad_to_deg(k.forward().angle_to(flat)) > blow[9]:
			continue
		_struck[e] = true
		var landed: bool = e.take_hit(blow[2] * Game.stat("dealt"), blow[3], k.global_position, blow[10], id == "heavy")
		k._stop = blow[7]
		e.freeze(blow[7])
		if id == "heavy" and k.cam:
			k.cam.shake(.25)
		if landed and Game.stat("leech") > 0.0 and leech_wait <= 0.0:
			leech_wait = 1.0
			k.health = minf(Game.stat("max_health"), k.health + Game.stat("leech"))
			k.health_changed.emit()

# how long before a blow the parry may come, by the experience of the place's enemies
const WINDOW := [.36, .36, .28, .20, .15]
const PATIENT := 2.4        # against beginners the sword stays up from the gold sign to the blow, but not for ever

var _up := 0.0              # how long the sword has been held up

func parry(dt: float) -> void:
	k.velocity.x = 0
	k.velocity.z = 0
	k._fall(dt, 0.0)
	_up = _up + dt if k.t > dt * 1.5 else 0.0
	var hold: bool = k.t >= .12 and k.t < .20 and _up < PATIENT and k.world.rank == 0 and _coming()
	if hold:
		k.t = .12
	k.body.base.speed = 0.0 if hold else 1.0
	if k._wants_roll(k.is_on_floor()):      # a parry that met nothing does not nail Kit to the spot
		return
	if k.t >= .45:
		k.go("move")

func parrying() -> bool:
	return k.state == "parry" and k.t <= WINDOW[k.world.rank]

## A gold sign is up near Kit, or its blow is on the way.
func _coming() -> bool:
	for e: Enemy in Game.attackers:
		if is_instance_valid(e) and e.state in ["windup", "hold", "leap", "attack"] and e.global_position.distance_to(k.global_position) < e.k.reach + 3.0:
			return true
	return k.get_tree().get_nodes_in_group("spine").any(func(s): return not s.back)

func on_parry() -> void:
	k._stop = .12
	k.invuln = .5
	k.stamina = minf(k.STAMINA, k.stamina + PARRY_GAIN)
	k.winded = false
	k.t = .37      # past every window: one parry, one blow
	var at := k.global_position + Vector3.UP * 1.3 + k.forward() * .6
	k.world.sparks(at, 34, Color("#ffd257"))
	k.world._burst(at, 6, Color.WHITE, .09, 1.6, .22, 0.0, .5)    # one bright flash where the blades meet
	k.Game_sound("parry")
	if k.cam:
		k.cam.shake(.18)
