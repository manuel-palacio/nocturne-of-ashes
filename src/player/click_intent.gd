class_name ClickIntent
extends RefCounted
## What a left click in the world would do, as `PlayerInput.intent_at()` finds it: the one decision
## that `PlayerInput.click_at()` carries out and the HUD's pointer label reads. It changes nothing.

enum Action {
	## Nothing: input is off, the click is on the controlled unit itself, a Rite has no target there,
	## or what is there may not be used by whoever would use it.
	NONE,
	## Uses the Rite waiting for its target (`gift_index`) on `unit`, if `rite_lands`; else nothing.
	RITE,
	## Asks to select `unit`, a friend.
	SELECT,
	## Feeds on `unit`.
	FEED,
	## Attacks `unit`.
	ATTACK,
	## Has `user` use `thing`.
	USE,
	## Walks to `ground`.
	MOVE,
}

var action: Action = Action.NONE
## The living unit under the point, if any.
var unit: Unit
## The interactable under the point, when no living unit is there.
var thing: Interactable
## Who would use `thing`: the leader for what is leader-only, else the controlled unit.
var user: Unit
## Where a walk would end.
var ground: Vector3 = Vector3.ZERO
## Whether the walk would wade: it ends in water, or its path crosses some (`Water.path_wades()`).
var wades: bool = false
## The Rite waiting for its target, or −1.
var gift_index: int = -1
## Whether that Rite can be used on `unit` now, so that the click uses it.
var rite_lands: bool = false
