class_name KitRewind
extends KitPart
## Remembers the last seconds and runs them backwards. One charge buys one full length (Game.stat "rewind_len"), not one press:
## letting go and pressing again soon goes on with the same charge.

const AGAIN := 1.5          # seconds after letting go in which a press goes on with the same charge
const SETTLE := .8          # after a whole length, before the next charge can be used
const LEAST := 30           # moments worth a charge: half a second

var past: Array[Dictionary] = []
var rewound := 0            # moments taken back since the last press
var used := 0               # and on this charge
var price := 0.0            # health this charge has cost
var _since := 99.0          # seconds since the last rewind ended
var _low := 0.0             # health when this charge began to work

func length() -> int:
	return int(Game.stat("rewind_len") * 60.0)

## Share of the charge in use that is still there, or 0.
func rest() -> float:
	return maxf(0.0, 1.0 - float(used) / length()) if Game.rewinding or _goes_on() else 0.0

func back() -> float:
	return used / 60.0

func gained() -> int:
	return maxi(0, roundi(k.health - _low))

## What it does to Kit's health, in words.
func result() -> String:
	var s := "+%d health" % gained() if gained() >= 1 else ""
	return s + ("  cost %d" % roundi(price) if price >= 1.0 else "")

func ready_now() -> bool:
	return Game.owns("rewind") and (k.charges >= 1.0 or _goes_on())

func _goes_on() -> bool:
	return used > 0 and used < length() and _since < AGAIN

func record() -> void:
	if k.state == "dead" or Engine.time_scale < .1:      # while a lesson holds the world there is nothing to remember
		return
	past.append({"at": k.global_position, "yaw": k.yaw, "v": k.velocity, "hp": k.health, "state": k.state, "under": k.swim.under, "safe": k._safe, "pose": k.body.capture()})
	_since += 1.0 / 60.0
	while past.size() > length():
		past.pop_front()

func start() -> bool:
	if not Game.owns("rewind"):
		return false
	var blow := k._dying > 0.0      # a killing blow can always be taken back, with enough time to be worth it
	var on := _goes_on() and (not blow or length() - used >= LEAST or k.charges < 1.0)
	if not on and k.charges < 1.0:
		k.world.hud.refuse()
		k.world.sound("guard", k.global_position, .45)
		return false
	if past.size() < (4 if on or blow else LEAST) or not on and not blow and used >= length() and _since < SETTLE:
		k.world.hud.notice("Nothing to take back just yet", 1.2)
		return false
	if not on:
		k.charges -= 1.0
		used = 0
		price = minf(Game.stat("rewind_cost"), maxf(0.0, k.health - 1.0))
		k.health = maxf(1.0, k.health - price)
		_low = k.health
		Game.story.rewinds = int(Game.story.get("rewinds", 0)) + 1
	_low = minf(_low, k.health)
	k._dying = 0.0
	rewound = 0
	k._stop = 0.0
	k._stop_drinking()
	k.hook.end()
	Game.rewinding = true
	k.get_tree().paused = true
	k.Game_sound("rewind")
	k.rewind_changed.emit()
	return true

func step() -> void:
	var p := {}
	for i in 2:
		if past.size() > 1 and used < length():
			p = past.pop_back()
			rewound += 1
			used += 1
			k.get_tree().call_group("mover", "shift", -1.0 / 60.0)
	if not p.is_empty():
		_show(p)
	if p.is_empty() or not Input.is_action_pressed("rewind") and rewound > 6:
		_end()

func _show(p: Dictionary) -> void:
	k.global_position = p.at
	k.yaw = p.yaw
	k.rotation.y = k.yaw
	k.velocity = p.v
	k._safe = p.safe
	k.health = maxf(k.health, p.hp)
	k.health_changed.emit()
	k.body.restore(p.pose)
	k.set_meta("past", p)

func _end() -> void:
	var p: Dictionary = k.get_meta("past", {})
	_since = 0.0
	if past.size() <= 1:        # all there was
		used = length()
	if result():
		k.world.hud.notice(result().strip_edges(), 1.8)
	Game.rewinding = false
	k.get_tree().paused = false
	k.invuln = .5
	k._buffer = 9.0
	k._want_t = 9.0
	k._coyote = 9.0
	k._jumping = false
	k._land_t = 0.0
	k._hang_air = 0.0
	k._peak = k.global_position.y
	k._air_clip = "fall"
	k.target = null
	var swim: bool = p.get("state", "") == "swim"
	k.swim.under = p.get("under", false)
	k.go("swim" if swim else "move")
	_unstick.call_deferred()
	k.reset_physics_interpolation()
	if k.cam:
		k.cam.snap()
	for m in k.get_tree().get_nodes_in_group("mover"):
		m.reset_physics_interpolation()
	k.get_tree().call_group("spine", "queue_free")
	k.rewind_changed.emit()

## After time restarts Kit may be inside something that moved: step back to the last clear moment.
func _unstick() -> void:
	await k.get_tree().physics_frame
	var space := k.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = k._cap
	q.margin = -.04
	q.collision_mask = 1 | 8
	q.transform = Transform3D(Basis.IDENTITY, k.global_position + k._shape.position + Vector3.UP * .06)
	while not space.intersect_shape(q, 1).is_empty() and past.size() > 1:
		_show(past.pop_back())
		q.transform.origin = k.global_position + k._shape.position + Vector3.UP * .06
		k.reset_physics_interpolation()
