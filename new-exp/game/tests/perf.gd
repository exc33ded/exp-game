extends Node
## How long a physics tick takes, and which part of the work costs what.
## godot --headless --fixed-fps 60 --path . res://tests/perf.tscn -- <place> <enemies>

var w: World

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Game.save_path = "user://perf_%d.json" % OS.get_process_id()
	Game.reset()
	Game.story = {"sword": true, "rewind": true, "hook": true, "ring_told": true}
	w = load(Game.PLACES[a[0]]).instantiate()
	add_child(w)
	if "near" in w:
		w.near = 0.0
	for i in 30:
		await get_tree().physics_frame
	var at: Vector3 = {"wrecks": Vector3(0, 3.1, -20), "kelpstand": Vector3(0, .1, -14), "forest": w.START}[a[0]]
	w.hero.place(at)
	await _time("no enemies")
	var kinds := ["oilskin", "doorman", "urchin", "kiteray"]
	for i in int(a[1]):
		var e: Enemy = w.spawn(kinds[i % 4], Vector3.ZERO)
		e.global_position = at + Vector3(3.5, .2, 0).rotated(Vector3.UP, i * TAU / int(a[1]))
	await _time("%s enemies" % a[1])
	var off := func(what: String, n: Array) -> void:
		for o: Node in n:
			o.set_physics_process(false)
			o.set_process(false)
		await _time("  without " + what)
		for o: Node in n:
			o.set_physics_process(true)
			o.set_process(true)
	await off.call("the enemies' scripts", w.foes)
	await off.call("Kit", [w.hero, w.hero.body])
	await off.call("the place's own script", [w])
	await off.call("hud, camera, lesson, adapt, current", [w.hud, w.cam, w.lesson, w.adapt] + w.find_children("*", "Current", true, false))
	await off.call("movers", get_tree().get_nodes_in_group("mover"))
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit()

func _time(what: String) -> void:
	for i in 20:
		await get_tree().physics_frame
	var t0 := Time.get_ticks_usec()
	for i in 150:
		w.hero.health = 100.0
		w.hero.invuln = 9.0
		await get_tree().physics_frame
	print("%-46s %6.2f ms a tick   (physics %.2f, pairs %d)" % [what, (Time.get_ticks_usec() - t0) / 150000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)])
