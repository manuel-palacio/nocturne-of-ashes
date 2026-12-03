class_name Party
extends Node
## The party: its members (one to three), the leader Álvar, whose fall ends the round, and the selected
## member. The selected member's brain is off and the other living members follow it. Raises the
## fallen when asked. Builds members from a `GameState` (their Gifts and vitals), writes their vitals
## back, and keeps their vitals as a room was entered for a restart. While a room is live it follows the
## state: a Gift learned is added to its member at once, and a member who joins is spawned in the room
## (the room only says where). Before the Turning (`GameState.mortal`) the leader is spawned mortal
## (`Unit.mortal`), and `GameState.turned` ends it. It knows nothing of enemies.
##
## Beside the members, the followers (`followers`, as `GameState.following()` names them): figures who
## walk with the party without being in it, following the leader. They have no panel, cannot be
## selected and arrive at each entry's follower place (`Room.follower_marker()`), or, where it has
## none, `BEHIND` metres behind the leader, never on a companion's place; one who begins to follow
## mid-room stands where her character stood, and her character goes (`Npc`).
##
## A member can stand out of a fight (`stand_out()`, `Unit.standing_out`): he is never selected (Tab and
## a click pass him by), has no brain, is not raised with the fallen and counts for nothing in the
## party's Blood. A member who leaves the party (`GameState.leave()`) is taken out of it and the room at
## the end of the frame; the scene walks him out first (`SceneRunner.walk_out()`). The party of two, or
## Álvar alone, is a party as any.

## A member became the selected one: a living one, or the leader when nobody lives.
signal selection_changed(unit: Unit)
## A member fell.
signal member_fell(unit: Unit)
## A fallen member rose.
signal member_rose(unit: Unit)
## A member joined mid-room and was spawned and added.
signal member_added(unit: Unit)
## A member left the party mid-room (`GameState.leave()`) and was taken out of it and the room.
signal member_removed(unit: Unit)
## A member's Gifts changed because it learned one.
signal gifts_changed(unit: Unit)

## Each member's scene, by `Unit.member_id`.
const SCENES: Dictionary = {
	&"alvar": preload("res://scenes/units/alvar.tscn"),
	&"zahra": preload("res://scenes/units/zahra.tscn"),
	&"gonzalo": preload("res://scenes/units/gonzalo.tscn"),
}

## Each follower's scene, by `Follower.follower_id`.
const FOLLOWER_SCENES: Dictionary = {
	&"elena": preload("res://scenes/units/elena.tscn"),
}

## A follower with no place of her own at an entry arrives this far behind the leader.
const BEHIND: float = 1.5

## In the order they were added, the leader first.
var members: Array[Unit] = []
## Who walks with the party without being in it, in `GameState.FOLLOWERS` order.
var followers: Array[Follower] = []
## Álvar: the member whose `member_id` is `GameState.LEADER`.
var leader: Unit
var selected: Unit

## Each member's vitals in the state as the room was entered, for a restart.
var _entry_vitals: Dictionary = {}  # StringName member -> Vector2i
## Every Gift of each member's scene, in its order, by `Unit.member_id`: what known Gifts are taken from.
var _scene_gifts: Dictionary = {}  # StringName member -> Array[Gift]
## The state, room, entry and units' parent of the live room, set by `begin_room()`.
var _state: GameState
var _room: Room
var _entry: Marker3D
var _parent: Node
## Where each member who joined this frame will stand, chosen as they joined: by the time they are
## spawned, the same conversation may have hidden the character they stand beside.
var _arrivals: Dictionary = {}  # StringName member -> Vector3


## Forgets every member; the caller frees their nodes.
func clear() -> void:
	for member: Unit in members:
		if is_instance_valid(member):
			member.died.disconnect(_on_member_died)
			member.revived.disconnect(_on_member_revived)
	members.clear()
	followers.clear()
	_scene_gifts.clear()
	leader = null
	selected = null


func add(member: Unit) -> void:
	members.append(member)
	if member.member_id == GameState.LEADER:
		leader = member
	member.died.connect(_on_member_died)
	member.revived.connect(_on_member_revived)


