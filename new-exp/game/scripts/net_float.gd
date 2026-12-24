class_name NetFloat
extends Node3D
## A net float on a rope by Marrin's fire, to practise on. Three light blows and a heavy one; then it swings back, first under a
## red sign, then under a gold one. It hurts nobody. To the Lesson it is a teacher like the first sailor, so it has the same words for its states.

## The node is the ball itself, so blows, signs and distances go by where it is. It never overlaps Kit: contact is checked on every tick.

const ROPE := 2.3
const ROUND := .37
const REACH := 2.0          # further away it would swing over Kit's head
const FAR := 2.25           # the rope swings out no further
const SWING := .34          # seconds from the far end of the swing to Kit
const HITS := {"tell": 1.35, "windup": .69}      # from the sign to the contact, as with the sailor (scripts/lesson.gd waits just before)

var hero: Kit
var world: World
var k := {"reach": 2.6}
var radius := .4
var state := "chase"
var special := "leap"
var t := 0.0
var touched := -1.0         # when the last swing met Kit or the blade, counted from the sign
var _goal := Vector3.ZERO
var _off := Vector2.ZERO          # how far it hangs from its place
var _speed := Vector2.ZERO
var _home := Vector3.ZERO
var _sign_t := 0.0
var _swing := []            # [from, to] of the swing under way
var _hush := 0.0            # until the next knock may sound
var _line: Node3D

func _ready() -> void:
	add_to_group("practice")
	process_physics_priority = 1      # after Kit has moved
	_home = global_position
	if world.quiet:
		return
	var s := Shape.new()
	s.lathe(Vector3(0, -.36, 0), [0, 0, .22, .05, .34, .20, .37, .36, .34, .52, .22, .67, 0, .72], Color("#c4583f"), 12)
	for y: float in [-.18, 0.0, .18]:
		var ring := []
		for i in 13:
			ring.append(Vector3(cos(TAU * i / 12), 0, sin(TAU * i / 12)) * sqrt(.15 - y * y) + Vector3.UP * y)
		s.tube(ring, .018, Color("#e6d3a0"), 5)
	add_child(s.done(world._still()))
	s = Shape.new()
	s.tube([Vector3.ZERO, Vector3(0, 0, -1)], .022, Color("#d9b04a"), 5)
	_line = s.done(world._still())
	add_child(_line)

func alive() -> bool:
	return true

func mid() -> float:
	return 0.0

func freeze(_time: float) -> void:
	pass

func take_hit(amount: float, _guard: float, from: Vector3, _knock: float, _heavy: bool) -> bool:
	var d := global_position - from
	_speed += Vector2(d.x, d.z).normalized() * (2.0 + amount * .16)
	world.sound("hit", global_position, .7)
	return false

func _to(s: String) -> void:
	state = s
	t = 0.0

func _physics_process(dt: float) -> void:
	t += dt
	_sign_t += dt
	_hush -= dt
	var d := hero.global_position - _home
	var flat := Vector2(d.x, d.z)
	var pull := Vector2.ZERO        # where it wants to be
	match state:
		"chase":
			if world.lesson.on and Lesson.known("heavy") and not Lesson.known("parry") and hero.is_on_floor() and absf(d.y + 1.3) < .6:
				if t > 1.4 and flat.length() < REACH:
					_to("windup" if Lesson.known("dodge") else "tell")
					_sign_t = 0.0
					touched = -1.0
					world.sound("break", global_position)
				elif t > 5.0 and flat.length() < 6.0:
					t = 0.0
					world.hud.notice("Step up to the float.")
		"tell", "windup", "special", "attack":
			var due: float = HITS.tell if state in ["tell", "special"] else HITS.windup
			if _swing.is_empty():
				_goal = hero.global_position
				pull = -flat.normalized() * 1.3
				if _sign_t >= due - SWING:
					_swing = [_off, _meeting()]
					world.sound("swing_big", global_position)
			else:
				var u := (_sign_t - due + SWING) / SWING
				var way: Vector2 = _swing[1] - _swing[0]
				_speed = way * 2.0 * u / SWING
				if u > 1.15:              # nobody there: it swings on by itself
					_swing = []
					_to("recover")
				else:
					_off = _swing[0] + way * u * u
			if state == "tell" and t >= .85:
				_to("special")
			elif state == "windup" and t >= .60:
				_to("attack")
		"stagger", "recover":
			if t > 1.0:
				_to("chase")
	if _swing.is_empty():
		_speed += (pull - _off) * 34.0 * dt
		_speed *= exp(-(1.2 if pull == Vector2.ZERO else 7.0) * dt)
		_off += _speed * dt
	_touch()
	global_position = _place(_off)
	if _line:
		_line.look_at(_home + Vector3.UP * ROPE, Vector3.RIGHT)
		_line.scale.z = ROPE

