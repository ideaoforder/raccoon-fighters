class_name Fireball
extends Node3D
## A fireball. Match moves it with step() and asks what it hit.

static var _materials := {}

var owner_fighter: Fighter
var target: Fighter
var stats := {}
var velocity := Vector3.ZERO
var life := 3.0
var done := false


static func launch(parent: Node, from: Fighter, move: Dictionary) -> Fireball:
	var ball := Fireball.new()
	ball.owner_fighter = from
	ball.target = from.opponent
	ball.stats = move
	ball.position = from.position + from.ahead() * 0.9 + Vector3(0, 1.15, 0)
	ball.velocity = from.ahead() * float(move["speed"])
	parent.add_child(ball)
	return ball


func _ready() -> void:
	add_to_group("fireballs")
	var colors: Array = owner_fighter.info["fire"]
	add_child(make_flame(size(), colors))
	var light := OmniLight3D.new()
	light.light_color = Color(colors[1])
	light.light_energy = 2.0
	light.omni_range = 3.0 + 5.0 * size()
	add_child(light)
	# Wait a moment, so the embers don't cover your own hands.
	create_tween().tween_callback(func() -> void: add_child(_trail())).set_delay(0.07)


func size() -> float:
	return stats["size"]


func is_giant() -> bool:
	return size() > 0.4


## Fly for one frame. Returns true if it hit its target.
func step(delta: float) -> bool:
	life -= delta
	# Curves a little, so walking sideways isn't enough: sidestep, jump or block.
	var to := target.position - position
	to.y = 0.0
	if to.length() > 1.5:
		velocity = velocity.normalized().slerp(to.normalized(), minf(1.0, 1.2 * delta)) * velocity.length()
	# Settle to belly height, low enough to jump over.
	position.y = move_toward(position.y, maxf(0.6, size()), 2.0 * delta)
	var start := position
	position += velocity * delta
	if life <= 0.0 or Vector2(position.x, position.z).length() > 12.0:
		pop()
		return false
	var feet := target.position
	var near := Geometry3D.get_closest_point_to_segment(Vector3(feet.x, position.y, feet.z), start, position)
	var gap := Vector2(near.x - feet.x, near.z - feet.z).length()
	return gap < 0.4 + size() and feet.y < 0.25 + size()


func pop() -> void:
	if done:
		return
	done = true
	remove_from_group("fireballs")
	burst(get_parent(), position, 30 if is_giant() else 14, Color(owner_fighter.info["fire"][2]), 7.0 if is_giant() else 4.0)
	queue_free()


## Blocky layered flame, used for fireballs and for the sparks in your hands. Colors go from the middle out.
static func make_flame(radius: float, colors: Array) -> Node3D:
	var flame := Node3D.new()
	for i in 3:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * radius * [0.95, 1.35, 1.75][i]
		mesh.mesh = box
		mesh.material_override = _glow(Color(colors[i]), [1.0, 0.6, 0.35][i])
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
	var p := _particles(16, Color(owner_fighter.info["fire"][1]))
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