## Adds the member `member_id` to the party under `parent`, at `marker`, with only the Gifts it knows
## in `state`, in its scene's order, and the vitals `state` holds for it: health above the maximum is
## clamped to it, a stored 0 arrives as `Unit.risen_health()`.
func spawn(member_id: StringName, marker: Node3D, state: GameState, parent: Node) -> Unit:
	var unit: Unit = (SCENES[member_id] as PackedScene).instantiate()
	var gift_user: GiftUser = unit.get_node(^"Gifts")
	_scene_gifts[member_id] = gift_user.gifts.duplicate()
	gift_user.gifts = _known_gifts(member_id, state)
	var vitals: Vector2i = state.vitals(member_id)
	var mortal: bool = member_id == GameState.LEADER and state.mortal
	unit.mortal = mortal
	# A mortal has no Blood to keep: his scene's starting Blood stays, for the Turning to give him.
	if vitals.y >= 0 and not mortal:
		# Set as the starting Blood, so the unit begins with it and its Fury sees no fall into it.
		var stats: Stats = unit.stats.duplicate()
		stats.starting_blood = vitals.y
		unit.stats = stats
	parent.add_child(unit)
	unit.global_transform = marker.global_transform
	if vitals.x >= 0:
		var health: int = Unit.risen_health(unit.stats) if vitals.x == 0 else mini(vitals.x, unit.stats.max_health)
		unit.stats.take_damage(unit.stats.max_health - health)
	add(unit)
	return unit


## Follows `state` while the party is in `room`, having arrived at `entry` (null when the room has
## none) with its units under `parent`: from now on a Gift learned in `state` is added to its member,
## and a member who joins is spawned. Both happen at the end of the frame, not inside the change: a
## conversation changes the state while it looks up its next line, and nothing the scene does in
## answer (such as setting up a figure) may run inside that lookup. Where a joiner will stand is chosen
## at once, while their character is still shown. Drops the state followed before.
## Called at each room start, once the party is spawned, as `Main` may hold a new state object then.
func begin_room(state: GameState, room: Room, entry: Marker3D, parent: Node) -> void:
	if _state != null and _state.member_joined.is_connected(_on_member_joined):
		_state.member_joined.disconnect(_on_member_joining)
		_state.member_joined.disconnect(_on_member_joined)
		_state.gift_learned.disconnect(_on_gift_learned)
		_state.turned.disconnect(_on_turned)
		_state.follower_joined.disconnect(_on_follower_joining)
		_state.follower_joined.disconnect(_on_follower_joined)
		_state.follower_left.disconnect(_on_follower_left)
		_state.member_left.disconnect(_on_member_left)
	_state = state
	_room = room
	_entry = entry
	_parent = parent
	_arrivals.clear()
	state.member_joined.connect(_on_member_joining)
	state.member_joined.connect(_on_member_joined, CONNECT_DEFERRED)
	state.gift_learned.connect(_on_gift_learned, CONNECT_DEFERRED)
	state.turned.connect(_on_turned, CONNECT_DEFERRED)
	state.follower_joined.connect(_on_follower_joining)
	state.follower_joined.connect(_on_follower_joined, CONNECT_DEFERRED)
	state.follower_left.connect(_on_follower_left, CONNECT_DEFERRED)
	state.member_left.connect(_on_member_left, CONNECT_DEFERRED)
	for follower_id: StringName in state.following():
		if _follower(follower_id) == null:
			_spawn_follower(follower_id, _follower_place())


## Stores each member's health and Blood in `state`; a fallen member's health as `Unit.risen_health()`.
func record(state: GameState) -> void:
	for member: Unit in members:
		var health: int = member.stats.health
		if not member.is_alive():
			health = Unit.risen_health(member.stats)
		state.set_vitals(member.member_id, health, member.stats.blood)


