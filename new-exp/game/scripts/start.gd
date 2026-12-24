extends Node
## First scene: opens the place where the player last was. The tests name theirs.

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a and a[0] == "test:travel":
		get_tree().root.add_child.call_deferred(load("res://tests/travel.gd").new())
		return
	if a:
		var what := a[0] + (a[2] if a.size() > 2 else a[1] if a[0] == "reel" else "")
		Game.place = "longberth" if "village" in what or "opening" in what else "forest" if "forest" in what else "wrecks" if "wreck" in what else "kelpstand"
	else:
		if not Game.restore() or Game.story.is_empty() and Game.bells.is_empty() and Game.level == 1:
			Game.new_game()
	if a and "new" in a[0] + a[-1]:
		Game.new_game()
	get_tree().change_scene_to_file.call_deferred(Game.PLACES[Game.place])
