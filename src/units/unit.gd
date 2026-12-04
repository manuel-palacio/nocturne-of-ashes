class_name Unit
extends CharacterBody3D
## The body every character uses: carries out its orders through its `Orders`, takes hits, carries
## timed status effects, dies with its stats and can be revived. A blood-drinking unit feeds on
## weakened enemies through its `Feeder`, and its `Fury` takes it over when Blood is spent too low.
## A `mortal` unit (Álvar before the Turning) has no Blood at all. A `health_floor` keeps a unit's
## health from dropping under it, as in a fight that cannot be won or lost.

signal died(unit: Unit)
signal arrived
signal attack_ended
signal was_hit(amount: int, source: Unit)
## A plain blow from `source` was turned by this unit's stone (`blow_share`): it took only a share.
signal blow_turned(source: Unit)
signal effects_changed
signal revived(unit: Unit)
## A feed completed: `target` died of it and this unit gained Blood.
signal fed(target: Unit)
## A feed in progress was given up, with no Blood gained.
signal feed_broken
## The unit walked up to `target` and used it.
signal interacted(target: Interactable)
signal fury_started
signal fury_ended
## `mortal` changed.
signal mortal_changed
## `standing_out` changed.
signal standing_out_changed

@export var stats: Stats
@export var faction: StringName = &"player"
@export var move_speed: float = 4.0
@export var display_name: String = ""
## A named enemy, the centre of its fight (a lieutenant with Rites of her own, `RiteBrain`): her bar is
## drawn wider over her and her name always shows over it (`FightMarks`).
@export var named: bool = false
## Which party member this is (`&"alvar"`, `&"zahra"`, `&"gonzalo"`); empty for everyone else.
@export var member_id: StringName = &""
## Whether the unit can feed on enemies for Blood.
@export var drinks_blood: bool = false
## A target can be fed on at or below this fraction of its maximum health.
@export var feed_threshold: float = 0.2
@export var feed_time: float = 2.0
@export var feed_gain: int = 80
## Health a completed feed gives back when it restores the whole `feed_gain` of Blood; a feed that
## restores less (the Blood nearly full) gives the same share of it, never less than half
## (`Feeder.MIN_HEAL_SHARE`).
@export var feed_heal: int = 65
## Whether a blood-drinker can feed on this unit at all: false for what has no blood (the locks'
## wardens), which is then never a meal and never marked as one.
@export var gives_blood: bool = true
## The Blood a feed on this unit gives the drinker; −1 for the drinker's own `feed_gain`.
@export var feed_value: int = -1
## The share of its maximum health at or below which this unit can be fed on, besides the drinker's own
## `feed_threshold` (the lower of the two holds): a named enemy who holds out against the drinker until
## she is nearly spent (Doña Sancha). 1 leaves it to the drinker.
@export_range(0.0, 1.0) var feed_below: float = 1.0
## The share of a plain blow it takes, unless the striker has the effect `cut_through_by`: the wardens'
## stone turns most of a blow aside (Álvar's, a companion's, the Fury's), but not one struck with Iron
## Sinew, and never a Rite (`take_hit()`'s `rite`). 1 takes every blow whole.
@export_range(0.0, 1.0) var blow_share: float = 1.0
@export var cut_through_by: StringName = &""
## Spending Blood from at or above this to below it starts the Fury.
@export var fury_threshold: int = 10
@export var fury_time: float = 5.0
## Damage dealt is multiplied by this during the Fury.
@export var fury_damage: float = 1.5

## What the unit was last told to do; NONE once it is done, stopped or dead.
enum Order { NONE, MOVE, ATTACK, FEED, INTERACT }
## Who gave an order: the player, the unit's brain, or the game itself, as the Fury does.
enum Issuer { NONE, PLAYER, BRAIN, SYSTEM }

