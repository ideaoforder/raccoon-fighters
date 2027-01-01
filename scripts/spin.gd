extends Node3D
## Tumbles something forever (flames).


func _process(delta: float) -> void:
	rotate_y(delta * 7.0)
	rotate_object_local(Vector3.RIGHT, delta * 5.0)
