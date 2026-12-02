class_name BloodLance
extends Gift
## An enemy in range is wounded from afar. A Rite: the wound is taken whole, even by stone
## (`Unit.take_hit()`).

@export var damage: int = 0


func apply(caster: Unit, target: Unit) -> void:
	target.take_hit(damage, caster, true)
