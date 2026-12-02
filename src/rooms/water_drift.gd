class_name WaterDrift
extends Node
## Slides the texture of a water's material (`material`) slowly across it, `speed` repeats a second, so
## its ripples drift and the water reads as water, not stone. Only a uniform changes: no new shader. A
## room's generator puts it among the room's lights (`Room.air()`), so it stops while the world is held,
## as the flames' flicker does.

@export var material: StandardMaterial3D
## Repeats of the texture a second, along u and v.
@export var speed: Vector2 = Vector2(0.012, 0.007)


func _process(delta: float) -> void:
	if material != null:
		var offset: Vector3 = material.uv1_offset
		material.uv1_offset = Vector3(fposmod(offset.x + speed.x * delta, 1.0), fposmod(offset.y + speed.y * delta, 1.0), offset.z)
