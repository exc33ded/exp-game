extends Node
## Goes from place to place through the real scene changes:  godot --headless --path . -- test:travel

var fails := 0

func ok(what: String, good: bool, note: Variant = "") -> void:
	if not good:
		fails += 1
	print(("ok    " if good else "FAIL  ") + what + "   " + str(note))

func here() -> World:
	return get_tree().current_scene as World

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func arrive(at: String) -> void:
	for i in 900:
		await get_tree().physics_frame
		if here() and here().id == at and Game.carry.is_empty():
			break
	await wait(30)

func _ready() -> void:
	Game.save_path = "user://travel_%d.json" % OS.get_process_id()
	Game.reset()
	get_tree().change_scene_to_file(Game.PLACES.longberth)
	await arrive("longberth")
	var k := here().hero
	k.health = 63.0
	k.broth = 1
	k.place(Vector3(0, .5, -52))
	k.yaw = PI
	here().cam.yaw = 0.0
	Input.action_press("fwd")
	await arrive("forest")
	Input.action_release("fwd")
	k = here().hero
	ok("the path leads to the forest", here().id == "forest" and Game.place == "forest")
	ok("wounds and broth come along", absf(k.health - 63.0) < 1.0 and k.broth == 1, "%.0f, %d" % [k.health, k.broth])
	ok("no travel from a bell never rung", here()._other() == "")
	k.place(here().on(204, 0) + Vector3.UP * .1)
	k.yaw = PI
	here().cam.yaw = 0.0
	Input.action_press("fwd")
	await arrive("wrecks")
	Input.action_release("fwd")
	ok("and on to the wrecks, by the way in", here().id == "wrecks" and here().hero.global_position.distance_to(here().START) < 3.0, here().hero.global_position)
	ok("no rope yet", not here().rope)
	Game.story.hook = true
	Game.story.view = true
	here().hero.place(here().DOWN + Vector3(0, .1, -1.0))
	await wait(10)
	Input.action_press("use")
	await arrive("kelpstand")
	Input.action_release("use")
	ok("down the long rope to the ring", here().id == "kelpstand")
	k = here().hero
	k.place(here().HOME + Vector3(0, .1, 1))
	await wait(10)
	Input.action_press("use")
	await arrive("wrecks")
	Input.action_release("use")
	ok("the signpost leads back to the lookout, rope and all", here().hero.global_position.y > 28.0 and here().rope, here().hero.global_position)
	here().hero.place(Vector3(0, .3, 6))
	here().cam.yaw = PI
	await wait(5)
	Input.action_press("fwd")
	await arrive("forest")
	Input.action_release("fwd")
	ok("the way out of the wrecks leads back to the far end", here().hero.global_position.distance_to(here().on(202, 0)) < 7.0, here().hero.global_position)
	here().hero.place(here().on(-6, 0) + Vector3.UP * .1)
	here().cam.yaw = PI
	Input.action_press("fwd")
	await arrive("longberth")
	Input.action_release("fwd")
	ok("the path leads home, to the breach", here().hero.global_position.distance_to(here().DOOR) < 6.0, here().hero.global_position)
	Game.bells = ["longberth", "kelpstand"]
	for to: String in ["kelpstand", "longberth"]:
		here().hero.place(here().BELL + Vector3(1.0, .1, .6))
		await wait(20)
		var e := InputEventKey.new()
		e.physical_keycode = KEY_T
		e.pressed = true
		Input.parse_input_event(e)
		await arrive(to)
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		ok("bell to bell: " + to, here().id == to and here().hero.global_position.distance_to(here().BELL) < 2.5, here().hero.global_position)
	Game.story = {"signed": true}
	Game.store()
	Game.reset()
	Game.place = "kelpstand"
	Game.restore()
	ok("saved: place, bells, story", Game.place == "longberth" and Game.bells.size() == 2 and Game.story.get("signed", false))
	for s in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Game.save_path + s):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path + s))
	print("RESULT travel: ", "all passed" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)