## Whether the unit is mortal: it drinks no Blood (no feeding, no Fury, whatever `drinks_blood` its
## scene gives) and its Blood is 0; whoever shows the unit shows nothing of the Blood. Set before the
## unit enters the tree, its Blood is emptied as it is made; ending it gives the unit its starting
## Blood, the waking value.
var mortal: bool = false:
	set(value):
		if value == mortal:
			return
		mortal = value
		if mortal:
			_drinks_by_nature = drinks_blood
			drinks_blood = false
		else:
			drinks_blood = _drinks_by_nature
		if is_node_ready():
			if mortal:
				stats.spend_blood(stats.blood)
			else:
				var waking: int = stats.starting_blood if stats.starting_blood >= 0 else stats.max_blood
				stats.gain_blood(waking - stats.blood)
		mortal_changed.emit()
## While above 0, no hit takes the unit's health under this.
var health_floor: int = 0
## Whether this party member stands out of the fight, as the scene sets it (`SceneRunner.stand_out()`):
## out of the fighters' group and off every physics layer, so no brain, Rite, bolt or click finds him and
## nobody is pushed by him or pushes him (`Separation`); no blow touches him (`take_hit()`); his party
## gives him no brain and no selection (`Party`). Set, he drops what he was doing and every effect on
## him, and whoever pursued him breaks off (`Orders`). Not saved here: the scene that sets it keeps it
## in the state (`GameState.aside_flag()`), so a fall or a reload sets it again.
var standing_out: bool = false:
	set(value):
		if value == standing_out:
			return
		standing_out = value
		if is_node_ready():
			if standing_out:
				_fury.end()
				_orders.clear()
				clear_effects()
				remove_from_group(&"units")
				collision_layer = 0
			else:
				add_to_group(&"units")
				if is_alive():
					collision_layer = Encounter.UNITS_LAYER
		standing_out_changed.emit()

## A mortal out of a fight catches his breath: once he has gone `MORTAL_REST_AFTER` seconds without a
## blow landing on him, he mends `MORTAL_RECOVERY` health a second, up to his maximum. Not while a
## health floor holds him up (a scripted fight), and never for the undead.
const MORTAL_REST_AFTER: float = 4.0
const MORTAL_RECOVERY: float = 2.0

## The share of its maximum health a fallen unit rises with, wherever it rises.
const RISEN_HEALTH: float = 0.3
## How fast a walking unit turns to face where it goes, in radians per second.
const TURN_SPEED: float = 10.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## True while `take_hit()` deals its damage.
var _taking_hit: bool = false
## The marks asked for; the visual shows them while the unit stands.
var _selected_mark: bool = false
var _feed_mark: bool = false
## The maximum health this unit was tuned with, before `tire()`; 0 when it was never tired.
var _tuned_max_health: int = 0
## The melee blow this unit was tuned with, before `tire()`; 0 when it was never tired.
var _tuned_blow: int = 0
## Whether the unit drank Blood before it was made mortal.
var _drinks_by_nature: bool = false
## Seconds since a blow last landed on the unit, and the health mended but not yet whole.
var _unhurt_for: float = 0.0
var _mending: float = 0.0

@onready var _mover: Mover = $Mover
@onready var _orders: Orders = $Orders
@onready var _effects: Effects = $Effects
@onready var _feeder: Feeder = $Feeder
@onready var _fury: Fury = $Fury
@onready var _separation: Separation = $Separation
@onready var _visual: UnitVisual = get_node_or_null(^"Visual") as UnitVisual


func _ready() -> void:
	add_to_group(&"units")
	# Each instance gets its own copy; reset() applies the scene's maximums, which _init cannot see.
	stats = stats.duplicate() if stats != null else Stats.new()
	stats.reset()
	if mortal:
		stats.spend_blood(stats.blood)
	stats.died.connect(_on_stats_died)
	_effects.changed.connect(effects_changed.emit)
	# The unit emits what its orders report.
	_orders.arrived.connect(arrived.emit)
	_orders.attack_ended.connect(attack_ended.emit)
	_orders.fed.connect(fed.emit)
	_orders.feed_broken.connect(feed_broken.emit)
	_orders.interacted.connect(interacted.emit)
	_orders.fury_started.connect(fury_started.emit)
	_orders.fury_ended.connect(fury_ended.emit)
	_fury.watch(stats)
	# The mark asked for before the unit was ready reaches the visual now.
	if _visual != null:
		_visual.show_selected_mark(_selected_mark)


