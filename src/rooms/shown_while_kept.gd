class_name ShownWhileKept
extends Node3D
## A room's piece that shows only while an inviolable place's keeper holds a clip there: the casket Elena
## sets down open on the well's kerb, shown while she kneels at the ninth seal (`place` `Place_Seal`,
## `clip` `kneel`), and gone once the scene lets her go, when she holds it shut in her hand again (the
## worn casket hides in that clip: `GearPiece.hidden_in`). It follows `SceneRunner.keep_in_place()` and
## `release_place()`, and a room restored with her kept there, with no call of its own: it reads the
## place's keeper and her figure's pose each frame and changes nothing but its own visibility. It is lit
## as the figures are, never baked into the room's light, as it comes and goes.

## The inviolable place whose keeper it follows.
@export var place: NodePath
## The clip she holds while it shows.
@export var clip: StringName = &"kneel"


func _ready() -> void:
	# Lit as the figures are, never baked: it comes and goes.
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	visible = _shown()


func _process(_delta: float) -> void:
	var shown: bool = _shown()
	if visible != shown:
		visible = shown


func _shown() -> bool:
	var kept_at := get_node_or_null(place) as InviolablePlace
	if kept_at == null or kept_at.keeper == null or not is_instance_valid(kept_at.keeper):
		return false
	var visual := kept_at.keeper.get_node_or_null(^"Visual") as UnitVisual
	return visual != null and visual.posed == clip
