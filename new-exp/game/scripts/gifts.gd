class_name Gifts
## The scenes in which Kit gets something: the sword, the rewind, Dorrit's hook. World.add_child(Gifts.Sword.new()) plays one.

## At Marrin's fire in Longberth.
class Sword extends Film:
	const M := 4.0
	var _blade: Node3D

	func _shots() -> Array:
		return [
			[4.5, Vector3(-14.4, M + 1.8, 4.2), Vector3(-17.2, M + 1.0, .2), Vector3(-14.9, M + 1.7, 3.8), Vector3(-17.3, M + 1.1, .2), [[.4, "Marrin Oake", "Sword's done. So's the soup. Don't mix up the buckets."]]],
			[4.0, Vector3(-17.1, M + 1.75, 2.9), Vector3(-18.0, M + .95, 1.8), Vector3(-17.3, M + 1.55, 2.6), Vector3(-18.0, M + .95, 1.8), [[.3, "", "A ship's cutlass, ground short after it snapped. It is lighter than Kit remembers."]]],
			[5.0, Vector3(-15.0, M + 1.5, 4.4), Vector3(-16.9, M + 1.15, 2.4), Vector3(-15.4, M + 1.5, 3.9), Vector3(-16.9, M + 1.2, 2.4), [[.4, "Marrin Oake", "You're holding it wrong. You've always held it wrong. It's working, so carry on."]]],
			[3.5, Vector3(-16.1, M + 1.6, 1.9), Vector3(-17.2, M + 1.35, -1.2), Vector3(-16.3, M + 1.6, 1.5), Vector3(-17.2, M + 1.4, -1.2), [[.3, "Marrin Oake", "Eat. There. That's you full. Take three for the road."]]]]

	func _stage(i: int) -> void:
		_marrin().talking = true
		if i == 0:
			var s := Shape.new()
			s.box(Vector3(0, 0, .10), Vector3(.045, .014, .62), Color("#c9d3d2"))
			s.box(Vector3(0, .01, -.22), Vector3(.13, .03, .03), Color("#d9a441"))
			s.box(Vector3(0, .01, -.31), Vector3(.035, .03, .16), Color("#6b4527"))
			_blade = s.done(world._still())
			_blade.position = Vector3(-18.0, M + .945, 1.8)
			_blade.rotation.y = 1.2
			world.add_child(_blade)
		if i == 2:
			_blade.visible = false
			world.sound("sword", world.hero.global_position)
			world.hero.body.set_armed(true)
			put(Vector3(-16.9, M, 2.4), .8, "idle_s")
		else:
			world.hero.body.set_armed(false)
			put(Vector3(-16.2, M, 2.9) if i == 0 else Vector3(-13.6, M, 2.6), PI + .4, "idle")

	func _marrin() -> Villager:
		return world.people.filter(func(p): return p.id == "marrin")[0]

	func _done() -> void:
		_blade.queue_free()
		_marrin().talking = false
		_marrin().said = maxi(2, _marrin().said)      # what she says here she does not say again
		Game.story.sword = true
		Game.store()
		var h := world.hero
		h.body.set_armed(false)
		h.health = Game.stat("max_health")
		h.broth = 3
		h.health_changed.emit()
		world.open_breach()

