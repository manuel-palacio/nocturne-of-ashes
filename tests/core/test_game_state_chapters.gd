# tests/core/test_game_state_chapters.gd
extends GutTest
## What the state adds for the prologue: the chapter, the mortal mode and the followers, kept through
## a save and optional in it, so saves made before them load in the Fragua, not mortal, alone.


func test_the_chapters_are_the_burning_quarter_then_the_fragua() -> void:
	assert_eq(Chapters.ORDER, [Chapters.QUARTER, Chapters.FRAGUA] as Array[StringName])
	assert_eq(Chapters.first(), Chapters.QUARTER)
	assert_eq(Chapters.next(Chapters.QUARTER), Chapters.FRAGUA)
	assert_eq(Chapters.next(Chapters.FRAGUA), &"")


func test_a_new_game_at_the_quarter_is_mortal_and_at_the_fragua_is_not() -> void:
	var quarter: GameState = Chapters.beginning(Chapters.QUARTER)
	assert_eq(quarter.chapter, Chapters.QUARTER)
	assert_true(quarter.mortal)
	assert_eq(quarter.conscience, GameState.CONSCIENCE_START)
	var fragua: GameState = Chapters.beginning(Chapters.FRAGUA)
	assert_eq(fragua.chapter, Chapters.FRAGUA)
	assert_false(fragua.mortal)
	assert_eq(fragua.to_dict(), _as_fragua(GameState.fragua_beginning()).to_dict(), "the Fragua begins as a new game did")


func _as_fragua(state: GameState) -> GameState:
	state.chapter = Chapters.FRAGUA
	return state


func test_both_chapters_are_written_the_quarter_beginning_in_its_street() -> void:
	assert_true(Chapters.is_written(Chapters.QUARTER))
	assert_true(Chapters.is_written(Chapters.FRAGUA))
	assert_eq(Chapters.beginning(Chapters.QUARTER).room, &"quarter_street")
	assert_eq(Chapters.beginning(Chapters.QUARTER).entry, &"start")


func test_handing_over_keeps_what_the_night_left_and_turns_alvar() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.change_conscience(1)
	state.set_flag(&"boy_at_gate")
	state.set_vitals(&"alvar", 9, 0)
	watch_signals(state)
	state = Chapters.hand_over(state)
	assert_eq(state.chapter, Chapters.FRAGUA)
	assert_eq(state.room, &"haven")
	assert_eq(state.entry, &"start")
	assert_false(state.mortal)
	assert_signal_emitted(state, "turned")
	assert_eq(state.conscience, 8, "the Alma on waking is the state's")
	assert_true(state.has_flag(&"boy_at_gate"))
	assert_eq(state.vitals(&"alvar"), Vector2i(9, -1), "the waking Blood, his starting Blood")


func test_the_turning_happens_once() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	watch_signals(state)
	state.turn()
	state.turn()
	assert_false(state.mortal)
	assert_signal_emit_count(state, "turned", 1)


func test_followers_join_and_leave_and_unknown_ones_are_ignored() -> void:
	var state := GameState.fragua_beginning()
	watch_signals(state)
	state.follow(&"elena")
	state.follow(&"elena")
	state.follow(&"nobody")
	assert_eq(state.following(), [&"elena"] as Array[StringName])
	assert_signal_emit_count(state, "follower_joined", 1)
	state.unfollow(&"elena")
	assert_eq(state.following(), [] as Array[StringName])
	assert_signal_emit_count(state, "follower_left", 1)


func test_chapter_mortal_and_followers_survive_a_save() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.room = &"vault"
	state.follow(&"elena")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_not_null(back)
	assert_eq(back.chapter, Chapters.QUARTER)
	assert_true(back.mortal)
	assert_eq(back.following(), [&"elena"] as Array[StringName])
	assert_eq(back.to_dict()["version"], 1)


func test_a_save_without_them_is_in_the_fragua_not_mortal_and_alone() -> void:
	var data: Dictionary = GameState.fragua_beginning().to_dict()
	for key: String in ["chapter", "mortal", "following"]:
		data.erase(key)
	var back := GameState.from_dict(data)
	assert_not_null(back)
	assert_eq(back.chapter, Chapters.FRAGUA)
	assert_false(back.mortal)
	assert_eq(back.following(), [] as Array[StringName])


func test_unknown_chapters_and_followers_are_dropped_and_wrong_types_are_unusable() -> void:
	var data: Dictionary = GameState.fragua_beginning().to_dict()
	data["chapter"] = "atlantis"
	data["following"] = ["elena", "ghost"]
	var back := GameState.from_dict(data)
	assert_eq(back.chapter, Chapters.FRAGUA)
	assert_eq(back.following(), [&"elena"] as Array[StringName])
	for pair: Array in [["chapter", 3], ["mortal", "yes"], ["mortal", 1], ["following", "elena"]]:
		var broken: Dictionary = GameState.fragua_beginning().to_dict()
		broken[pair[0]] = pair[1]
		assert_null(GameState.from_dict(broken), str(pair))


func test_the_conversation_to_play_again_survives_a_save_and_is_optional() -> void:
	var state := GameState.fragua_beginning()
	state.replay = {"room": "gate_way", "dialogue": "res://dialogue/quarter.dialogue", "cue": "gate"}
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(back.replay, state.replay)
	var data: Dictionary = GameState.fragua_beginning().to_dict()
	data.erase("replay")
	assert_true(GameState.from_dict(data).replay.is_empty())
	for broken: Variant in ["gate", {"room": "gate_way"}, {"room": 1, "dialogue": "d", "cue": "c"}]:
		data["replay"] = broken
		assert_null(GameState.from_dict(data), str(broken))


func test_the_end_of_a_chapter_leaves_its_followers_behind_unless_told() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.follow(&"elena")
	assert_eq(Chapters.hand_over(state).following(), [] as Array[StringName])
	state = Chapters.beginning(Chapters.QUARTER)
	state.follow(&"elena")
	assert_eq(Chapters.hand_over(state, true).following(), [&"elena"] as Array[StringName])


func test_the_quarter_handed_over_is_exactly_a_new_game_at_the_fragua() -> void:
	assert_eq(Chapters.hand_over(Chapters.beginning(Chapters.QUARTER)).to_dict(), GameState.fragua_beginning().to_dict())
