class_name FightClockGlow
extends Node
## A piece of a room that shows the room's fight clock (`Encounter.clock_progress()`, `Room.fight_clock`):
## each frame its `mesh`'s glow is `energy` times the share of the clock run, from none to full, as a
## seal-stone fills while its seal is closed. It only reads the fight, and writes only its own copy of
## the mesh's material: the kit's own, whose emission must already be on (so no other shader is ever
## compiled for it); a material without emission is left as it is, with a warning.

## The mesh that glows.
@export var mesh: NodePath
## The emission energy at a clock run out.
@export var energy: float = 3.0

var _material: StandardMaterial3D
var _encounter: Encounter
## The share last shown.
var _shown: float = 0.0


func _ready() -> void:
	var instance := get_node_or_null(mesh) as MeshInstance3D
	if instance == null:
		push_warning("%s has no mesh to glow at %s" % [name, mesh])
		return
	var found := instance.get_active_material(0) as StandardMaterial3D
	if found == null or not found.emission_enabled:
		push_warning("%s: the material of %s has no emission; it does not glow" % [name, instance.name])
		return
	_material = found.duplicate() as StandardMaterial3D
	instance.set_surface_override_material(0, _material)
	_show(0.0)


func _process(_delta: float) -> void:
	if _material == null:
		return
	if not is_instance_valid(_encounter):
		_encounter = get_tree().get_first_node_in_group(&"encounter") as Encounter
	_show(_encounter.clock_progress() if _encounter != null else 0.0)


## The share of the clock shown now.
func shown_progress() -> float:
	return _shown


func _show(progress: float) -> void:
	_shown = progress
	_material.emission_energy_multiplier = energy * progress
