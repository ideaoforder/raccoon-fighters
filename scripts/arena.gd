class_name Arena
extends Node3D
## The fighting ring in the backyard at dusk. Just scenery: Match keeps fighters inside RING.

const RING := 7.5  ## radius of the ring, in meters
const HALF := 13.0  ## the fence is this far out

var _rng := RandomNumberGenerator.new()
var _materials := {}


func _ready() -> void:
	_rng.seed = 7
	_sky()
	_ground()
	_fence()
	_house()
	_ring()
	# Dark woods past the fence.
	for i in 34:
		var a := _rng.randf_range(0, TAU)
		var spot := Vector3(sin(a), 0, cos(a)) * _rng.randf_range(23, 30)
		if spot.z > -15.0 or absf(spot.x) > 12.0:
			_tree(spot, _rng.randf_range(1.3, 2.0))
	_string_lights()


func _sky() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("2a2358")
	sky_material.sky_horizon_color = Color("f08a6a")
	sky_material.sky_curve = 0.22
	sky_material.ground_horizon_color = Color("c8707a")
	sky_material.ground_bottom_color = Color("2a2358")
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9a6cf")
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color("9a7390")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 1.5, 0)
	sun.light_color = Color("ffdcb8")
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	# A big square moon.
	var moon := _box(Vector3(-22, 34, -62), Vector3(8, 8, 0.5), null)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("fff2d0")
	glow.disable_fog = true
	moon.material_override = glow
	moon.rotation.z = 0.2


func _ground() -> void:
	# In tiles, because each mesh can only be lit by a few fireballs at a time.
	var grass := _pixels(Color("4a7f4c"), 0.1)
	for x in 6:
		for z in 6:
			_box(Vector3(-12.5 + x * 5, -0.5, -12.5 + z * 5), Vector3(5, 1, 5), grass)
	_box(Vector3(0, -0.56, 0), Vector3(90, 1, 90), _pixels(Color("35603f"), 0.12))
	# Tufts of grass.
	var tuft := BoxMesh.new()
	tuft.size = Vector3(0.07, 0.3, 0.07)
	tuft.material = _pixels(Color("6aa552"), 0.1)
	var spots: Array[Transform3D] = []
	for i in 320:
		var at := Vector3(_rng.randf_range(-HALF, HALF), 0.1, _rng.randf_range(-HALF, HALF))
		if at.length() < RING + 1.3:
			continue
		for j in 3:
			var lean := Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)))
			spots.append(Transform3D(lean, at + Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))))
	_many(tuft, spots)


func _fence() -> void:
	var plank := BoxMesh.new()
	plank.size = Vector3(0.44, 2.4, 0.1)
	plank.material = _pixels(Color("8d7560"), 0.08)
	var wall := HALF + 0.3
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var spots: Array[Transform3D] = []
		for i in 54:
			var at := Vector3(-wall + 0.25 + i * 0.5, 1.15 + _rng.randf_range(-0.08, 0.08), -wall)
			spots.append(Transform3D(turn, turn * at))
		_many(plank, spots)
		for y: float in [0.6, 1.8]:
			var rail := _box(turn * Vector3(0, y, -wall + 0.1), Vector3(wall * 2, 0.16, 0.1), _pixels(Color("6f5a48"), 0.1))
			rail.basis = turn


func _house() -> void:
	var wall := _pixels(Color("b9a6c4"), 0.06)
	var trim := _pixels(Color("efe6f2"), 0.04)
	_box(Vector3(2, 3, -23), Vector3(17, 7, 7), wall)
	# Roof, in steps.
	for i in 6:
		_box(Vector3(2, 6.8 + i * 0.7, -23), Vector3(18.6, 0.7, 8.6 - i * 1.45), _pixels(Color("6b3f52"), 0.14))
	_box(Vector3(8, 10.4, -23), Vector3(1.4, 3.5, 1.4), _pixels(Color("8c4b45"), 0.16))
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color("ffd98a")
	for x: float in [-3.5, 2.0, 7.5]:
		_box(Vector3(x, 4.6, -19.5), Vector3(2.3, 2.1, 0.15), trim)
		_box(Vector3(x, 4.6, -19.4), Vector3(1.9, 1.7, 0.15), lit)
		_box(Vector3(x, 4.6, -19.3), Vector3(0.14, 1.7, 0.15), trim)
		_box(Vector3(x, 4.6, -19.3), Vector3(1.9, 0.14, 0.15), trim)