## Gives the unit `health` as its tuned maximum health in place of its kind's (`Room.spawn_health`),
## before it enters the tree; a later `tire()` scales from it.
func toughen(health: int) -> void:
	stats = stats.duplicate()
	stats.max_health = maxi(health, 1)
	_tuned_max_health = stats.max_health


## Gives the unit's melee `damage` as its tuned blow in place of its kind's (`Room.spawn_blow`), before it
## enters the tree; a later `tire()` scales from it.
func strike_with(damage: int) -> void:
	var melee := get_node_or_null(^"Melee") as MeleeAttack
	if melee == null:
		return
	melee.damage = maxi(damage, 1)
	_tuned_blow = melee.damage


## Weakens this unit, before it enters the tree, to `share` of its tuned strength, as a guard tired by
## Álvar's falls (`Encounter.guard_strength`): its maximum health and its melee blow are both scaled by
## `share`, rounded and never under 1. The scene's numbers are left as they are. Each call derives from
## the tuned numbers, kept at the first: called again, its share replaces the last one.
func tire(share: float) -> void:
	if _tuned_max_health == 0:
		_tuned_max_health = stats.max_health
	# Its own copy, which `_ready()` copies again and fills to this maximum.
	stats = stats.duplicate()
	stats.max_health = maxi(roundi(_tuned_max_health * share), 1)
	var melee := get_node_or_null(^"Melee") as MeleeAttack
	if melee != null:
		if _tuned_blow == 0:
			_tuned_blow = melee.damage
		melee.damage = maxi(roundi(_tuned_blow * share), 1)


## The maximum health this unit has when it is not tired: `stats.max_health` unless `tire()` lowered it.
func full_health() -> int:
	return maxi(_tuned_max_health, stats.max_health)


func _physics_process(delta: float) -> void:
	_orders.step()
	_catch_breath(delta)
	var was_on_floor: bool = is_on_floor()
	if not was_on_floor:
		velocity.y -= _gravity * delta
	var before: Vector3 = global_position
	_move_body(_separation.push())
	# Nobody stands inside an inviolable place but the one the scene keeps there.
	InviolablePlace.keep_out(self, before)
	_mover.after_move(delta, was_on_floor)


## A mortal's slow recovery out of a fight, as `MORTAL_RECOVERY` describes.
func _catch_breath(delta: float) -> void:
	if not mortal or not is_alive() or health_floor > 0 or stats.health >= stats.max_health:
		_mending = 0.0
		return
	_unhurt_for += delta
	if _unhurt_for < MORTAL_REST_AFTER:
		return
	_mending += MORTAL_RECOVERY * delta
	if _mending >= 1.0:
		var whole: int = floori(_mending)
		_mending -= whole
		stats.heal(whole)


## Moves the body with its velocity plus `push`, the `Separation`'s for this frame. The push lasts this
## one move: the unit's own horizontal velocity is kept as it was, so nothing else sees it walk.
func _move_body(push: Vector3) -> void:
	if push == Vector3.ZERO:
		move_and_slide()
		return
	var own: Vector3 = velocity
	velocity.x += push.x
	velocity.z += push.z
	move_and_slide()
	velocity.x = own.x
	velocity.z = own.z


func current_order() -> Order:
	return _orders.current()


## Who gave the current order; NONE when there is none, SYSTEM for what the Fury makes the unit do.
func order_issuer() -> Issuer:
	return _orders.issuer()


## Walks to the reachable navmesh point nearest to `target`. Ignored once dead and in the Fury.
## An order given before the navigation map has synced is held until it has.
func order_move(target: Vector3, issuer: Issuer = Issuer.PLAYER) -> void:
	_orders.move(target, issuer)


