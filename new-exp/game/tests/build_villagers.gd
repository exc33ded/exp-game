extends SceneTree
## Makes the light villager scenes in models/villagers from the free packs (sources: models/LICENCES.md).
##   godot --headless --path . --import                                        once, for the pictures
##   godot --headless --path . -s res://tests/build_villagers.gd -- <folder with the unpacked packs>
## Every person: outfit + the head of the base body + hair, one skeleton, about 6000 triangles instead of 30000.

const OUT := "res://models/villagers/"
# outfit, hair, dye of the cloth, hair colour, skin tint, parts left out, share of the triangles kept
const FOLK := {
	"osk": ["Male_Peasant", ["Hair_SimpleParted", "Hair_Beard"], "#7f9ab8", "#8d8a84", "#c9a58c", []],
	"hesper": ["Female_Ranger", ["Hair_Buns"], "#b98fc0", "#2a1d1a", "#8a6a58", ["Hood", "Pauldron", "Belt"]],
	"marrin": ["Female_Peasant", ["Hair_BuzzedFemale"], "#c98468", "#3a2018", "#6f5040", []],
	"constance": ["Female_Peasant", ["Hair_Long"], "#8d92a8", "#cfccc4", "#d8b8a0", []],
	"pim": ["Male_Peasant", ["Hair_SimpleParted"], "#d8b04a", "#7a3f1e", "#d2ab90", []],
	"man": ["Male_Peasant", ["Hair_Buzzed"], "#8fae9a", "#1c1716", "#7a5a48", []],
	"woman": ["Female_Peasant", ["Hair_Buns"], "#c2a878", "#54301c", "#b08a72", []],
}
const CLIPS := ["Idle_Loop", "Idle_Talking_Loop", "Fixing_Kneeling", "Sitting_Idle_Loop", "Sitting_Talking_Loop", "Interact"]

func _init() -> void:
	var from: String = OS.get_cmdline_user_args()[0] + "/"
	_clips(from + "anims/ual.glb")
	for n: String in FOLK:
		_person(n, FOLK[n], from)
	quit()

func _load(path: String) -> Node3D:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	d.append_from_file(path, s)
	return d.generate_scene(s)

func _clips(path: String) -> void:
	var s := _load(path)
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var out := AnimationLibrary.new()
	for c: String in CLIPS:
		var a: Animation = ap.get_animation(c).duplicate()
		for t in range(a.get_track_count() - 1, -1, -1):
			var b := String(a.track_get_path(t).get_concatenated_subnames())
			# turning only, and the height of the hips: each person keeps their own proportions
			if a.track_get_type(t) == Animation.TYPE_SCALE_3D or (a.track_get_type(t) == Animation.TYPE_POSITION_3D and b != "pelvis"):
				a.remove_track(t)
			else:
				a.track_set_path(t, NodePath("Skeleton3D:" + b))
		a.loop_mode = Animation.LOOP_LINEAR
		out.add_animation(c, a)
	print("clips ", error_string(ResourceSaver.save(out, OUT + "clips.res", ResourceSaver.FLAG_COMPRESS)))
	s.free()