## Called on entering a room, once the members are spawned. In a `restful` room, one without living
## enemies, the party rests: every member's health is restored to its maximum, the fallen raised first.
## Blood is not changed. Elsewhere nothing changes.
func arrive(restful: bool) -> void:
	if not restful:
		return
	for member: Unit in members:
		member.revive()
		member.stats.heal(member.stats.max_health - member.stats.health)


## Remembers the members' vitals in `state` as the room is entered.
func remember_entry_vitals(state: GameState) -> void:
	_entry_vitals.clear()
	for member: Unit in members:
		_entry_vitals[member.member_id] = state.vitals(member.member_id)


## Puts back into `state` the vitals remembered on entering the room.
func restore_entry_vitals(state: GameState) -> void:
	for member: StringName in _entry_vitals:
		var vitals: Vector2i = _entry_vitals[member]
		state.set_vitals(member, vitals.x, vitals.y)


## Makes `unit` the selected member and sets the other living members following it.
## Ignored unless `unit` is a living member in the fight (not standing out), and while the leader is down.
func select(unit: Unit) -> void:
	if not leader_alive() or unit == null or not members.has(unit) or not unit.is_alive() or unit.standing_out:
		return
	_make_selected(unit)


## Selects the next living member after the selected one, wrapping round. Ignored while the leader is down.
func select_next() -> void:
	if not leader_alive():
		return
	var at: int = members.find(selected)
	for step: int in range(1, members.size() + 1):
		var candidate: Unit = members[(at + step) % members.size()]
		if candidate.is_alive() and not candidate.standing_out:
			select(candidate)
			return


## Raises the fallen members, but none standing out of the fight.
func revive_fallen() -> void:
	for member: Unit in members:
		if not member.is_alive() and not member.standing_out:
			member.revive()


## Sets `unit`, a member, standing out of the fight or back in it (`Unit.standing_out`): standing out, his
## brain is off and, were he selected, the selection goes back to the leader; back in, he follows the
## selected member as anyone.
func stand_out(unit: Unit, on: bool) -> void:
	if not members.has(unit) or unit == leader:
		return
	unit.standing_out = on
	if on and selected == unit:
		select(leader)
	if unit.is_alive():
		_steer_brain(unit)


## The living members' Blood as a share of what they can hold, from 0 to 1; 1 with nobody living. A
## hint about the Blood running short (under a third) can ask it (`Hints`).
func blood_share() -> float:
	var blood: int = 0
	var most: int = 0
	for member: Unit in members:
		if is_instance_valid(member) and member.is_alive() and not member.standing_out:
			blood += member.stats.blood
			most += member.stats.max_blood
	return float(blood) / most if most > 0 else 1.0


## Whether the leader is there and alive.
func leader_alive() -> bool:
	return leader != null and leader.is_alive()


## Whether the leader is there and in the Fury.
func leader_in_fury() -> bool:
	return leader != null and leader.is_in_fury()


## Whether any member of the party is in the Fury.
func anyone_in_fury() -> bool:
	for member: Unit in members:
		if is_instance_valid(member) and member.is_in_fury():
			return true
	return false


## Whether the leader is held by something of his own that leaving would break: the Fury, or a feed of
## his, walking to it or drinking. A companion's feed does not hold the party (`call_off_feeds()`).
func is_busy() -> bool:
	return leader != null and (leader.is_in_fury() or leader.feed_target() != null)


## Calls every companion off a feed, walking to it or drinking, as the party leaves the room.
func call_off_feeds() -> void:
	for member: Unit in members:
		if member != leader and member.feed_target() != null:
			member.stop()


## The selected member's brain is off; every other member's follows the selected one.
## The setter forgets the brain's chosen target, so `enabled` is only written when it changes.
func _steer_brain(member: Unit) -> void:
	var brain: CombatBrain = member.get_node(^"Brain")
	brain.leader = selected
	var wanted: bool = member != selected and not member.standing_out
	if brain.enabled != wanted:
		brain.enabled = wanted


func _make_selected(unit: Unit) -> void:
	selected = unit
	for member: Unit in members:
		member.set_selected_mark(member == unit)
		if member.is_alive():
			_steer_brain(member)
	selection_changed.emit(unit)


