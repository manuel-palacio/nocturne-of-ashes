class_name RiteBrain
extends CombatBrain
## The brain of a named enemy who fights with Rites of her own as well as a heavy blow (the wardens'
## wind-up, `MeleeAttack.windup`, set on her scene): she fights by the rules every brain keeps
## (`CombatBrain`), and before them, each think, she may announce one of her Rites (`GiftUser.announce()`):
## she stops where she stands, the Rite is seen coming for `tell_time` seconds (her figure casting,
## its name under her bar: `FightMarks`), and then it lands. Her Rites are the party's own classes, cast
## without Blood (`GiftUser.pays_blood` off on her scene), each on its own cooldown, with numbers her
## scene gives them. She casts none while a blow of hers is being wound up.
##
## Her Baleful Eye (a `BalefulEye` among her Gifts) stills a party member, the one nearest of those in
## its reach, rather the one she is not already fighting. The stilled member stays so for the Rite's
## time, or until an ally strikes her: any blow of her foes' side on her frees every member her Eye
## holds; a blow on the stilled member does not. She never stills a member who is fallen, in the Fury,
## already stilled or standing out of the fight (out of every brain's sight: `Unit.standing_out`), nor
## one whose stilling would leave the party nobody free to act (the stilled, the raging and those
## standing out are not free); and should every living member of the party come to be stilled anyway
## (another falls, or is stilled by something else), her Eye's hold ends at once. It ends too when she
## falls or her brain is turned off.
##
## Her Iron Sinew (an `IronSinew`) she casts on herself while a foe stands within `sinew_radius` and it
## is not already on her: her blows are heavier while it lasts, as Álvar's are with his.

## Seconds a Rite is seen coming before it lands.
@export var tell_time: float = 0.8
## She calls her Iron Sinew while a foe stands this near her, flat, in metres.
@export var sinew_radius: float = 3.0

## The members her Eye holds now.
var _held: Array[Unit] = []


func _ready() -> void:
	super()
	_unit.died.connect(func(_unit_fallen: Unit) -> void: _free_all())
	var gifts: GiftUser = _gifts()
	if gifts != null:
		gifts.gift_used.connect(_on_gift_used)
		gifts.landing_check = _may_land


func _physics_process(delta: float) -> void:
	super(delta)
	_keep_hold()


## Her hold ends the moment her brain is switched off (the fight won, a scene standing her down).
func _switched_off() -> void:
	_free_all()


## Whether her announced Rite `index` may still land on `target`: her Eye only on a member she may still
## now (`may_still()`); her other Rites always.
func _may_land(index: int, target: Unit) -> bool:
	return index != eye_index() or may_still(target)


## The index of her Baleful Eye among her Gifts; -1 when she has none.
func eye_index() -> int:
	return _index_of(func(gift: Gift) -> bool: return gift is BalefulEye)


## The index of her Iron Sinew among her Gifts; -1 when she has none.
func sinew_index() -> int:
	return _index_of(func(gift: Gift) -> bool: return gift is IronSinew)


## The members her Eye holds now.
func holding() -> Array[Unit]:
	return _held.duplicate()


## Whether she may still `member` now, by the rules `RiteBrain` gives: a living foe, not raging, not
## stilled, not standing out, and not the last of the party free to act.
func may_still(member: Unit) -> bool:
	if not is_instance_valid(member) or not member.is_alive() or not _unit.is_hostile_to(member):
		return false
	if member.is_in_fury() or member.is_stunned() or member.standing_out:
		return false
	for other: Unit in _side_of(member):
		if other != member and _is_free(other):
			return true
	return false


