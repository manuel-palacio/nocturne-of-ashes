class_name Follower
extends Unit
## Someone who walks with the party without being in it (Elena): a body that walks as a unit does, led
## by its `FollowerBrain`, but out of every fight. It is in no group the fighters look in (`&"units"`),
## so no brain, Rite or Fury ever finds it, and it lies on the "figures" physics layer (5) alone, so a
## click passes through it to the ground and only the pointer's label sees it (`Picker.figure_at()`).
## It cannot be hit, fed on, selected or given an order by the player.

## The physics layer of the figures that are not fighters.
const FIGURES_LAYER: int = 0b10000

## Which follower this is (`GameState.FOLLOWERS`).
@export var follower_id: StringName = &""


func _ready() -> void:
	super()
	remove_from_group(&"units")
	collision_layer = FIGURES_LAYER


## Nobody can hurt a follower: nothing is taken, nothing is announced.
func take_hit(_amount: int, _source: Unit = null, _rite: bool = false) -> int:
	return 0