## Chases `target` into melee range and strikes it until it dies. Ignored for friends and the dead,
## and in the Fury.
func order_attack(target: Unit, issuer: Issuer = Issuer.PLAYER) -> void:
	if target != null and target.is_alive() and is_hostile_to(target):
		_orders.attack(target, issuer)


func attack_target() -> Unit:
	return _orders.attack_target()


## Closes to melee range of `target`, then feeds on it for `feed_time`, holding it stunned. Ignored
## unless `can_feed_on(target)`, which is never the case in the Fury.
func order_feed(target: Unit, issuer: Issuer = Issuer.PLAYER) -> void:
	_orders.feed(target, issuer)


## The unit this one has a feed order on, walking there or drinking; null when none.
func feed_target() -> Unit:
	return _orders.feed_target()


## Whether this blood-drinker, free to take the player's orders, can feed on `target`: a living hostile
## at or below this unit's `feed_threshold` of its maximum health, not already held by another feed.
func can_feed_on(target: Unit) -> bool:
	return _orders.can_feed_on(target)


## Walks within `target.reach` of `target`, flat, uses it once and ends the order. Ignored for a freed
## target, for one that refuses this unit, once dead and in the Fury. A path that ends out of reach,
## or a target freed or refusing on the way, ends the order with the target unused.
func order_interact(target: Interactable, issuer: Issuer = Issuer.PLAYER) -> void:
	_orders.interact(target, issuer)


## Spends `amount` Blood, if it has it, without starting the Fury (`Fury.spend_quietly()`): a lock's
## bite. Returns whether it was spent.
func spend_blood_quietly(amount: int) -> bool:
	return _fury.spend_quietly(stats, amount)


## Sets the mark that tells the player this unit is weak enough to feed on; the HUD's `FightMarks`
## draws it.
func set_feed_mark(on: bool) -> void:
	_feed_mark = on


## Whether the feed mark shows: asked for, and the unit standing.
func has_feed_mark() -> bool:
	return _feed_mark and is_alive()


## Shows or hides the ring that marks the party's selected member.
func set_selected_mark(on: bool) -> void:
	_selected_mark = on
	if _visual != null:
		_visual.show_selected_mark(on)


## Whether the selected ring shows: asked for, and the unit standing.
func has_selected_mark() -> bool:
	return _selected_mark and is_alive()


## True while drinking from the target, after the walk there: the unit neither walks nor strikes.
func is_feeding() -> bool:
	return _feeder.is_drinking()


## While drinking, the share of the feed still to go, from 1 down to 0; 0 otherwise.
func feed_left() -> float:
	return _feeder.drink_left()


func is_in_fury() -> bool:
	return _fury.is_active()


## Whether the unit is free to act on its own choices: alive, not stunned, not feeding, not in the Fury.
func can_act() -> bool:
	return is_alive() and not is_stunned() and not is_feeding() and not is_in_fury()


## Halts and drops any order; a feed in progress is broken. The player's: ignored in the Fury.
func stop() -> void:
	_orders.stop(Issuer.PLAYER)


## For `Orders` only: walks this frame in the flat unit `direction` at `walk_speed()`, turning towards
## it by at most `TURN_SPEED`; `Vector3.ZERO` stands still. Only the horizontal velocity is set, so a
## fall in progress carries on.
func drive(direction: Vector3) -> void:
	var step: Vector3 = direction * walk_speed()
	velocity.x = step.x
	velocity.z = step.z
	if Vector2(step.x, step.z).length() > 0.01:
		var heading: float = atan2(-step.x, -step.z)
		rotation.y = rotate_toward(rotation.y, heading, TURN_SPEED * get_physics_process_delta_time())


## For `Orders` only: turns to face `point`, flat on XZ; a point at the unit's feet leaves the facing as it is.
func face(point: Vector3) -> void:
	var facing: Vector3 = point - global_position
	if Vector2(facing.x, facing.z).length() > 0.01:
		rotation.y = atan2(-facing.x, -facing.z)