## Over the bridge that gives way: the stopped moment Kit comes from gets hold of them. The player takes the fall back by hand.
class Rewind extends Film:
	var _hand: Node3D
	var _at := Vector3.ZERO

	func _init() -> void:
		still = true

	func _ready() -> void:
		super()
		if _back.y < world.bridge.global_position.y - .5:
			_back.x = _at.x
		# beside the planks now: the way back leads over to where Kit really fell, without a jump
		var past := world.hero.rewind.past
		if past:
			var last: Dictionary = past.back()
			for i in 24:
				var p := last.duplicate()
				p.at = last.at.lerp(_back, smoothstep(0.0, 1.0, (i + 1) / 24.0))
				past.append(p)

	func _shots() -> Array:
		_at = world.bridge.global_position + Vector3(-2.3, -1.9, .4)      # clear of the planks
		return [       # from the side and from below, so that it is a fall
			[4.2, _at + Vector3(-3.3, -.5, -1.6), _at + Vector3(0, .85, 0), _at + Vector3(-2.8, -.6, -1.4), _at + Vector3(0, .75, 0), [[.5, "", "Kit fell. And then, for one breath, nobody fell at all."]]],
			[5.0, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, Vector3.ONE, [[.8, "", "A hand closed around theirs. Kit knows this hand. The last time, it let go."]]],
			[3.8, _at + Vector3(-1.5, .2, -1.9), _at + Vector3(0, 1.2, -.1), _at + Vector3(-1.3, .1, -1.6), _at + Vector3(0, 1.2, -.1), [[.4, "A girl's voice", "Don't look at it. Look at me."]]]]

	func _stage(i: int) -> void:
		put(_at, PI, "fall" if i == 0 else "hook_pull", .25 if i < 2 else .5)
		_sink(0.0)
		if i == 0:
			world.sound("rewind", _at, .6)
			var s := Shape.new()
			var skin := Color("#e8b98c")
			s.tube([Vector3(0, .07, 0), Vector3(0, .34, .02), Vector3(.02, .62, .05)], .027, skin, 10)
			s.lathe(Vector3(.01, .36, .03), [.040, 0, .050, .02, .052, .12, .066, .34, .08, 1.5], Color("#f3e3c0"), 12)
			s.box(Vector3(0, .05, .035), Vector3(.085, .09, .03), skin)
			for f in 4:
				var x := -.036 + f * .024
				s.tube([Vector3(x, .03, .04), Vector3(x, -.02, .035), Vector3(x, -.035, -.005), Vector3(x, -.01, -.04)], .011, skin, 6)
			s.tube([Vector3(.045, .06, .03), Vector3(.06, .02, .0), Vector3(.04, -.005, -.035)], .013, skin, 6)
			_hand = s.done(world._still())
			_hand.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(_hand)
		if i == 1:
			world.sound("grab", _at, .7)

	## Slow motion: the clip runs on, Kit sinks and tips back a little further.
	func _sink(dt: float) -> void:
		var h := world.hero
		h.global_position = _at + Vector3.DOWN * .05 * t
		h.body.pitch = -.35 - .05 * t
		h.body.crawl(dt)

	func _process(dt: float) -> void:
		super(dt)
		if shot < shots.size():
			_sink(dt)

	func _aim() -> void:
		super()
		var l := world.hero.body.hand("l")
		var r := world.hero.body.hand("r")
		var to := l if l.y > r.y else r          # the one that reaches up
		_hand.visible = shot > 0
		_hand.global_position = to + Vector3(0, .45 * (1.0 - smoothstep(.2, 1.5, t)) if shot == 1 else 0.0, 0)
		if shot == 1:
			_camera.global_transform = Transform3D(Basis(), to + Vector3(-1.35, -.30, -.60).lerp(Vector3(-1.05, -.25, -.50), t / 5.0)).looking_at(to + Vector3(0, -.12, .05))

	func _over(z: Vector2) -> void:
		_view.draw_rect(Rect2(Vector2.ZERO, z), Color(1.0, .62, .26, .24))     # the colours of a memory

	func _done() -> void:
		Game.story.rewind = true
		Game.store()
		world.hero.charges = 3.0
		world.hud.clocks_from = Time.get_ticks_msec()
		world.hero.body.pitch = -.35
		world.cam.yaw = -PI / 2     # from the side, where no plank hides Kit; the lesson turns it back
		world.cam.pitch = -.05
		world.cam.snap()
		world.lesson.hold_rewind()

## In the lowest of the hanging wrecks: the hook Dorrit left in the mast.
class Hook extends Film:
	var _hook: Node3D
	func _init() -> void:
		still = true        # nobody comes up behind Kit meanwhile

	func _shots() -> Array:
		var p: Vector3 = world.hero.global_position
		var f: Vector3 = world.hero.forward()
		var r := f.cross(Vector3.UP)
		return [
			[4.0, p - f * .5 + r * 1.9 + Vector3.UP * 1.5, p + Vector3.UP * 1.1, p - f * .2 + r * 1.5 + Vector3.UP * 1.3, p + Vector3.UP * 1.0, [[.4, "", "Dorrit's hook. In twelve years Kit has never once seen it hang on anything but Dorrit."]]],
			[4.0, p - f * .8 + r * .7 + Vector3.UP * 1.5, world.RINGS[0], p - f * .6 + r * .5 + Vector3.UP * 1.7, world.RINGS[1], [[.4, "", "There are rings all the way up. Somebody meant to come down again."]]]]

	func _stage(i: int) -> void:
		for e: Enemy in world.foes:
			e.visible = false
		if i == 0:
			world.hero.body.hook_on_belt(false)
			put(_back, _back_yaw, "drink", .4)
			_hook = world.hook_model()
			_hook.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(_hook)
		else:
			_hook.visible = false

	func _aim() -> void:
		super()
		var r := world.hero.body.hand("r")
		var f := world.hero.forward()
		_hook.global_transform = Transform3D(Basis(f, Vector3.DOWN.cross(f), Vector3.DOWN) * .6, r + Vector3.UP * .28)      # held up by its grip, claws on top

	func _done() -> void:
		world.hero.body.hook_on_belt(true)
		for e: Enemy in world.foes:
			e.visible = true