## A round sandy floor with a stone edge and lanterns.
func _ring() -> void:
	var tile := BoxMesh.new()
	tile.size = Vector3(0.5, 0.06, 0.5)
	tile.material = _pixels(Color("a78a6a"), 0.07)
	var stone := BoxMesh.new()
	stone.size = Vector3(0.62, 0.32, 0.5)
	stone.material = _pixels(Color("8b88a0"), 0.1)
	var tiles: Array[Transform3D] = []
	for x in range(-18, 18):
		for z in range(-18, 18):
			var at := Vector3(x * 0.5 + 0.25, 0.0, z * 0.5 + 0.25)
			if at.length() < RING + 0.7:
				tiles.append(Transform3D(Basis.IDENTITY, at))
	_many(tile, tiles)
	var stones: Array[Transform3D] = []
	for i in 80:
		var a := i * TAU / 80.0
		var at := Vector3(sin(a), 0, cos(a)) * (RING + 0.8) + Vector3(0, _rng.randf_range(0.06, 0.16), 0)
		stones.append(Transform3D(Basis(Vector3.UP, a + _rng.randf_range(-0.1, 0.1)), at))
	_many(stone, stones)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffd98a")
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		var at := Vector3(sin(a), 0, cos(a)) * (RING + 1.5)
		_box(at + Vector3(0, 0.8, 0), Vector3(0.18, 1.6, 0.18), _pixels(Color("5d4438"), 0.1))
		_box(at + Vector3(0, 1.75, 0), Vector3(0.34, 0.4, 0.34), glow)
		_box(at + Vector3(0, 2.0, 0), Vector3(0.46, 0.1, 0.46), _pixels(Color("3c3244"), 0.08))


func _tree(at: Vector3, size: float) -> void:
	var bark := _pixels(Color("6b4a3a"), 0.14)
	var leaf := _pixels(Color("2f5a4c"), 0.16)
	_box(at + Vector3(0, 1.5, 0) * size, Vector3(0.7, 3, 0.7) * size, bark)
	for layer: Array in [[3.4, 3.2, 1.3], [4.5, 2.4, 1.1], [5.4, 1.3, 0.9]]:
		_box(at + Vector3(0, layer[0], 0) * size, Vector3(layer[1], layer[2], layer[1]) * size, leaf)


func _string_lights() -> void:
	var bulb_colors := [Color("ffe08a"), Color("ff9a7a"), Color("8ad8ff"), Color("b6ff9a")]
	for k in 26:
		var t := k / 25.0
		var droop := absf(sin(t * PI * 4.0)) * 0.7
		var bulb := StandardMaterial3D.new()
		bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bulb.albedo_color = bulb_colors[k % 4]
		_box(Vector3(lerpf(-HALF, HALF, t), 3.3 - droop, -HALF), Vector3.ONE * 0.18, bulb)


# --- Building blocks ----------------------------------------------------------

func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
	return mesh


func _many(mesh: Mesh, spots: Array[Transform3D]) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	add_child(node)


## A speckled, blocky material: 16 pixels to the meter, same as the models.
func _pixels(color: Color, speckle: float) -> StandardMaterial3D:
	var key := "%s/%s" % [color.to_html(), speckle]
	if _materials.has(key):
		return _materials[key]
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for x in 32:
		for y in 32:
			image.set_pixel(x, y, color * (1.0 + _rng.randf_range(-speckle, speckle)))
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.5
	m.roughness = 1.0
	m.metallic_specular = 0.1
	_materials[key] = m
	return m