func _person(n: String, f: Array, from: String) -> void:
	var sex := "Male" if f[0].begins_with("Male") else "Female"
	var root := Node3D.new()
	root.name = n
	var sk: Skeleton3D
	var tris := 0
	var files := ["outfits/x/Outfits/%s.gltf" % f[0], "base/x/all/Superhero_%s_FullBody.gltf" % sex]
	for h: String in f[1]:
		files.append("base/x/all/%s.gltf" % h)
	var by := {}     # material: SurfaceTool-ready pieces
	for file: String in files:
		var s := _load(from + file)
		var own: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		if sk == null:
			sk = Skeleton3D.new()
			sk.name = "Skeleton3D"
			for b in own.get_bone_count():
				sk.add_bone(own.get_bone_name(b))
			for b in own.get_bone_count():
				sk.set_bone_parent(b, own.get_bone_parent(b))
				sk.set_bone_rest(b, own.get_bone_rest(b))
			sk.reset_bone_poses()
			root.add_child(sk)
			sk.owner = root
		for g: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			if f[5].any(func(x): return x in String(g.name)):
				continue
			for i in g.mesh.get_surface_count():
				var a := g.mesh.surface_get_arrays(i)
				var m: String = g.mesh.surface_get_material(i).resource_name
				var per: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
				var map := []
				for b in g.skin.get_bind_count():
					var bn := String(g.skin.get_bind_name(b))
					map.append(sk.find_bone(bn if bn else own.get_bone_name(g.skin.get_bind_bone(b))))
				assert(-1 not in map)
				# bring the piece into the rest position of the shared skeleton, so that all pieces use one skin
				var fix := []
				for b in map.size():
					fix.append(sk.get_bone_global_rest(map[b]) * g.skin.get_bind_pose(b))
				var bare := "Superhero" in m
				var pts := PackedVector3Array()
				var nrm := PackedVector3Array()
				var bones := PackedInt32Array()
				var wts := PackedFloat32Array()
				var on := PackedFloat32Array()
				for v in a[Mesh.ARRAY_VERTEX].size():
					var p := Vector3.ZERO
					var q := Vector3.ZERO
					var best := []
					var head := 0.0
					for j in per:
						var wt: float = a[Mesh.ARRAY_WEIGHTS][v * per + j]
						var b: int = a[Mesh.ARRAY_BONES][v * per + j]
						if wt <= 0.0:
							continue
						p += (fix[b] * a[Mesh.ARRAY_VERTEX][v]) * wt
						q += (fix[b].basis * a[Mesh.ARRAY_NORMAL][v]) * wt
						best.append([wt, map[b]])
						if sk.get_bone_name(map[b]).to_lower() in ["head", "neck_01"]:
							head += wt
					best.sort_custom(func(x, y): return x[0] > y[0])
					best = best.slice(0, 4)
					var sum := 0.0
					for x: Array in best:
						sum += x[0]
					for j in 4:
						bones.append(best[j][1] if j < best.size() else 0)
						wts.append(best[j][0] / sum if j < best.size() else 0.0)
					pts.append(p)
					nrm.append(q.normalized())
					on.append(head)
				var ix := PackedInt32Array()
				var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for t in range(0, old.size(), 3):
					if not bare or on[old[t]] > .35:
						ix.append_array([old[t], old[t + 1], old[t + 2]])
				by.get_or_add(m, []).append([pts, nrm, a[Mesh.ARRAY_TEX_UV], bones, wts, ix])
		s.free()
	var mesh := ArrayMesh.new()
	for m: String in by:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := 0
		for d: Array in by[m]:
			for v in d[0].size():
				st.set_normal(d[1][v])
				st.set_uv(d[2][v] if d[2] else Vector2.ZERO)
				st.set_bones(d[3].slice(v * 4, v * 4 + 4))
				st.set_weights(d[4].slice(v * 4, v * 4 + 4))
				st.add_vertex(d[0][v])
			for i: int in d[5]:
				st.add_index(base + i)
			base += d[0].size()
		var count := 0
		for d: Array in by[m]:
			count += d[5].size()
		var share := .28 if "Peasant" in m or "Ranger" in m else .5 if "Superhero" in m else .3 if "Eye" in m else .4
		var less := st.generate_lod(.02, int(count * share / 3) * 3)
		# rebuild with only the points that are still used
		var arr := st.commit_to_arrays()
		var pos := {}
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in less:
			if i not in pos:
				pos[i] = pos.size()
				out.set_normal(arr[Mesh.ARRAY_NORMAL][i])
				out.set_uv(arr[Mesh.ARRAY_TEX_UV][i])
				out.set_bones(arr[Mesh.ARRAY_BONES].slice(i * 4, i * 4 + 4))
				out.set_weights(arr[Mesh.ARRAY_WEIGHTS].slice(i * 4, i * 4 + 4))
				out.add_vertex(arr[Mesh.ARRAY_VERTEX][i])
		for i in less:
			out.add_index(pos[i])
		out.commit(mesh)
		tris += less.size() / 3
		var mat := StandardMaterial3D.new()
		mat.resource_name = m
		mat.roughness = .92
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED if "Hair" in m or "Peasant" in m or "Ranger" in m else BaseMaterial3D.CULL_BACK
		var pic := "eye" if "Eye" in m else "hair_1" if "Hair_1" in m else "hair_2" if "Hair" in m else "cloth_peasant" if "Peasant" in m else "cloth_ranger" if "Ranger" in m else "skin_" + sex[0].to_lower() if "Superhero" in m else ""
		if pic:
			mat.albedo_texture = load(OUT + pic + ".png")
		var skin := Color(f[4])
		mat.albedo_color = Color(f[3]) if "Hair" in m else Color(f[2]) if "cloth" in pic else Color.WHITE if pic == "eye" else skin * 1.35 if pic else skin * Color(.83, .59, .42)
		mat.albedo_color.a = 1.0
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = sk.create_skin_from_rest_transforms()
	sk.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")
	var ps := PackedScene.new()
	ps.pack(root)
	print(n, "  ", tris, " triangles, ", mesh.get_surface_count(), " surfaces  ", error_string(ResourceSaver.save(ps, OUT + n + ".scn", ResourceSaver.FLAG_COMPRESS)))
	root.free()