func _place(off: Vector2) -> Vector3:
	return _home + Vector3(off.x, ROPE - sqrt(ROPE * ROPE - minf(off.length_squared(), FAR * FAR)), off.y)

## From the nearest point of the line inside Kit's capsule to the ball.
func _from_kit(at: Vector3) -> Vector3:
	var half := Vector3.UP * (hero._cap.height / 2 - hero._cap.radius)
	var mid_ := hero._shape.global_position
	return at - Geometry3D.get_closest_point_to_segment(at, mid_ - half, mid_ + half)

## Space between the ball and Kit, below 0 if they overlap.
func gap(at := global_position) -> float:
	return _from_kit(at).length() - ROUND - hero._cap.radius

## Where a swing at Kit meets them.
func _meeting() -> Vector2:
	var kit := Vector2(hero.global_position.x - _home.x, hero.global_position.z - _home.z)
	for i in 61:
		var p := _off.lerp(kit, i / 60.0)
		if gap(_place(p)) <= 0.0:
			return p
	return kit.limit_length(FAR)

## The ball stops at Kit's surface, or at the blade of a parry, and bounces.
func _touch() -> void:
	_off = _off.limit_length(FAR)
	var n := _from_kit(_place(_off))
	var side := Vector2(n.x, n.z).normalized()
	if state == "attack" and not _swing.is_empty() and gap(_place(_off)) < .30 and hero.sword.parrying() and hero.forward().angle_to(Vector3(n.x, 0, n.z)) < 1.6:
		touched = _sign_t
		_swing = []
		_speed = side * 6.0
		hero.sword.on_parry()
		_to("stagger")
		return
	if gap(_place(_off)) >= 0.0:
		return
	for i in 40:
		n = _from_kit(_place(_off))
		var deep := ROUND + hero._cap.radius - n.length()
		if deep < .001:
			break
		side = Vector2(n.x, n.z).normalized() if Vector2(n.x, n.z).length() > .02 else Vector2.RIGHT
		if _off.length() > FAR - .05:      # at the end of the rope: round Kit instead
			side = side.rotated(.9)
		_off = (_off + side * maxf(deep, .004)).limit_length(FAR)
	var into := Vector2(hero.velocity.x, hero.velocity.z).dot(side) - _speed.dot(side)
	if into > 0.0:
		_speed += side * into * 1.4
	if into > 1.0 and _hush <= 0.0:
		_hush = .4
		world.sound("guard", global_position, .8, -4.0)
		hero.body.flesh.punch(global_position, -Vector3(side.x, 0, side.y) * minf(into, 7.0) * .6)
	if _swing.is_empty():
		return
	touched = _sign_t
	_swing = []
	if hero.state == "move":        # a bump: Kit sways and gives way a little, but stays in control
		hero.velocity -= Vector3(side.x, 0, side.y) * 3.0
		if hero.body.upper.name == "":
			hero.body.play_upper("hurt", 1.5)
	world.hud.notice("Nearly. It will come again.")
	_to("recover")
