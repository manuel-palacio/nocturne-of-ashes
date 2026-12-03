class_name HintRule
extends RefCounted
## A hint a room's chapter script declares for its room (`Hints.declare()`), taught once at the moment it
## first applies, as the game's own hints are: its id (the flag `Hints.flag(id)` records it seen), its
## text (an English source text, translated when shown), when it applies (`applies`, called with no
## arguments each time the hints look), and where it stands among the others by urgency (`before`, the
## id of the hint it comes just before; empty for last). A hint about the Blood (`blood`) never applies
## to a mortal Álvar; one of the fight (`in_fight`) only while the room's fight is on (enemies awake,
## the fight not over). Like every hint, none applies in a scripted fight or while Álvar is down.

var id: StringName
var text: String
var applies: Callable
var before: StringName = &""
var blood: bool = false
var in_fight: bool = false


static func make(hint_id: StringName, hint_text: String, when: Callable, comes_before: StringName = &"",
		about_blood: bool = false, of_the_fight: bool = false) -> HintRule:
	var rule := HintRule.new()
	rule.id = hint_id
	rule.text = hint_text
	rule.applies = when
	rule.before = comes_before
	rule.blood = about_blood
	rule.in_fight = of_the_fight
	return rule