## Metres per second while walking, with the effects applied, and slowed where it wades (`Water`).
func walk_speed() -> float:
	return move_speed * speed_multiplier() * Water.speed_at(global_position)


## Whether it stands in water (`Water`), walking slowly.
func is_wading() -> bool:
	return Water.is_wet(global_position)


## Deals `amount`, scaled by the damage this unit takes (and by `blow_share` for a plain blow: not a
## `rite`, a Rite's wound, nor one whose `source` cuts through), and never less than 1, nor more than
## takes the health down to `health_floor`. Returns the health removed, which `was_hit` also carries (a
## blow stopped at the floor is still a blow, of 0); 0 for amounts of 0 or less, for the dead and for
## one standing out of the fight (`standing_out`), on whom nothing lands. A
## killing blow is announced as a hit before the death.
func take_hit(amount: int, source: Unit = null, rite: bool = false) -> int:
	if amount <= 0 or not is_alive() or standing_out:
		return 0
	var health_before: int = stats.health
	var share: float = 1.0
	var turned: bool = blow_share < 1.0 and not rite and (source == null or cut_through_by.is_empty()
			or not source.has_effect(cut_through_by))
	if turned:
		share = blow_share
	var dealt: int = maxi(roundi(amount * share * damage_taken_multiplier()), 1)
	if health_floor > 0:
		dealt = mini(dealt, maxi(stats.health - health_floor, 0))
	_unhurt_for = 0.0
	_mending = 0.0
	_taking_hit = true
	stats.take_damage(dealt)
	_taking_hit = false
	var removed: int = health_before - stats.health
	was_hit.emit(removed, source)
	if turned:
		blow_turned.emit(source)
	if not is_alive():
		_fall()
	return removed


## The health a fallen unit with `stats` rises with: `RISEN_HEALTH` of its maximum, at least 1.
static func risen_health(stats: Stats) -> int:
	return maxi(roundi(stats.max_health * RISEN_HEALTH), 1)


## Brings a dead unit back with `risen_health()`, standing and with no order.
func revive() -> void:
	if is_alive():
		return
	stats.revive(risen_health(stats))
	# Deferred like the change on death, so a death and revival in one frame end on layer 2.
	set_deferred(&"collision_layer", 2)
	clear_effects()
	_orders.clear()
	revived.emit(self)


## Adds a copy of `effect`; one with the same id is replaced, which restarts its time. Ignored once dead.
func add_effect(effect: StatusEffect) -> void:
	if not is_alive():
		return
	_effects.add(effect)


func remove_effect(id: StringName) -> void:
	_effects.remove(id)


func has_effect(id: StringName) -> bool:
	return _effects.has(id)


## The ids of the active effects, oldest first.
func effect_ids() -> Array[StringName]:
	return _effects.ids()


func clear_effects() -> void:
	_effects.clear()


func is_stunned() -> bool:
	return _effects.stuns()


## Whether an awake enemy stands close enough to press on it (`Separation.pressed()`).
func is_pressed() -> bool:
	return _separation.pressed()


func speed_multiplier() -> float:
	return _effects.speed_multiplier()


func damage_dealt_multiplier() -> float:
	return _effects.damage_dealt_multiplier()


func damage_taken_multiplier() -> float:
	return _effects.damage_taken_multiplier()


## The largest taunt radius among the active effects; 0 when none taunts.
func taunt_radius() -> float:
	return _effects.taunt_radius()


func is_moving() -> bool:
	return _mover.is_walking()


func is_alive() -> bool:
	return not stats.is_dead()


func is_hostile_to(other: Unit) -> bool:
	return faction != other.faction


func _on_stats_died() -> void:
	# A hit in progress announces the fall once it has announced the hit.
	if not _taking_hit:
		_fall()


func _fall() -> void:
	_fury.end()
	_orders.clear()
	clear_effects()
	# Off every layer, so clicks and rays pass through the body, which still rests on the floor.
	set_deferred(&"collision_layer", 0)
	died.emit(self)
