class_name Fireball
extends Node3D
## A fireball. Yours hit rival raccoons; theirs hit you. Two that meet cancel out.

const RADIUS := 0.2

static var _materials := {}

var velocity := Vector3.ZERO
var from_player := true
var life := 3.0


static func launch(parent: Node, from: Vector3, toward: Vector3, speed: float, is_player: bool) -> Fireball:
	var ball := Fireball.new()
	ball.from_player = is_player
	ball.velocity = (toward - from).normalized() * speed
	parent.add_child(ball)
	ball.global_position = from
	return ball


func _ready() -> void:
	add_to_group("fireballs")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(make_flame(RADIUS, from_player))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2) if from_player else Color(0.75, 0.4, 1.0)
	light.light_energy = 2.0
	light.omni_range = 4.5
	add_child(light)
	# Wait a moment, so the embers don't cover your own paws.
	create_tween().tween_callback(func() -> void: add_child(_trail())).set_delay(0.07)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var start := global_position
	var end := start + velocity * delta

	# Walls and the ground first, so nothing gets hit through a fence.
	var query := PhysicsRayQueryParameters3D.create(start, end, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if wall:
		end = wall["position"]

	for other: Fireball in get_tree().get_nodes_in_group("fireballs"):
		if other.from_player != from_player and _near(start, end, other.global_position, RADIUS * 3.0):
			other.pop()
			_finish(end)
			return
	for target: Node3D in get_tree().get_nodes_in_group("rivals" if from_player else "player"):
		var hit: Dictionary = target.call("hit_zone")
		if _near(start, end, hit["at"], float(hit["radius"]) + RADIUS):
			target.call("take_hit", velocity.normalized())
			_finish(end)
			return
	if wall:
		_finish(end)
		return
	global_position = end


func pop() -> void:
	_finish(global_position)


func _finish(at: Vector3) -> void:
	remove_from_group("fireballs")
	burst(get_parent(), at, 14, Color(1.0, 0.6, 0.15) if from_player else Color(0.8, 0.45, 1.0))
	queue_free()


func _near(a: Vector3, b: Vector3, point: Vector3, reach: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(point, a, b).distance_to(point) < reach


## Blocky layered flame, used for fireballs and for the sparks in your paws.
static func make_flame(radius: float, orange := true) -> Node3D:
	var flame := Node3D.new()
	var colors := [Color("fff3b0"), Color("ffb52e"), Color("ff5a1f")] if orange \
			else [Color("fbe6ff"), Color("d77bff"), Color("7a3cff")]
	for i in 3:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * radius * [0.95, 1.35, 1.75][i]
		mesh.mesh = box
		mesh.material_override = _glow(colors[i], [1.0, 0.6, 0.35][i])
		mesh.rotation = Vector3(0.6 * i, 0.7 * i, 0.3 * i)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.add_child(mesh)
	flame.set_script(preload("res://scripts/spin.gd"))
	return flame


## A puff of little blocks that fly out and shrink away.
static func burst(parent: Node, at: Vector3, count: int, color: Color, speed := 4.0) -> void:
	var p := _particles(count, color)
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true


func _trail() -> CPUParticles3D:
	var p := _particles(16, Color(1.0, 0.5, 0.12) if from_player else Color(0.7, 0.35, 1.0))
	p.lifetime = 0.35
	p.local_coords = false
	p.spread = 180.0
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, 1.5, 0)
	return p


static func _particles(count: int, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.11
	box.material = _glow(color, 0.9)
	p.mesh = box
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _glow(color: Color, alpha: float) -> StandardMaterial3D:
	var key := "%s/%s" % [color.to_html(), alpha]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(color, alpha)
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = m
	return _materials[key]
