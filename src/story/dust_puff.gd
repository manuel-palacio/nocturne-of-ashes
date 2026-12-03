class_name DustPuff
extends CPUParticles3D
## A puff of dust where a stone lands (`SceneRunner.drop()`) or stones crack (`crack()`, larger): one burst of small grey motes that rise a
## little, spread and settle, then the puff frees itself. Made as the rooms' embers are (CPU particles,
## a small sphere with the embers' kind of material: the same features, other colours), so it compiles
## no shader the embers have not.

## Seconds a mote lives.
const LIFETIME: float = 1.4
const AMOUNT: int = 36
## A large puff (two stones cracking, `SceneRunner.crack()`): this many times the motes, living this
## long, from a wider sphere, rising faster.
const LARGE_AMOUNT: int = 2
const LARGE_LIFETIME: float = 2.6
const LARGE_RADIUS: float = 0.75
## The dust's colour, and its faint glow, so it reads in the vault's dark.
const COLOUR: Color = Color(0.52, 0.47, 0.4, 1.0)
const GLOW: Color = Color(0.55, 0.5, 0.42, 1.0)

static var _mesh: SphereMesh
static var _fade: Curve


## A puff begun at `at` under `parent`, which frees itself once it has settled; `large` for stone
## breaking (more motes, longer, wider).
static func burst(parent: Node, at: Vector3, large: bool = false) -> DustPuff:
	var puff := DustPuff.new()
	puff.name = "Dust"
	if large:
		puff.amount = AMOUNT * LARGE_AMOUNT
		puff.lifetime = LARGE_LIFETIME
		puff.emission_sphere_radius = LARGE_RADIUS
		puff.initial_velocity_max = 2.0
	parent.add_child(puff)
	puff.global_position = at
	puff.emitting = true
	return puff


func _init() -> void:
	if _mesh == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = COLOUR
		material.roughness = 0.95
		material.emission_enabled = true
		material.emission = GLOW
		material.emission_energy_multiplier = 1.5
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.texture_repeat = false
		_mesh = SphereMesh.new()
		_mesh.material = material
		_mesh.radius = 0.08
		_mesh.height = 0.16
		_mesh.radial_segments = 4
		_mesh.rings = 2
		_fade = Curve.new()
		_fade.add_point(Vector2(0, 0.4))
		_fade.add_point(Vector2(0.2, 1))
		_fade.add_point(Vector2(1, 0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	one_shot = true
	emitting = false
	amount = AMOUNT
	lifetime = LIFETIME
	explosiveness = 0.9
	randomness = 0.5
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.4
	direction = Vector3.UP
	spread = 75.0
	gravity = Vector3(0, -0.8, 0)
	initial_velocity_min = 0.5
	initial_velocity_max = 1.5
	damping_min = 1.0
	damping_max = 2.0
	scale_amount_min = 0.7
	scale_amount_max = 1.6
	scale_amount_curve = _fade
	finished.connect(queue_free)