## Selection goes back to the leader when the selected companion falls; while the leader is down it
## goes to the first living member instead, or to the leader when nobody lives.
func _on_member_died(unit: Unit) -> void:
	member_fell.emit(unit)
	if unit == leader or unit != selected:
		return
	if leader_alive():
		select(leader)
		return
	for member: Unit in members:
		if member.is_alive() and not member.standing_out:
			_make_selected(member)
			return
	_make_selected(leader)


## The Gifts of `member_id`'s scene that `state` says it knows, in the scene's order.
func _known_gifts(member_id: StringName, state: GameState) -> Array[Gift]:
	var known: Array[StringName] = state.known_gifts(member_id)
	var gifts: Array[Gift] = []
	for gift: Gift in _scene_gifts[member_id]:
		if known.has(gift.id):
			gifts.append(gift)
	return gifts


func _member(member_id: StringName) -> Unit:
	for member: Unit in members:
		if member.member_id == member_id:
			return member
	return null


## Spawns the member who joined beside their character in the room, or at the entry's next free
## companion marker, in `GameState.MEMBERS` order among the members, following the selected one.
func _on_member_joined(member_id: StringName) -> void:
	var arrival: Variant = _arrivals.get(member_id)
	_arrivals.erase(member_id)
	# Answered later in the frame: the state followed may have changed since, as a reload does.
	if _member(member_id) != null or not is_instance_valid(_room) or not _state.has_joined(member_id):
		return
	var marker: Node3D = _arrival_marker(members.size())
	var unit: Unit = spawn(member_id, marker, _state, _parent)
	unit.global_position = arrival if arrival != null else _room.arrival_point(unit.display_name, marker)
	# `spawn()` appended it; it goes where `MEMBERS` puts it among those present.
	members.erase(unit)
	var rank: int = GameState.MEMBERS.find(member_id)
	var at: int = 0
	while at < members.size() and GameState.MEMBERS.find(members[at].member_id) < rank:
		at += 1
	members.insert(at, unit)
	# A restart of the room brings them back as they joined.
	_entry_vitals[member_id] = _state.vitals(member_id)
	# While the leader is down this follows a fallen leader, as the others do; the round ends on a reload.
	if selected != null:
		_steer_brain(unit)
	member_added.emit(unit)


## Chooses, as `member_id` joins, where they will stand once spawned.
func _on_member_joining(member_id: StringName) -> void:
	if _member(member_id) != null or not is_instance_valid(_room) or _arrivals.has(member_id):
		return
	# Those already waiting to be spawned this frame take the markers before this one.
	var marker: Node3D = _arrival_marker(members.size() + _arrivals.size())
	_arrivals[member_id] = _room.arrival_point(_display_name(member_id), marker)


## The companion marker of the entry for a member arriving when `present` members are there.
func _arrival_marker(present: int) -> Node3D:
	if _entry == null:
		return _room
	return _room.companion_marker(_entry, clampi(present, 1, 2))


## The name the scene of `member_id` gives its unit, read without making one.
static func _display_name(member_id: StringName) -> String:
	var scene: SceneState = (SCENES[member_id] as PackedScene).get_state()
	for i: int in scene.get_node_property_count(0):
		if scene.get_node_property_name(0, i) == &"display_name":
			return scene.get_node_property_value(0, i)
	return ""


func _on_gift_learned(member_id: StringName, _gift: StringName) -> void:
	var unit: Unit = _member(member_id)
	if unit == null:
		return
	(unit.get_node(^"Gifts") as GiftUser).replace_gifts(_known_gifts(member_id, _state))
	gifts_changed.emit(unit)


## The follower `follower_id`, or null when she is not there.
func follower(follower_id: StringName) -> Follower:
	return _follower(follower_id)


func _follower(follower_id: StringName) -> Follower:
	for figure: Follower in followers:
		if is_instance_valid(figure) and figure.follower_id == follower_id:
			return figure
	return null


