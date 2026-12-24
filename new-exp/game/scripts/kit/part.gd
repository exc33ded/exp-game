class_name KitPart
extends RefCounted
## One ability of Kit's. What several abilities share (speed, state, stamina, body) lives in player.gd and is reached through `k`.

var k: Kit

func _init(kit: Kit) -> void:
	k = kit
