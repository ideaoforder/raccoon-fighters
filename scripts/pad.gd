class_name Pad
extends RefCounted
## What a fighter is being told to do. A fighter only ever looks at these five things,
## so anything can drive one: this class (people), CpuPad, a test, or one day the network.

var move := Vector2.ZERO  ## x = circle left/right, y = -1 closer .. 1 back
var block := false  ## held
var punch := false  ## just pressed, and so are fire and jump
var fire := false
var jump := false


## Called once per physics frame, before the fighters move.
func poll(_delta: float) -> void:
	pass


func clear() -> void:
	move = Vector2.ZERO
	block = false
	punch = false
	fire = false
	jump = false
