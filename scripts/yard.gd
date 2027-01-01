class_name Yard
extends Node3D
## The backyard arena at dusk: fence, house, trees, things to hide behind,
## and the trash cans that rivals hop out of.

const HALF := 15.0  ## the yard goes from -15 to 15 each way

## Trash cans: [x, z]
const CANS := [[-12, -12], [12, -12], [-13, 3], [13, 5], [-5, -13.5], [6, -13.5], [-10, 13], [10, 13]]
## Crates to hide behind and jump on: [x, z, size, turn in degrees]
const CRATES := [[-5, -3, 1.4, 12], [-6.3, -2.2, 1.0, 40], [6, -5, 1.4, -20], [5, 5, 1.2, 30], [-7, 7, 1.4, 5], [-7, 7, 0.9, 30]]
## Trees inside the fence: [x, z]
const TREES := [[-10, -6], [10, -1], [3, 11]]

var can_tops: Array[Vector3] = []

var _lids: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _materials := {}


func _ready() -> void:
	_rng.seed = 7
	_sky()
	_ground()
	_fence()
	_house()
	_trash_cans()
	for c: Array in CRATES:
		var size: float = c[2]
		var y := size / 2.0
		if size < 1.0:
			y += 1.4  # the little one is stacked on a big one
		_crate(Vector3(c[0], y, c[1]), size, deg_to_rad(c[3]))
	_picnic_table(Vector3(0.5, 0, -8))
	for t: Array in TREES:
		_tree(Vector3(t[0], 0, t[1]), 1.0, true)
	# Dark woods past the fence.
	for i in 34:
		var a := _rng.randf_range(0, TAU)
		var spot := Vector3(sin(a), 0, cos(a)) * _rng.randf_range(23, 30)
		if spot.z > -15.0 or absf(spot.x) > 12.0:
			_tree(spot, _rng.randf_range(1.3, 2.0), false)
	_string_lights()