## Whom her Eye would still now: of the members she may still within its reach, the nearest, rather
## one she is not fighting; null for none.
func eye_target() -> Unit:
	var index: int = eye_index()
	if index < 0:
		return null
	var eye: Gift = _gifts().gift(index)
	var fighting: Unit = _unit.attack_target()
	var best: Unit = null
	var best_score: float = INF
	for other: Unit in _open_hostiles():
		if not may_still(other) or not eye.can_target(_unit, other):
			continue
		var score: float = _flat_to(other) + (100.0 if other == fighting else 0.0)
		if score < best_score:
			best_score = score
			best = other
	return best


func _think() -> void:
	var gifts: GiftUser = _gifts()
	if gifts != null and gifts.announced() >= 0:
		return
	if gifts != null and not _winding() and (_try_eye(gifts) or _try_sinew(gifts)):
		return
	super()


## A blow from her foes' side frees every member her Eye holds; then the blow is answered as any.
func _on_unit_hit(amount: int, source: Unit) -> void:
	if is_instance_valid(source) and _unit.is_hostile_to(source):
		_free_all()
	super(amount, source)


func _try_eye(gifts: GiftUser) -> bool:
	var index: int = eye_index()
	if index < 0 or not gifts.is_ready(index):
		return false
	var target: Unit = eye_target()
	if target == null:
		return false
	return _announce(gifts, index, target)


func _try_sinew(gifts: GiftUser) -> bool:
	var index: int = sinew_index()
	if index < 0 or not gifts.is_ready(index):
		return false
	var sinew: Gift = gifts.gift(index)
	if _unit.has_effect(sinew.id) or _hostiles_within(sinew_radius) < 1:
		return false
	return _announce(gifts, index, null)


## She stops, faces her target and announces the Rite.
func _announce(gifts: GiftUser, index: int, target: Unit) -> bool:
	if not gifts.announce(index, target, tell_time):
		return false
	_unit.stop()
	if target != null:
		_unit.face(target.global_position)
	return true


func _on_gift_used(index: int, target: Unit) -> void:
	if index == eye_index() and is_instance_valid(target) and not _held.has(target):
		_held.append(target)


## Lets go of those no longer held (the stilling run out), and of everyone once her hold must end: she
## has fallen, her brain is off, or nobody of the party is free to act.
func _keep_hold() -> void:
	if _held.is_empty():
		return
	var eye: Gift = _gifts().gift(eye_index())
	_held = _held.filter(func(member: Unit) -> bool:
		return is_instance_valid(member) and member.is_alive() and member.has_effect(eye.id))
	if _held.is_empty():
		return
	if not enabled or not _unit.is_alive():
		_free_all()
		return
	for other: Unit in _side_of(_held[0]):
		if _is_free(other):
			return
	_free_all()


## Every member her Eye holds is free again.
func _free_all() -> void:
	if _held.is_empty():
		return
	var index: int = eye_index()
	var id: StringName = _gifts().gift(index).id if index >= 0 else &""
	for member: Unit in _held:
		if is_instance_valid(member):
			member.remove_effect(id)
	_held.clear()


## The living fighters of `member`'s side, `member` included, standing in the fight.
func _side_of(member: Unit) -> Array[Unit]:
	var side: Array[Unit] = []
	for node: Node in get_tree().get_nodes_in_group(&"units"):
		var other: Unit = node as Unit
		if other != null and other.is_alive() and not other.standing_out and other.faction == member.faction:
			side.append(other)
	return side


## Whether `member` can act for the player: alive, standing in the fight, neither stilled nor raging.
static func _is_free(member: Unit) -> bool:
	return member.is_alive() and not member.standing_out and not member.is_stunned() and not member.is_in_fury()


func _winding() -> bool:
	var melee := _unit.get_node_or_null(^"Melee") as MeleeAttack
	return melee != null and melee.is_winding()


func _gifts() -> GiftUser:
	return _unit.get_node_or_null(^"Gifts") as GiftUser


func _index_of(test: Callable) -> int:
	var gifts: GiftUser = _gifts()
	if gifts == null:
		return -1
	for index: int in gifts.count():
		if test.call(gifts.gift(index)):
			return index
	return -1
