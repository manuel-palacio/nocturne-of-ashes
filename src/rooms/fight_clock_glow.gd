class_name FightClockGlow
extends Node
## A piece of a room that shows the room's fight clock (`Encounter.clock_progress()`, `Room.fight_clock`):
## each frame its `mesh`'s glow is `energy` times the share of the clock run, from none to full, as a
## seal-stone fills while its seal is closed. It only reads the fight, and writes only its own copy of
## the mesh's material: the kit's own, whose emission must already be on (so no other shader is ever
## compiled for it); a material without emission is left as it is, with a warning.
## It may also drive a light (`light`), whose energy follows the same share up to `light_energy`: the
## pool of light a seal throws round it as it fills.
## Once the fight is won (`Encounter.is_won()`: its clock run out or its centre fallen) the glow is shown
## full: filled over `fill_time` from where it stood, or at once in a room begun already won.

## The mesh that glows.
@export var mesh: NodePath
## The emission energy at a clock run out.
@export var energy: float = 3.0
## A light that brightens with it, from none to `light_energy`; empty for none.
@export var light: NodePath
@export var light_energy: float = 1.0
## Seconds a fight won before its clock ran out (its centre fallen) takes to fill the rest of the glow.
@export var fill_time: float = 1.2

var _material: StandardMaterial3D
var _light: Light3D
var _encounter: Encounter
## The share last shown.
var _shown: float = 0.0
## Whether the fight has been seen not yet won: a room begun won shows its glow full at once.
var _seen_live: bool = false


func _ready() -> void:
	if not light.is_empty():
		_light = get_node_or_null(light) as Light3D
		if _light == null:
			push_warning("%s has no light to drive at %s" % [name, light])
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


func _process(delta: float) -> void:
	if _material == null:
		return
	if not is_instance_valid(_encounter):
		_encounter = get_tree().get_first_node_in_group(&"encounter") as Encounter
	if _encounter == null:
		_show(0.0)
		return
	if not _encounter.is_won():
		_seen_live = true
		_show(_encounter.clock_progress())
		return
	# Won: the glow is completed, whether the clock ran out or the centre fell first; filled over
	# `fill_time` when the win is seen, at once in a room begun already won.
	if not _seen_live or fill_time <= 0.0:
		_show(1.0)
	else:
		_show(move_toward(_shown, 1.0, delta / fill_time))


## The share of the clock shown now.
func shown_progress() -> float:
	return _shown


func _show(progress: float) -> void:
	_shown = progress
	_material.emission_energy_multiplier = energy * progress
	if _light != null:
		_light.light_energy = light_energy * progress
		_light.visible = progress > 0.0
