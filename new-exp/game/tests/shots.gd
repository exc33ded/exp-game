extends Node
## Pictures of real play for checking by eye:  godot --path . -- shots <folder> [name,name]
var w: Node3D
var k: Kit
var out := ""
var only: PackedStringArray
var focus: Node3D            # middle of the strips; Kit if not set

func _ready() -> void:
	w = get_parent()
	k = w.hero
	var a := OS.get_cmdline_user_args()
	out = a[1]
	only = a[2].split(",") if a.size() > 2 else PackedStringArray()
	Game.save_path = "user://shots.json"
	Game.reset()
	if a.size() > 2 and "new" in a[2]:
		Game.new_game()
	await ticks(20)
	for n in ["start", "run", "combo", "draw", "roll", "jump", "ledge", "hook", "swim", "dive", "foes", "strikes", "back", "fps", "cards", "menu", "step", "sprint", "idle", "fall", "special", "side", "wall", "lineup", "coat", "village", "villagefps", "villagefolk", "forest", "forestcoat", "forestbell", "forestlift", "forestfps", "forestround", "wrecks", "wrecksround", "wrecksfps", "mouse", "opening", "villagelessons", "forestlessons", "rewinding", "villagenew", "forestnew", "wreckhook", "villagefloat", "basin", "basinfps"]:
		if only.is_empty() and n not in ["lineup", "village", "villagefps", "villagefolk", "forest", "forestcoat", "forestbell", "forestlift", "forestfps", "forestround", "wrecks", "wrecksround", "wrecksfps", "mouse", "opening", "villagelessons", "forestlessons", "rewinding", "villagenew", "forestnew", "wreckhook", "villagefloat", "basin", "basinfps"] or n in only:
			await call("_" + n)
	print("FPS over the run: ", Engine.get_frames_per_second(), "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func up() -> void:
	for a in Game.KEYS:
		Input.action_release(a)

func at(p: Vector3, yaw: float, cam_yaw: float, pitch := -.12) -> void:
	up()
	k.revive(p)
	k.body.set_armed(false)
	k.body.stop_upper()
	k.yaw = yaw
	w.cam.yaw = cam_yaw
	w.cam.pitch = pitch
	w.cam.snap()
	await ticks(15)

func snap(n: String) -> Image:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	if n:
		i.save_png(out + "/" + n + ".png")
	return i

## A strip of frames, cropped around Kit.
func strip(n: String, count: int, gap: int, crop := 460) -> void:
	var s: Image
	for i in count:
		var f := await snap("")
		var mid := k.global_position if not is_instance_valid(focus) else focus.global_position.lerp(k.global_position, .3)
		var c: Vector2 = w.cam.camera.unproject_position(mid + Vector3.UP * .9) * Vector2(f.get_size()) / get_viewport().get_visible_rect().size
		var r := Rect2i(int(clampf(c.x - crop / 2.0, 0, f.get_width() - crop)), int(clampf(c.y - crop / 2.0, 0, f.get_height() - crop)), crop, crop)
		var p := f.get_region(r)
		if s == null:
			s = Image.create(crop * mini(count, 6), crop * ceili(count / 6.0), false, f.get_format())
		s.blit_rect(p, Rect2i(0, 0, crop, crop), Vector2i(i % 6 * crop, i / 6 * crop))
		await ticks(gap)
	s.save_png(out + "/" + n + ".png")

func _start() -> void:
	await at(w.START, PI, 0.0, -.10)
	await snap("start")

func _run() -> void:
	await at(Vector3(-9, .1, -14), PI / 2, 0.0)
	Input.action_press("right")
	await ticks(16)
	await strip("run", 12, 2)

func _combo() -> void:
	await at(Vector3(0, .1, -12), PI / 2, 0.0)
	k.body.set_armed(true)
	Input.action_press("light")
	await ticks(2)
	for i in 3:
		Input.action_release("light")
		if i < 2:
			get_tree().create_timer(.3 + .4 * i).timeout.connect(func(): Input.action_press("light"); await ticks(2); Input.action_release("light"))
	await strip("combo", 18, 4)

func _draw() -> void:
	await at(Vector3(0, .1, -12), PI - .6, 0.0 + PI, -.05)
	k.body.play_upper("draw")
	await strip("draw", 12, 3)

func _roll() -> void:
	await at(Vector3(-8, .1, -14), PI / 2, 0.0)
	Input.action_press("right")
	await ticks(12)
	Input.action_press("roll")
	await ticks(2)
	Input.action_release("roll")
	await strip("roll", 12, 2)

func _jump() -> void:
	await at(Vector3(-8, .1, -14), PI / 2, 0.0)
	Input.action_press("right")
	await ticks(12)
	Input.action_press("jump")
	await strip("jump", 18, 2)

func _ledge() -> void:
	await at(Vector3(-22.2, 2.7, 1.5), -PI / 2, -.35, -.1)
	Input.action_press("left")
	Input.action_press("jump")
	await ticks(14)
	Input.action_release("jump")
	await ticks(16)
	await strip("ledge", 3, 4)
	Input.action_press("jump")
	await strip("climb", 12, 3)

func _hook() -> void:
	await at(Vector3(-14, .1, -16), 0.0, 0.0)
	var ring := Vector3(-19, 12.2, -12)
	var d := ring - (k.global_position + Vector3.UP * 1.5)
	w.cam.yaw = atan2(-d.x, -d.z)
	w.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - .25
	await ticks(20)
	Input.action_press("hook")
	await ticks(2)
	await strip("hook", 18, 3, 560)

func _swim() -> void:
	await at(Vector3(33, -1.2, 2), 0.0, .0 + PI / 2, -.25)
	Input.action_press("right")
	await ticks(50)
	await strip("swim", 12, 5)
	await snap("swim_wide")

func _dive() -> void:
	await at(Vector3(33, -1.2, 5), PI, PI / 2, -.05)
	await ticks(20)
	Input.action_press("roll")
	await ticks(2)
	Input.action_press("right")
	await strip("dive", 18, 5)

func _foes() -> void:
	w.rank = 4
	await at(Vector3(0, .1, -8), PI, 0.0, -.16)
	k.body.set_armed(true)
	var i := 0
	for kind in ["oilskin", "doorman", "urchin", "kiteray"]:
		var e: Enemy = w.spawn(kind, Vector3(-3.6 + 2.4 * i, 0, -13 + absf(i - 1.5)))
		if kind == "kiteray":
			e.position.y = 1.7
			e._side = 0.0
		e._wait = 5
		i += 1
	await ticks(4)
	await snap("foes")
	await ticks(200)
	await snap("fight")
	for e in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()

func _cards() -> void:
	await at(w.START, PI, 0.0)
	Game.reset()
	Game.cards = {"last_word": 1}
	Game.glint = 60
	Game.level_up()
	Game.offer = ["armour", "riposte", "second_helping"]     # the longest words
	await get_tree().create_timer(1.2, true).timeout
	await snap("cards")
	w.hud._take(0)
	Game.reset()

func _menu() -> void:
	w.hud.show_menu(true)
	await get_tree().create_timer(.3, true).timeout
	await snap("menu")
	w.hud._resume()

func _step() -> void:
	await at(Vector3(10.35, .8, 13), PI, 0.0 + PI, -.25)
	await ticks(40)
	await strip("step", 1, 1, 640)

## Each enemy's wind-up and blow, seen from the side with the game's own camera.
func _strikes() -> void:
	for kind: String in ["oilskin", "doorman", "urchin", "kiteray"]:
		await at(Vector3(0, .1, -12), PI, PI / 2 - .35, -.15)
		var e: Enemy = w.spawn(kind, Vector3(0, 0, -15.5))
		focus = e
		e._wait = 0.0
		for i in 400:
			await ticks(1)
			if e.state == "windup":
				break
		await ticks(6)
		await snap("tell_" + kind)
		await strip("strike_" + kind, 18, 4, 620)
		e.queue_free()
		w.foes.clear()
		Game.attackers.clear()

func _back() -> void:
	await at(Vector3(0, .1, -12), PI, .5, -.1)
	w.cam._pivot = k.global_position + Vector3.UP * 1.5
	await strip("back", 1, 1, 640)

## Real frame rate in a full fight, with vertical sync off.
func _fps() -> void:
	await at(Vector3(0, .1, -8), PI, 0.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 8:
		w.spawn(["oilskin", "doorman", "urchin", "kiteray"][i % 4], Vector3(-7 + 2 * i, 0, -17))
	await ticks(60)
	var n := 0
	var slow := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < 6000000:
		k.health = 100.0
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		slow = maxf(slow, (now - last) / 1000.0)
		last = now
		n += 1
	print("FPS eight enemies: %.0f average, slowest frame %.1f ms, on %s" % [n / 6.0, slow, RenderingServer.get_video_adapter_name()])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	for e in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()
	Game.attackers.clear()

func _sprint() -> void:
	await at(Vector3(-12, .1, -14), PI / 2, 0.0)
	Input.action_press("right")
	Input.action_press("dash")
	await ticks(45)
	await strip("sprint", 12, 2)
	await snap("sprint_wide")

func _idle() -> void:
	await at(Vector3(0, .1, -12), 0.0, .5, -.08)
	await ticks(40)
	await strip("idle", 6, 14, 400)

## Death blows: do the bodies fall like bodies?
func _fall() -> void:
	for kind: String in ["oilskin", "doorman", "kiteray"]:
		await at(Vector3(0, .1, -12), PI, PI / 2 - .35, -.15)
		k.body.set_armed(true)
		var e: Enemy = w.spawn(kind, Vector3(0, 0, -13.9))
		focus = e
		if kind == "kiteray":
			e.position.y = 1.2
		e._wait = 9.0
		await ticks(20)
		e.guard = 0.0
		e.hp = 30.0
		e.take_hit(10, 0, k.global_position, .4, false)
		await strip("hit_" + kind, 6, 3, 620)
		e.take_hit(99, 0, k.global_position, 1.2, true)
		await strip("fall_" + kind, 12, 5, 620)
		await clean()
	await at(Vector3(0, .1, -12), PI, PI / 2 - .35, -.15)
	k._hit_from = k.global_position + Vector3(0, 0, -1)
	k._die()
	await strip("fall_kit", 12, 5, 620)

func clean() -> void:
	for e in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()
	Game.attackers.clear()
	await ticks(2)

func _special() -> void:
	for q: Array in [["oilskin", "leap", 5.5], ["doorman", "charge", 5.5], ["doorman", "spin", 1.8], ["urchin", "burst", 1.8], ["kiteray", "slam", 4.0]]:
		await at(Vector3(0, .1, -11), PI, PI / 2 - .6, -.18)
		var e: Enemy = w.spawn(q[0], Vector3(0, 0, -11 - q[2]))
		focus = e
		await ticks(25)
		e.yaw = PI if q[1] == "spin" else 0.0
		e._behind = 9.0 if q[1] in ["spin", "burst"] else 0.0
		e.state = "circle" if q[0] == "kiteray" else "idle" if q[0] == "urchin" else "chase"
		e._next = 0.0
		e._try_special(q[1])
		await ticks(int(Enemy.SPECIAL[q[1]][0] * 50))
		await snap("tell_" + q[1])
		await strip("special_" + q[1], 12, 3, 640)
		await clean()

## Walking round Kit: do the feet stand still and step?
func _side() -> void:
	for kind: String in ["oilskin", "doorman"]:
		await at(Vector3(0, .1, -12), PI, PI / 2 - .5, -.12)
		var e: Enemy = w.spawn(kind, Vector3(0, 0, -15.4))
		focus = e
		e.state = "chase"
		e._wait = 99.0
		await ticks(50)
		await strip("side_" + kind, 12, 4, 520)
		await clean()

## Models that are not in the game yet, next to Kit:  shots <folder> lineup <folder with the downloads>
func _wall() -> void:
	var p := Vector3(0, 40, 60)
	for q: Array in [[Vector3(0, -.25, -4), Vector3(4, .5, 8)], [Vector3(0, -.25, 13), Vector3(4, .5, 8)], [Vector3(2.2, 2, 4.5), Vector3(.4, 9, 9)]]:
		w._solid(p + q[0], q[1], w.mats.wood).add_to_group("wallrun")
	for v: Array in [["wall_back", 0.0, 460], ["wall_side", -PI / 2 + .3, 460]]:
		await at(p + Vector3(1.55, .1, -4), 0.0, PI)
		Input.action_press("fwd")
		while k.global_position.z < p.z - .15:
			await ticks(1)
		await tap("jump")
		Input.action_press("jump")
		w.cam.yaw = PI + v[1]     # looks from elsewhere; the course stays
		while k.state != "wallrun" and k.global_position.y > p.y - 2.0:
			await ticks(1)
		Input.action_release("jump")
		await strip(v[0], 12, 4, v[2])
		up()

func _lineup() -> void:
	var from: String = OS.get_cmdline_user_args()[3] + "/"
	# file, place, height in metres, turn
	for q: Array in [["hull_house/hull_house.glb", Vector3(-9, 0, -21), 7.5, .5], ["ship/ship.glb", Vector3(11, 0, -32), 17.0, -.9], ["lighthouse/lighthouse.glb", Vector3(1, 0, -56), 26.0, 0.0]]:
		var m := _load(from + q[0])
		w.add_child(m)
		var b := AABB()
		for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var a := m.global_transform.affine_inverse() * g.global_transform * g.get_aabb()
			b = a if b.size == Vector3.ZERO else b.merge(a)
		m.scale = Vector3.ONE * q[2] / b.size.y
		m.rotation.y = q[3]
		m.position = q[1] + Vector3.UP * (w.height(q[1].x, q[1].z) - b.position.y * m.scale.y)
		print(q[0], " raw size ", b.size, " now ", b.size * m.scale.y)
	var talk := ["Idle_Talking_Loop", "Fixing_Kneeling", "Idle_Loop"]
	var folk: Array = [["Male_Peasant", "Superhero_Male_FullBody", "Hair_SimpleParted", Vector3(-2.6, 0, -13.5), .7, "#8fb0a8", "#3a2a20", "#a8704a"], ["Female_Peasant", "Superhero_Female_FullBody", "Hair_Buns", Vector3(2.2, 0, -13.2), -.6, "#d98a6a", "#1f1a1c", "#7a4a32"], ["Male_Ranger", "Superhero_Male_FullBody", "Hair_Beard", Vector3(4.0, 0, -14.4), -.8, "#7f98a8", "#8a8078", "#c49070"]]
	for i in folk.size():
		var f: Array = folk[i]
		for part: String in ["outfits/x/Outfits/%s.gltf" % f[0], "base/x/all/%s.gltf" % f[1], "base/x/all/%s.gltf" % f[2]]:
			var m := _load(from + part)
			w.add_child(m)
			m.position = f[3]
			m.rotation.y = f[4]
			_dress(m, Color(f[5]), Color(f[6]), Color(f[7]))
			_act(m, from + "anims/ual.glb", talk[i])
	await at(Vector3(0, .1, -12.5), 0.0, 0.0, -.10)
	await ticks(40)
	await snap("lineup_near")
	w.hud.visible = false
	for q: Array in [["a", Vector3(-1.4, .1, -13.3), PI * .5], ["b", Vector3(3.2, .1, -13.0), -PI * .5]]:
		await at(q[1], q[2], 0.0, -.02)
		w.cam.camera.fov = 38
		await snap("lineup_" + q[0])
	await at(Vector3(0, .1, -4), PI, 0.0, -.02)
	await ticks(20)
	await snap("lineup_far")
	print("triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " fps ", Engine.get_frames_per_second())

## Colours for cloth, hair and skin; of the bare body only the head stays, the rest is under the clothes.
func _dress(m: Node3D, cloth: Color, hair: Color, skin: Color) -> void:
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var new := ArrayMesh.new()
		for i in g.mesh.get_surface_count():
			var mat: StandardMaterial3D = g.mesh.surface_get_material(i).duplicate()
			var n: String = mat.resource_name
			if "Hair" in n:
				mat.albedo_color = hair
			elif "Peasant" in n or "Ranger" in n:
				mat.albedo_color = cloth
			elif "Regular" in n:
				mat.albedo_color = skin
				mat.albedo_texture = null
			var a := g.mesh.surface_get_arrays(i)
			if "Superhero" in n:
				var heads := {}
				for b in g.skin.get_bind_count():
					var bone := String(g.skin.get_bind_name(b))
					if bone == "":
						bone = (g.get_node(g.skeleton) as Skeleton3D).get_bone_name(g.skin.get_bind_bone(b))
					if bone.to_lower() in ["head", "neck_01"]:
						heads[b] = true
				var per: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
				var keep := PackedInt32Array()
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for t in range(0, ix.size(), 3):
					var on := 0.0
					for j in per:
						if a[Mesh.ARRAY_BONES][ix[t] * per + j] in heads:
							on += a[Mesh.ARRAY_WEIGHTS][ix[t] * per + j]
					if on > .35:
						keep.append_array([ix[t], ix[t + 1], ix[t + 2]])
				print(n, " head keeps ", keep.size() / 3, " of ", ix.size() / 3)
				a[Mesh.ARRAY_INDEX] = keep
			new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if a[Mesh.ARRAY_BONES] and a[Mesh.ARRAY_BONES].size() == a[Mesh.ARRAY_VERTEX].size() * 8 else 0)
			new.surface_set_material(i, mat)
		g.mesh = new

func _load(path: String) -> Node3D:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	assert(d.append_from_file(path, s) == OK, path)
	return d.generate_scene(s)

func _act(m: Node3D, file: String, clip: String) -> void:
	var a := _load(file)
	var ap: AnimationPlayer = a.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := ap.get_animation_library(ap.get_animation_library_list()[0]).duplicate()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var mine := AnimationPlayer.new()
	m.add_child(mine)
	mine.root_node = mine.get_path_to(sk.get_parent())
	var an: Animation = lib.get_animation(clip).duplicate()
	for t in an.get_track_count():
		an.track_set_path(t, NodePath(String(sk.name) + ":" + String(an.track_get_path(t).get_concatenated_subnames())))
	an.loop_mode = Animation.LOOP_LINEAR
	var own := AnimationLibrary.new()
	own.add_animation("a", an)
	mine.add_animation_library("", own)
	mine.play("a")
	a.free()

## Kit's clothes from close by, on all sides.
func _coat() -> void:
	w.hud.visible = false
	for i in 4:
		await at(Vector3(0, .1, -8), PI, [0.0, .9, 2.0, PI][i], -.06)
		w.cam.camera.fov = 30
		await snap("coat%d" % i)
	await at(Vector3(-9, .1, -14), PI / 2, 0.2)
	w.cam.camera.fov = 30
	Input.action_press("right")
	await ticks(34)
	await snap("coat4")

## Longberth:  shots <folder> village
func _village() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await ticks(60)
	for v: Array in [["start", Vector3(13.5, 8.1, 0), -PI / 2, PI / 2, -.18], ["market", Vector3(-2.6, 4.1, 1.8), -PI / 2, PI / 2, -.10], ["fire", Vector3(-13, 4.1, 1.5), -PI / 2, PI / 2 - .25, -.08], ["bell", Vector3(-16.5, 8.1, -1.5), -PI / 2, PI / 2 + .3, -.10], ["breach", Vector3(1.6, .8, -4.8), 2.4, -.55, .0], ["wave", Vector3(6.5, .1, -15), PI, 0.0, .10], ["back", Vector3(12, 2.0, -44), 0.0, PI, .06], ["loft", Vector3(-13.4, 11.7, -6.6), PI, .3, -.12]]:
		await at(v[1], v[2], v[3], v[4])
		await ticks(20)
		await snap("village_" + v[0])
		await ticks(30)              # saving the picture stalls the game: measure after that
		var sum := 0.0
		var worst := 0.0
		for i in 120:
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			sum += ms
			worst = maxf(worst, ms)
		print("%-7s %5.1f ms a frame, slowest %5.1f" % [v[0], sum / 120.0, worst], "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

## What the frame time is made of, one thing hidden after the other.
func _villagefps() -> void:
	await at(Vector3(-2.6, 4.1, 1.8), -PI / 2, PI / 2, -.10)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sun: DirectionalLight3D = w.find_children("*", "DirectionalLight3D", true, false)[0]
	for c: Array in [["all", func(): pass], ["no people", func(): w.people.map(func(p): p.visible = false)], ["no plants", func(): w.find_children("*", "MultiMeshInstance3D", true, false).map(func(m): m.visible = false)],
			["no lamps", func(): w.find_children("*", "OmniLight3D", true, false).map(func(m): m.visible = false)], ["no shadow", func(): sun.shadow_enabled = false], ["no Kit", func(): k.visible = false], ["no HUD", func(): w.hud.visible = false]]:
		c[1].call()
		await ticks(20)
		var t := Time.get_ticks_usec()
		for i in 100:
			await get_tree().process_frame
		print("%-10s %5.1f ms a frame   triangles %d" % [c[0], (Time.get_ticks_usec() - t) / 100000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

## The people of Longberth from close by, in the middle of a talk, and the ship from outside.
func _villagefolk() -> void:
	await ticks(30)
	for v: Villager in w.people:
		var f := v.global_transform.basis.z.normalized()
		await at(v.global_position + f * 1.5 + Vector3.UP * .1, v.rotation.y + PI, v.rotation.y + .75, -.05)
		w.cam.camera.fov = 32
		w.use(k)
		await ticks(50)
		await snap("folk_" + v.id)
	w.cam.camera.fov = 70
	w.hud.visible = false
	for q: Array in [["a", Vector3(3, .1, -33), .0, PI + .15], ["b", Vector3(30, 1.5, -13), -PI / 2, PI / 2 + .5]]:
		await at(Vector3(q[1].x, w.height(q[1].x, q[1].z) + .1, q[1].z), q[2], q[3], .10)
		await snap("ship_" + q[0])

func _forest() -> void:
	w._asleep = [false, false, false, false]     # nobody about
	for q: Array in [["1_start", 0.0, 0.0, 0.0, -.05], ["2_clearing", 22.0, 0.0, 0.0, -.10], ["3_ditch", 46.0, 0.0, 0.0, -.22], ["4_lift", 77.0, -1.0, 0.0, .02], ["5_bridge", 101.0, 0.0, 0.0, -.20], ["6_far", 126.0, 0.0, 0.0, -.08], ["7_kelp", 150.0, 0.0, .3, -.05], ["8_bell", 187.0, 0.0, -.1, -.02], ["9_back", 20.0, 0.0, PI, -.05]]:
		await at(w.on(q[1], q[2]) + Vector3.UP * .1, PI + q[3], q[3], q[4])
		await ticks(20)
		await snap("forest_" + q[0])

## All four ways from places along the forest, four to a picture; Kit stands aside.
func _forestround() -> void:
	w._asleep = [false, false, false, false]
	for s: float in [4, 28, 47, 60, 77, 98, 133, 160, 196]:
		var sheet := Image.create(1600, 900, false, Image.FORMAT_RGB8)
		for i in 4:
			var yaw := i * PI / 2
			await at(w.on(s, 0) + Vector3.UP * .1, PI + yaw, yaw, -.02 if i else -.10)
			await ticks(12)
			var p := await snap("")
			p.convert(Image.FORMAT_RGB8)
			p.resize(800, 450)
			sheet.blit_rect(p, Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
		sheet.save_png(out + "/round_%03d.png" % s)

func _wrecks() -> void:
	w.near = 0.0
	for e in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()
	w._group.clear()
	for q: Array in [["1_start", w.START, 0.0, .12], ["2_low", Vector3(-3, 3.1, -19.5), -.9, -.12], ["3_ring", Vector3(-1.5, 3.1, -21), PI / 2, .3], ["4_chain", Vector3(-12, 8.1, -24), .5, .15], ["5_mid", Vector3(-19, 13.1, -55), -PI / 2, -.15], ["6_walls", Vector3(-.4, 13.1, -55.8), -PI / 2, -.08], ["6b_second", Vector3(9.6, 13.1, -55.5), -PI / 2 - .25, .1],
			["7_third", Vector3(24, 17.7, -55), .5, -.05], ["8_last", Vector3(23.6, 17.7, -56.8), PI, .3], ["9_top", Vector3(24, 25.1, -38), PI, -.1], ["a_cabin", Vector3(24, 25.1, -25.4), PI, -.25], ["b_view", Vector3(24, 28.5, -24), .47, -.08], ["c_down", Vector3(24, 28.5, -26), .4, -.7]]:
		await at(q[1], q[2] + PI, q[2], q[3])
		w.speech = []
		w._told = []
		await ticks(25)
		await snap("wrecks_" + q[0])

func _wrecksfps() -> void:
	var vp := w.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for q: Array in [[w.START, 0.0], [Vector3(0, 3.1, -20), 0.0], [Vector3(-19, 13.1, -55), -PI / 2], [Vector3(22, 17.7, -58), PI], [Vector3(24, 28.5, -24), .47]]:
		await at(q[0], q[1] + PI, q[1], -.05)
		await ticks(40)
		var t0 := Time.get_ticks_usec()
		var n := 0
		while Time.get_ticks_usec() - t0 < 2000000:
			k.health = 100.0
			k.invuln = 9.0
			await get_tree().process_frame
			n += 1
		print("   visible triangles %d, draws %d" % [RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("   gpu %.1f ms, cpu %.1f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp)])
		print("FPS wrecks %.0v: %.0f, enemies %d, triangles %d, draws %d" % [q[0], n / 2.0, w.foes.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func _forestcoat() -> void:
	w._asleep = [false, false, false, false]
	await at(w.on(30, 0) + Vector3.UP * .1, PI, 1.1, -.10)
	w._spawn_group(0)
	var e: Enemy = w.foes[0]
	e.global_position = w.on(32.6, .2) + Vector3.UP * .1
	e.yaw = 0.0
	e._wait = 9.0
	e.reset_physics_interpolation()
	focus = e
	k.invuln = 99.0
	await ticks(20)
	await strip("coat_sailor", 12, 9, 520)

func _forestlift() -> void:
	w._asleep = [false, false, false, false]
	await at(w.on(82.2, 0) + Vector3.UP * .5, PI, -.75, -.12)
	await tap("light")
	await strip("lift", 12, 14, 700)
	await at(w.on(102, 0) + Vector3.UP * .1, PI, 0.0, -.3)
	Input.action_press("fwd")
	await ticks(76)
	await strip("bridge", 12, 5, 700)
	up()

func _forestbell() -> void:
	w._asleep = [false, false, false, false]
	await at(w.on(14, 0) + Vector3.UP * .1, PI, PI - .5, -.05)
	await tap("ring")
	focus = null
	await strip("ring_strip", 18, 5, 300)
	await at(w.on(14, 0) + Vector3.UP * .1, PI, .25, -.02)
	k.call_.wait = 0.0
	await tap("ring")
	await ticks(110)
	await snap("ring_answer")

func _forestfps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for s: float in [0, 60, 100, 126, 150, 176]:
		k.invuln = 99.0
		await at(w.on(s, 0) + Vector3.UP * .2, PI, 0.0, -.05)
		await ticks(50)
		var slow := 0.0
		var t0 := Time.get_ticks_usec()
		var last := t0
		var n := 0
		while Time.get_ticks_usec() - t0 < 2500000:
			k.health = 100.0
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			slow = maxf(slow, (now - last) / 1000.0)
			last = now
			n += 1
		print("FPS forest %3.0f: %.0f average, slowest frame %.1f ms, enemies %d, triangles %d, draws %d" % [s, n / 2.5, slow, w.foes.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func tap(a: String) -> void:
	Input.action_press(a)
	await ticks(2)
	Input.action_release(a)

## Does the mouse turn the view after everything that takes it away? Needs a real window with focus.
func _turns(what: String) -> void:
	await ticks(20)
	var was: float = w.cam.yaw
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(120, 0)
	e.screen_relative = e.relative
	Input.parse_input_event(e)
	await ticks(3)
	print("MOUSE %s: %s (focus %s, mode %d, turned %.2f)" % [what, "ok" if absf(w.cam.yaw - was) > .2 else "FAIL", get_window().has_focus(), Input.mouse_mode, w.cam.yaw - was])

func _mouse() -> void:
	get_window().grab_focus()
	await ticks(20)
	w.hud.hands_off = false
	if get_tree().has_meta("over"):
		await _turns("after Start over, in " + w.id)
		return
	await _turns("at the start")
	w.hud.show_menu(false)
	await ticks(5)
	print("MOUSE free in the menu: ", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	w.hud._resume()
	await _turns("after the menu")
	k.rewind.start()
	await ticks(30)
	await _turns("after a rewind")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _turns("after losing it in some other way")
	w.hud.show_menu(false)
	await ticks(2)
	get_tree().set_meta("over", true)
	for b: Button in w.hud._menu.find_children("*", "Button", true, false):
		if b.text == "Start over":
			b.pressed.emit()
			b.pressed.emit()
	await ticks(600)

## The muster basin: eight ways from the ring, then the places round it, in one sheet each.
func _basin() -> void:
	Game.story.ring_told = true
	Game.story.ring_won = true
	var views := []
	for i in 8:
		views.append([w.RING + Vector3(0, .1, 0), i * PI / 4, .02])
	await _sheet("basin_ring", views)
	await _sheet("basin_round", [[w.START, 0.0, -.08], [w.BELL + Vector3(-1, .1, 2.5), 0.0, .06], [Vector3(-5, .1, 2.2), PI / 2, .05], [Vector3(-27, 6.1, 2), .3, -.12],
		[Vector3(-26, 6.1, -12.6), -PI / 2 + .2, -.1], [Vector3(-34, .1, -5), .9, .1], [Vector3(16, .1, -5), -PI / 2, -.05], [Vector3(26, .1, 9.5), PI * .8, .02]])
	await at(w.BELL + Vector3(0, .1, 1.4), PI, 0.0, .02)
	var called := [await snap("")]
	w.wave = 7
	w._bell_t = 9.0
	w.use(k)
	await ticks(50)
	called.append(await snap(""))
	k.place(w.RING + Vector3(0, .1, 2))
	k.health = 100.0
	await ticks(200)
	called.append(await snap(""))
	for e: Enemy in w.foes.duplicate():
		e.take_hit(999, 999, e.global_position - e.forward(), 0, false)
	await ticks(25)
	called.append(await snap(""))
	_tile("basin_fight", called)

func _sheet(n: String, views: Array) -> void:
	var shots := []
	for v: Array in views:
		await at(v[0], v[1] + PI, v[1], v[2])
		shots.append(await snap(""))
	_tile(n, shots)

func _tile(n: String, shots: Array) -> void:
	var size := Vector2i(960, 540)
	var all := Image.create(size.x * 2, size.y * ceili(shots.size() / 2.0), false, shots[0].get_format())
	for i in shots.size():
		shots[i].resize(size.x, size.y)
		all.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % 2 * size.x, i / 2 * size.y))
	all.save_png(out + "/" + n + ".png")

## Frame rate, triangles and draw calls in the middle of the largest wave, looking each way.
func _basinfps() -> void:
	await at(w.RING + Vector3(0, .1, 4), PI, 0.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	w.wave = 7
	w._call_watch()
	for i in 8:
		w.cam.yaw = i * PI / 4
		w.cam.snap()
		await ticks(20)
		var n := 0
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < 1000000:
			k.health = 100.0
			await get_tree().process_frame
			n += 1
		print("BASIN yaw %d: %d fps, %d triangles, %d draw calls" % [i * 45, n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for l in w.find_children("*", "DirectionalLight3D", true, false):
		l.shadow_enabled = false
	await ticks(10)
	print("BASIN without shadows: %d triangles, %d draw calls" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

## The view all round from every ship and stage, on sheets of four.
func _wrecksround() -> void:
	w.near = 0.0
	Game.story.hook = true
	w._take_hook()
	for e in w.foes.duplicate():
		e.queue_free()
	w.foes.clear()
	w._group.clear()
	for q: Array in [["start", w.START], ["low", Vector3(-1.5, 3.1, -21)], ["cabin", Vector3(-12, 8.1, -24)], ["stage1", w.STAGES[0] + Vector3.UP * .1], ["stage2", w.STAGES[1] + Vector3.UP * .1], ["mid", Vector3(-8, 13.1, -54.5)], ["walls", Vector3(11, 13.1, -55.5)], ["third", Vector3(23, 17.7, -59.5)], ["catch", Vector3(20, 17.1, -49)], ["top", Vector3(24, 25.1, -37)], ["lookout", Vector3(24, 28.5, -24)]]:
		if only.size() > 1 and q[0] not in only:
			continue
		var sheet: Image
		for i in 4:
			await at(q[1], PI + i * PI / 2, i * PI / 2, -.05)
			w.speech = []
			await ticks(20)
			var f := await snap("")
			f.resize(800, 450)
			if sheet == null:
				sheet = Image.create(1600, 900, false, f.get_format())
			sheet.blit_rect(f, Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
		sheet.save_png(out + "/round_" + q[0] + ".png")

## The film:  shots <folder> opening      two moments of every picture, and the end of the last
func _opening() -> void:
	w.hud.show_menu(true)
	var f: Opening = w.film()
	await get_tree().create_timer(.4, true).timeout
	await snap("film_title")
	w.hud._resume()
	for i in Opening.SHOTS.size():
		for u: float in [.35, .9]:
			f.t = Opening.SHOTS[i][0] * u
			f._flash = 0.0
			if i == 3 and u < .5:
				f.t = 3.4
			await ticks(12)
			await snap("film_%d%s" % [i, "a" if u < .5 else "b"])
		f.next()
	await ticks(10)
	await snap("film_end")

func _villagelessons() -> void:
	w.lesson.on = true
	await at(Vector3(13.5, 8.1, 0), -PI / 2, PI / 2, -.18)
	await snap("lesson_look")
	w.lesson.learn("look")
	await ticks(10)
	await snap("lesson_learned")
	w.lesson.learn("move")
	await at(Vector3(-20.2, 8.1, -5.6), PI / 2, -PI / 2, -.05)
	await ticks(90)
	await snap("lesson_jump")
	w.lesson.learn("jump")
	await at(Vector3(-16, 9.4, -6.9), PI / 2, -PI / 2, .05)
	await ticks(90)
	await snap("lesson_ledge")
	w.hud.show_menu(false)
	await get_tree().create_timer(.3, true).timeout
	await snap("lesson_menu")
	w.hud._resume()

func _forestlessons() -> void:
	w.lesson.on = true
	Game.story = {"l_look": true, "l_move": true, "l_roll": true, "l_sprint": true, "l_ring": true}
	await at(w.on(28.0, 0.0) + Vector3.UP * .1, PI, 0.0, -.10)
	w.foes[0]._aware = true
	for q: Array in [["strike", 200, ""], ["dodge", 900, "dodge"], ["parry", 900, "parry"]]:
		for i in q[1]:
			await get_tree().process_frame
			if q[2] and w.foes[0].state == ("tell" if q[2] == "dodge" else "windup") and w.foes[0].t > .35 and w.lesson.now == q[0]:
				await snap("lesson_%s_sign" % q[0])
			if q[2] and w.lesson.holding == q[2] or not q[2] and w.lesson.now == q[0] and i > 90:
				break
		for i in 5:
			await get_tree().process_frame
		await snap("lesson_" + q[0])
		w.lesson.learn(q[0])
		if q[0] == "strike":
			w.lesson.learn("heavy")
		else:
			Input.action_press("dash" if q[0] == "dodge" else "parry")
			for i in 20:
				await get_tree().process_frame
			up()
			await snap("lesson_%s_done" % q[0])

## The clocks: a hit, going back, just filled, none left.
func _rewinding() -> void:
	await at(w.START, PI, 0.0, -.10)
	await ticks(150)
	k.charges = 2.4
	k.take_hit(35, k.global_position + Vector3.FORWARD, false)
	await ticks(30)
	await snap("rewind_hit")
	Input.action_press("rewind")
	await ticks(45)
	await snap("rewind_back")
	Input.action_release("rewind")
	await ticks(8)
	await snap("rewind_after")
	await ticks(200)
	k.charges = 1.995
	await ticks(20)
	await snap("rewind_filled")
	k.charges = .6
	await ticks(5)
	Input.action_press("rewind")
	await ticks(5)
	Input.action_release("rewind")
	await snap("rewind_empty")
	k.health = 45.0
	Game.story = {"l_look": true, "l_move": true, "l_rewind": true}
	w.lesson.on = true
	await ticks(200)
	await snap("broth_lesson")
	k.broth = 0
	await ticks(2)
	Input.action_press("broth")
	await ticks(4)
	Input.action_release("broth")
	await snap("broth_none")

## Two moments of every picture of a film.
func _film(f: Film, n: String) -> void:
	w.add_child(f)
	await _pictures(f, n)

func _pictures(f: Film, n: String) -> void:
	for i in f.shots.size():
		for u: float in [.30, .85]:
			if not is_instance_valid(f) or f.shot != i:
				return
			f.t = f.shots[i][0] * u
			for q in 4:
				await get_tree().process_frame
			await snap("%s_%d%s" % [n, i, "a" if u < .5 else "b"])
		if is_instance_valid(f) and f.shot == i:
			f.next()
	for i in 12:
		await get_tree().process_frame

func _villagenew() -> void:
	await at(Vector3(4, .1, -5.5), PI + .3, .3, .0)
	await ticks(30)
	await snap("sword_breach")
	await at(Vector3(-15.0, 4.1, -1.8), -PI / 2, PI / 2, -.1)
	await _film(Gifts.Sword.new(), "sword")
	w.lesson.on = true
	Game.story.merge({"l_look": true, "l_move": true, "l_jump": true, "l_ledge": true, "l_roll": true})
	await at(w.FLOAT + Vector3(1.4, -1.1, 0), -PI / 2, PI / 2 + .3, -.1)
	await snap("sword_float")
	Input.action_press("light")
	await ticks(14)
	await snap("sword_strike")
	up()
	Game.story.merge({"l_strike": true, "l_heavy": true})
	for q: Array in [["tell", "dodge"], ["windup", "parry"]]:
		for i in 900:
			await get_tree().process_frame
			if w._float.state == q[0] and w._float.t > .4:
				break
		await snap("sword_sign_" + q[1])
		for i in 900:
			await get_tree().process_frame
			if w.lesson.holding:
				break
		await snap("sword_hold_" + q[1])
		w.lesson.learn(q[1])
		w.lesson._let_go()

func _forestnew() -> void:
	w._asleep = [false, false, false, false]
	Game.story.sword = true
	await at(w.on(100.0, 0.0) + Vector3.UP * .1, PI, 0.0, -.15)
	Input.action_press("fwd")
	for i in 400:
		await get_tree().process_frame
		if w.hud.film:
			break
	up()
	await _pictures(w.hud.film, "rewind")
	await get_tree().create_timer(.9, true, false, true).timeout
	await snap("rewind_hold")

func _wreckhook() -> void:
	w._take_hook()
	await at(w.HOOK_AT + Vector3(.3, .1, .3), PI, 0.0, -.1)
	await _film(Gifts.Hook.new(), "hook")

## The net float meeting Kit, from the side: standing, rolling under the red sign, parrying under the gold one.
func _villagefloat() -> void:
	var f: NetFloat = w._float
	for q: Array in [["bump", "tell", ""], ["roll", "tell", "dash"], ["parry", "windup", "parry"]]:
		await at(w.FLOAT + Vector3(1.4, -1.3, 0), -PI / 2, 0.0, -.05)
		f._off = Vector2.ZERO
		f._speed = Vector2.ZERO
		f._swing = []
		f.touched = -1.0
		f._sign_t = 0.0
		f._to(q[1])
		var due: float = NetFloat.HITS[q[1]]
		while f._sign_t < due - (.22 if q[2] == "dash" else .10):
			await get_tree().physics_frame
		if q[2]:
			Input.action_press(q[2])
		while f._sign_t < due and f.touched < 0.0:
			await get_tree().physics_frame
		await snap("float_%s_0" % q[0])
		await ticks(6)
		await snap("float_%s_1" % q[0])
		up()
		await ticks(50)