## Spawns the follower `follower_id` under the units' parent at `at`, following the leader.
func _spawn_follower(follower_id: StringName, at: Vector3) -> Follower:
	var figure: Follower = (FOLLOWER_SCENES[follower_id] as PackedScene).instantiate()
	_parent.add_child(figure)
	figure.global_position = at
	(figure.get_node(^"Brain") as FollowerBrain).leader = leader
	followers.append(figure)
	followers.sort_custom(func(a: Follower, b: Follower) -> bool:
		return GameState.FOLLOWERS.find(a.follower_id) < GameState.FOLLOWERS.find(b.follower_id))
	return figure


## Chooses, as `follower_id` begins to follow, where she will stand: beside her character while it is
## still shown, as for a member who joins.
func _on_follower_joining(follower_id: StringName) -> void:
	if _follower(follower_id) != null or not is_instance_valid(_room) or _arrivals.has(follower_id):
		return
	# She is her character: she stands where it stood, and it goes.
	var name: String = follower_name(follower_id)
	var arrival: Vector3 = _follower_place()
	for npc: Npc in _room.npcs():
		if npc.visible and npc.label == name:
			arrival = _on_navmesh(npc.global_position)
			break
	_arrivals[follower_id] = arrival


func _on_follower_joined(follower_id: StringName) -> void:
	var arrival: Variant = _arrivals.get(follower_id)
	_arrivals.erase(follower_id)
	if _follower(follower_id) != null or not is_instance_valid(_room) or not _state.following().has(follower_id):
		return
	_spawn_follower(follower_id, arrival if arrival != null else _follower_place())


## The point of the room's navmesh nearest `point`, once the map has one.
func _on_navmesh(point: Vector3) -> Vector3:
	var map: RID = _room.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	return NavigationServer3D.map_get_closest_point(map, point)


## Where a follower arrives at the entry: its follower place, else `BEHIND` metres behind the leader,
## on the navmesh.
func _follower_place() -> Vector3:
	var marker: Node3D = _room.follower_marker(_entry)
	if marker != null:
		return marker.global_position
	if leader == null:
		return _room.global_position
	var spot: Vector3 = leader.global_position + leader.global_transform.basis.z * BEHIND
	var map: RID = _room.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return spot
	return NavigationServer3D.map_get_closest_point(map, spot)


## Takes the member who left out of the party and the room: the selection goes back to the leader if it
## was his, and those who followed him follow the leader.
func _on_member_left(member_id: StringName) -> void:
	var unit: Unit = _member(member_id)
	if unit == null or _state.has_joined(member_id):
		return
	members.erase(unit)
	_entry_vitals.erase(member_id)
	unit.died.disconnect(_on_member_died)
	unit.revived.disconnect(_on_member_revived)
	if selected == unit:
		selected = null
		if leader_alive():
			_make_selected(leader)
		else:
			for member: Unit in members:
				if member.is_alive():
					_make_selected(member)
					break
			if selected == null and leader != null:
				_make_selected(leader)
	unit.get_parent().remove_child(unit)
	unit.queue_free()
	member_removed.emit(unit)


func _on_follower_left(follower_id: StringName) -> void:
	var figure: Follower = _follower(follower_id)
	if figure == null or _state.following().has(follower_id):
		return
	followers.erase(figure)
	figure.get_parent().remove_child(figure)
	figure.queue_free()


## The name the scene of `follower_id` gives its figure, read without making one: the `Npc.label` of
## her character.
static func follower_name(follower_id: StringName) -> String:
	var scene: SceneState = (FOLLOWER_SCENES[follower_id] as PackedScene).get_state()
	for i: int in scene.get_node_property_count(0):
		if scene.get_node_property_name(0, i) == &"display_name":
			return scene.get_node_property_value(0, i)
	return ""


## The Turning ends the leader's mortal mode; answered at the end of the frame, as a Rite learned is.
func _on_turned() -> void:
	if leader != null and is_instance_valid(leader) and not _state.mortal:
		leader.mortal = false


func _on_member_revived(unit: Unit) -> void:
	_steer_brain(unit)
	member_rose.emit(unit)
