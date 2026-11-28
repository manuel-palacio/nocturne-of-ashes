# tests/ui/test_fight_marks_haven.gd
extends GutTest
## The fight's reading aids out of a fight, in the story's haven: no bars, and the pointer's label for
## people and doors only; nothing while the title is up.

var main: Main


func after_each() -> void:
	Story.finish(main)
	Language.apply("en")
	# What the HUD rebuilt in English frees what it built in Spanish.
	await wait_physics_frames(2)


func _marks() -> FightMarks:
	return main.hud.fight_marks()


func _thing(label: String) -> Interactable:
	for node: Node in main.room.find_children("*", "Interactable", true, false):
		if (node is Npc and (node as Npc).label == label) or String(node.name) == label:
			return node
	return null


## Puts Álvar near `thing` and points the mouse at it over the world.
func _point_at(thing: Interactable) -> Vector2:
	main.player.global_position = thing.global_position + Vector3(2.0, 0.0, 2.5)
	main.rig.snap_to_target()
	await wait_physics_frames(3)
	var at: Vector2 = main.rig.camera().unproject_position(thing.global_position + Vector3.UP * 0.9)
	main.input.point_at(at)
	await wait_process_frames(2)
	return at


func test_out_of_a_fight_people_and_doors_are_named_and_nothing_else_drawn() -> void:
	main = Story.boot(self)
	await wait_physics_frames(3)
	assert_false(_marks().is_fight_on())
	var smith: Interactable = _thing("Íñigo")
	var at: Vector2 = await _point_at(smith)
	assert_eq(_marks().hover_text(), "Íñigo — talk")
	assert_null(_marks().ring_unit(), "the 3D use ring is his ring")
	assert_false(_marks().has_bar(main.player))
	main.input.click_at(at)
	assert_eq(main.player.current_order(), Unit.Order.INTERACT, "the click goes to talk")
	await _point_at(_thing("StairDoor"))
	assert_eq(_marks().hover_text(), "The stair — use")


func test_people_and_doors_are_named_in_spanish() -> void:
	main = Story.boot(self)
	await wait_physics_frames(3)
	Language.apply("es")
	await _point_at(_thing("Captive"))
	assert_eq(_marks().hover_text(), "El cautivo — hablar")
	await _point_at(_thing("StairDoor"))
	assert_eq(_marks().hover_text(), "La escalera — usar")


func test_nothing_shows_while_the_title_is_up() -> void:
	main = preload("res://scenes/game.tscn").instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_marks_title_%d.json" % randi()
	main.store.clear()
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)
	assert_true(main.is_title_open())
	assert_false(_marks().is_showing())
	assert_eq(_marks().hover_text(), "")
