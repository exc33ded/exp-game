extends World
## A plain white room with one lane for each move. Only for the video (tests/reel.gd, part "white").

const DEEP := 40.0          # from lane to lane, along z
var floor_mat: StandardMaterial3D
var block_mat: StandardMaterial3D
var teal := _flat(Color("#2b8f89"))
var paint := _flat(Color("#e8862e"))

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = .9
	return m

func _grid(line: Color, fill: Color) -> StandardMaterial3D:
	var i := Image.create(128, 128, false, Image.FORMAT_RGB8)
	i.fill(fill)
	i.fill_rect(Rect2i(0, 0, 128, 2), line)
	i.fill_rect(Rect2i(0, 0, 2, 128), line)
	i.generate_mipmaps()
	var m := _flat(Color.WHITE)
	m.albedo_texture = ImageTexture.create_from_image(i)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * .5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _ready() -> void:
	id = "white"
	materials()
	floor_mat = _grid(Color("#8f9ea4"), Color("#c3cbce"))
	block_mat = _grid(Color("#8a9ba1"), Color("#b9c4c8"))
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#f3f6f7")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#e6eef2")
	_env.ambient_light_energy = .42
	_env.fog_enabled = true
	_env.fog_light_color = Color("#f3f6f7")
	_env.fog_density = .012
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = .42
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	add_child(sun)
	var ring := Node3D.new()
	add_child(ring)
	for l in 11:
		if l == 7:              # the pool: x -4 to 12, 14 wide
			for r: Array in [[-54, 0, 100, 40], [62, 0, 100, 40], [4, -13.5, 16, 13], [4, 13.5, 16, 13]]:
				_solid(Vector3(r[0], -2, l * DEEP + r[1]), Vector3(r[2], 4, r[3]), floor_mat)
			_solid(Vector3(4, -4.5, l * DEEP), Vector3(18, 1, 16), block_mat)
			var w := MeshInstance3D.new()
			w.mesh = BoxMesh.new()
			w.mesh.size = Vector3(16, .02, 14)
			w.position = Vector3(4, -.25, l * DEEP)
			var wm := _flat(Color(.35, .75, .82, .45))
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = .1
			w.material_override = wm
			add_child(w)
			continue
		var b := _solid(Vector3(0, -.5, l * DEEP), Vector3(200 if l != 8 else 60, 1, DEEP), floor_mat)
		if l == 8:
			b.reparent(ring)
	# jumping
	_block(Vector3(-3, 0, 40), Vector3(1.2, 1.1, 5))
	_block(Vector3(3, 0, 40), Vector3(3, 1.5, 5))
	_block(Vector3(9.5, 0, 40), Vector3(4, 2.8, 5))
	# a jump and a somersault
	_block(Vector3(-8, 0, 80), Vector3(14, 3, 5))
	_block(Vector3(13.6, 0, 80), Vector3(14, 3, 5))
	# rolling under
	_solid(Vector3(0, 1.75, 120), Vector3(.8, 1.2, 6), teal)
	for z in [-3.2, 3.2]:
		_solid(Vector3(0, 1.2, 120 + z), Vector3(.8, 2.4, .5), block_mat)
	# edges
	_block(Vector3(5, 0, 160), Vector3(10, 3.4, 6))
	_block(Vector3(8, 0, 160), Vector3(4, 6.6, 6))
	# the wall run
	_block(Vector3(-7, 0, 200), Vector3(14, 4, 5))
	_block(Vector3(17, 0, 200), Vector3(14, 4, 5))
	var wall := _solid(Vector3(5, 5, 202.2), Vector3(9.6, 10, .4), block_mat)
	wall.add_to_group("wallrun")
	for y in [4.6, 6.4]:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = Vector3(9.6, .22, .02)
		m.position = Vector3(5, y, 201.99)
		m.material_override = paint
		add_child(m)
	# the rope
	_block(Vector3(-7, 0, 240), Vector3(14, 4, 5))
	_block(Vector3(36, 0, 240), Vector3(14, 10, 6))
	for p in RINGS:
		_hook_ring(p)
	# rewind
	_block(Vector3(-7, 0, 360), Vector3(14, 4, 5))
	_block(Vector3(18, 0, 360), Vector3(12, 4, 5))
	populate(Vector3(0, .1, 0), PI / 2)
	navigate(ring)

const RINGS := [Vector3(8, 10, 240), Vector3(17, 12, 240), Vector3(26, 12.4, 240)]

## A block with a coloured top edge, standing on the floor.
func _block(at: Vector3, size: Vector3) -> void:
	_solid(at + Vector3.UP * size.y / 2, size, block_mat)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = Vector3(size.x + .04, .12, size.z + .04)
	m.position = at + Vector3.UP * (size.y - .055)
	m.material_override = teal
	add_child(m)

func water_at(p: Vector3) -> float:
	return -.25 if p.x > -4 and p.x < 12 and absf(p.z - 280) < 7 else -999.0

func height(x: float, z: float) -> float:
	return -4.0 if x > -4 and x < 12 and absf(z - 280) < 7 else 0.0

func place() -> String:
	return "The white room"

func goal() -> String:
	return "Every move, one by one"