## A trash can lid rattles and flips open; returns where the raccoon pops out.
func open_can(index: int) -> Vector3:
	var lid := _lids[index]
	var tween := create_tween()
	for i in 4:
		tween.tween_property(lid, "rotation:z", 0.16 * (1 if i % 2 == 0 else -1), 0.07)
	tween.tween_property(lid, "rotation:z", 1.9, 0.12)
	tween.tween_interval(0.9)
	tween.tween_property(lid, "rotation:z", 0.0, 0.2)
	return can_tops[index]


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
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color("9a7390")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.7, 0)
	sun.light_color = Color("ffdcb8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	# A big square moon.
	var moon := _box(Vector3(-22, 34, -62), Vector3(8, 8, 0.5), null, false)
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
			_box(Vector3(-12.5 + x * 5, -0.5, -12.5 + z * 5), Vector3(5, 1, 5), grass, false)
	_solid(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_box(Vector3(0, -0.56, 0), Vector3(90, 1, 90), _pixels(Color("35603f"), 0.12), false)
	# Tufts of grass.
	var tuft := BoxMesh.new()
	tuft.size = Vector3(0.07, 0.3, 0.07)
	tuft.material = _pixels(Color("6aa552"), 0.1)
	var spots: Array[Transform3D] = []
	for i in 260:
		var at := Vector3(_rng.randf_range(-HALF, HALF), 0.1, _rng.randf_range(-HALF, HALF))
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
		for i in 62:
			var at := Vector3(-wall + 0.25 + i * 0.5, 1.15 + _rng.randf_range(-0.08, 0.08), -wall)
			spots.append(Transform3D(turn, turn * at))
		_many(plank, spots)
		for y: float in [0.6, 1.8]:
			var rail := _box(turn * Vector3(0, y, -wall + 0.1), Vector3(wall * 2, 0.16, 0.1), _pixels(Color("6f5a48"), 0.1), false)
			rail.basis = turn
		# Taller than it looks, so nobody hops out.
		var body := _solid(turn * Vector3(0, 4, -wall), Vector3(wall * 2 + 1, 8, 0.4))
		body.basis = turn


func _house() -> void:
	var wall := _pixels(Color("b9a6c4"), 0.06)
	var trim := _pixels(Color("efe6f2"), 0.04)
	_box(Vector3(2, 3, -23), Vector3(17, 7, 7), wall, false)
	# Roof, in steps.
	for i in 6:
		_box(Vector3(2, 6.8 + i * 0.7, -23), Vector3(18.6, 0.7, 8.6 - i * 1.45), _pixels(Color("6b3f52"), 0.14), false)
	_box(Vector3(8, 10.4, -23), Vector3(1.4, 3.5, 1.4), _pixels(Color("8c4b45"), 0.16), false)
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color("ffd98a")
	for x: float in [-3.5, 2.0, 7.5]:
		_box(Vector3(x, 4.6, -19.5), Vector3(2.3, 2.1, 0.15), trim, false)
		_box(Vector3(x, 4.6, -19.4), Vector3(1.9, 1.7, 0.15), lit, false)
		_box(Vector3(x, 4.6, -19.3), Vector3(0.14, 1.7, 0.15), trim, false)
		_box(Vector3(x, 4.6, -19.3), Vector3(1.9, 0.14, 0.15), trim, false)


func _trash_cans() -> void:
	var metal := _pixels(Color("8d97a6"), 0.08)
	var dark := _pixels(Color("6a7382"), 0.08)
	for c: Array in CANS:
		var at := Vector3(c[0], 0, c[1])
		_box(at + Vector3(0, 0.55, 0), Vector3(0.95, 1.1, 0.95), metal, true)
		for y: float in [0.25, 0.8]:
			_box(at + Vector3(0, y, 0), Vector3(1.02, 0.1, 1.02), dark, false)
		var hinge := Node3D.new()
		hinge.position = at + Vector3(-0.5, 1.12, 0)
		add_child(hinge)
		var lid := _box(Vector3(0.5, 0.07, 0), Vector3(1.1, 0.14, 1.1), dark, false)
		var handle := _box(Vector3(0.5, 0.19, 0), Vector3(0.35, 0.1, 0.12), metal, false)
		lid.reparent(hinge, false)
		handle.reparent(hinge, false)
		_lids.append(hinge)
		can_tops.append(at + Vector3(0, 1.3, 0))


func _crate(at: Vector3, size: float, turn: float) -> void:
	var box := _box(at, Vector3.ONE * size, _pixels(Color("a98a62"), 0.07), true)
	box.rotation.y = turn
	var trim := _pixels(Color("8a5c36"), 0.1)
	var edge := size / 2.0
	for x: float in [-edge, edge]:
		for z: float in [-edge, edge]:
			_box(Vector3(x, 0, z) * 0.97, Vector3(0.16, size * 1.03, 0.16), trim, false).reparent(box, false)
	for y: float in [-edge, edge]:
		for s: float in [-edge, edge]:
			_box(Vector3(0, y, s) * 0.97, Vector3(size, 0.16, 0.16), trim, false).reparent(box, false)
			_box(Vector3(s, y, 0) * 0.97, Vector3(0.16, 0.16, size), trim, false).reparent(box, false)


func _picnic_table(at: Vector3) -> void:
	var wood := _pixels(Color("a65b45"), 0.12)
	_box(at + Vector3(0, 0.85, 0), Vector3(3.2, 0.14, 1.3), wood, true)
	for z: float in [-1.1, 1.1]:
		_box(at + Vector3(0, 0.45, z), Vector3(3.2, 0.12, 0.45), wood, true)
	for x: float in [-1.2, 1.2]:
		_box(at + Vector3(x, 0.4, 0), Vector3(0.16, 0.8, 1.1), wood, true)
		_box(at + Vector3(x, 0.34, 0), Vector3(0.12, 0.12, 2.4), wood, false)


func _tree(at: Vector3, size: float, solid: bool) -> void:
	var bark := _pixels(Color("6b4a3a"), 0.14)
	var leaf := _pixels(Color("3f7a52") if solid else Color("2c4f4a"), 0.16)
	_box(at + Vector3(0, 1.5, 0) * size, Vector3(0.7, 3, 0.7) * size, bark, solid)
	for layer: Array in [[3.4, 3.2, 1.3], [4.5, 2.4, 1.1], [5.4, 1.3, 0.9]]:
		_box(at + Vector3(0, layer[0], 0) * size, Vector3(layer[1], layer[2], layer[1]) * size, leaf, false)


func _string_lights() -> void:
	var bulb_colors := [Color("ffe08a"), Color("ff9a7a"), Color("8ad8ff"), Color("b6ff9a")]
	for k in 26:
		var t := k / 25.0
		var droop := absf(sin(t * PI * 4.0)) * 0.7
		var bulb := StandardMaterial3D.new()
		bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bulb.albedo_color = bulb_colors[k % 4]
		_box(Vector3(lerpf(-HALF, HALF, t), 3.3 - droop, -HALF), Vector3.ONE * 0.18, bulb, false)


# --- Building blocks ----------------------------------------------------------

func _box(at: Vector3, size: Vector3, material: Material, solid: bool) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
	if solid:
		_solid(Vector3.ZERO, size).reparent(mesh, false)
	return mesh


func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
	return body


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
