# tests/core/test_translation_coverage.gd
extends GutTest
## Every text a player can read has its Spanish, and the catalogues hold nothing else.
##
## The texts are found where the game keeps them: the conversations' lines, choices and speakers in
## `dialogue/*.dialogue` (as the add-on compiles them); in `src/`, every literal given to `tr()` and
## every string constant (the notices, hints, cards, prompts and controls are constants handed to
## `tr()` later), apart from the few in `NOT_TEXT`; in `scenes/` and `resources/`, the names, the doors'
## texts and the `text`, `tooltip_text` and `placeholder_text` of every node whose automatic translation
## is on; and the title and body of every story card a conversation shows (`do card("…", "…")` in
## `dialogue/*.dialogue`), which the interface's catalogue translates. A string with no letter in it
## ("?") is not counted. Static text on a node whose automatic
## translation is off is never translated, so only the game's name may be there.

const INTERFACE: String = "res://assets/i18n/es.po"
const DIALOGUE: String = "res://assets/i18n/es-dialogue.po"
const DIALOGUE_FOLDER: String = "res://dialogue"
## The message context the add-on and the dialogue box give a speaker's name.
const SPEAKER_CONTEXT: String = "dialogue"
## String constants in `src/` that are not shown to a player: name parts, cue names, file suffixes,
## feature names, locale codes, the portraits' keys, developer errors and the starts of story flags; the
## sound table's keys, the audio manifest's folders, file kinds and credits markers, and an environment
## variable's name.
const NOT_TEXT: Array[String] = ["ENTRY_PREFIX", "ENEMY_PREFIX", "OPENING_CUE", "_ONLY_HOOKS",
	"TEMP_SUFFIX", "PROBE_SUFFIX", "PUBLIC_FEATURE", "SUPPORTED", "BY_NAME", "SPEAKERS", "ASIDE_PREFIX", "KEPT_PREFIX",
	"EFFECT", "BED", "CUE", "PRIVATE_DIR", "NOT_GAME_FILES", "EXTENSIONS", "CREDITS_BEGIN", "CREDITS_END",
	"TEST_SOUND_ENV"]
## The key under which a story card that cannot be read is listed: it has no Spanish, so it fails.
const BROKEN_CARD: String = "(unreadable card) "
## Texts that read the same in Spanish: names, "Alma", "No" (with its stop or without), the pattern
## of a Rite and its target, and the Latin counted behind the last door, heard as it is said.
const SAME_IN_BOTH: Array[String] = ["Alma", "No", "No.", "Ah.", "Malakor", "Zahra", "Elena", "Elena.", "Gonzalo", "Íñigo", "Álvar", "Doña Sancha", "%s — %s",
	"...quinque, sex, septem, octo..."]
## Exported properties of scenes and resources whose text reaches `tr()` in code.
const TEXT_PROPERTIES: Array[String] = ["display_name", "locked_text", "later_text", "tiring_notice", "cleared_notice", "clock_text",
	"then_display_name"]
## Node properties the engine translates by itself while the node's automatic translation is on.
const NODE_TEXT_PROPERTIES: Array[String] = ["text", "tooltip_text", "placeholder_text"]
## Static text set in a scene on a node whose automatic translation is off, shown as written: the
## game's name. Any other such text would never be translated (code that sets it replaces it).
const SHOWN_AS_WRITTEN: Array[String] = ["Nocturne of Ashes"]


## The entries of the catalogue at `path`, by key ("context" + U+0004 + "msgid", or the msgid alone
## without a context), each the Spanish text.
func _catalogue(path: String) -> Dictionary:
	var translation: Translation = load(path)
	var entries: Dictionary = {}
	for key: String in translation.get_message_list():
		var parts: PackedStringArray = key.split(char(4))
		var context: String = parts[0] if parts.size() == 2 else ""
		var message: String = parts[parts.size() - 1]
		entries[key] = String(translation.get_message(message, context))
	return entries


static func _key(message: String, context: String = "") -> String:
	return message if context.is_empty() else context + char(4) + message


## Every game conversation file, at any depth under `DIALOGUE_FOLDER`.
func _dialogue_files() -> Array[String]:
	return _scripts(DIALOGUE_FOLDER, ["dialogue"])


## The texts of the conversations, by catalogue key: each spoken line and choice under its static id,
## each speaker under `SPEAKER_CONTEXT`. The value says where it is, for the failure message.
func _dialogue_texts() -> Dictionary:
	var texts: Dictionary = {}
	for path: String in _dialogue_files():
		var resource: DialogueResource = load(path)
		for speaker: String in resource.character_names:
			texts[_key(speaker, SPEAKER_CONTEXT)] = "%s: speaker %s" % [path, speaker]
		for id: String in resource.lines:
			var line: Dictionary = resource.lines[id]
			if line.type in [DMConstants.TYPE_DIALOGUE, DMConstants.TYPE_RESPONSE]:
				texts[_key(line.text, line.static_id)] = "%s: %s" % [path, line.text]
	return texts


## Every file under `folder` with one of `extensions`, at any depth.
func _scripts(folder: String, extensions: Array[String] = ["gd"]) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in extensions:
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(sub), extensions))
	return found


static func _has_letter(text: String) -> bool:
	return RegEx.create_from_string("\\p{L}").search(text) != null


## The interface's texts, each by itself as its catalogue key, the value where it was found.
func _interface_texts() -> Dictionary:
	var texts: Dictionary = {}
	var literal := RegEx.create_from_string("(?<![&\\w])\"((?:[^\"\\\\]|\\\\.)*)\"")
	var tr_literal := RegEx.create_from_string("\\btr\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var constant := RegEx.create_from_string("^(?:static )?const (\\w+)")
	for path: String in _scripts("res://src"):
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		var index: int = 0
		while index < lines.size():
			var line: String = lines[index]
			if line.strip_edges().begins_with("#"):
				index += 1
				continue
			for found: RegExMatch in tr_literal.search_all(line):
				texts[found.get_string(1).c_unescape()] = "%s:%d" % [path, index + 1]
			var named: RegExMatch = constant.search(line)
			if named == null:
				index += 1
				continue
			# The constant's whole value, to where its brackets close.
			var depth: int = 0
			var first: int = index
			while true:
				# Brackets counted outside strings and comments.
				var code: String = literal.sub(lines[index], "\"\"", true).get_slice("#", 0)
				for c: String in code:
					if c in "([{":
						depth += 1
					elif c in ")]}":
						depth -= 1
				if depth <= 0 or index == lines.size() - 1:
					break
				index += 1
			if not named.get_string(1) in NOT_TEXT:
				for at: int in range(first, index + 1):
					for found: RegExMatch in literal.search_all(lines[at]):
						var text: String = found.get_string(1).c_unescape()
						if _has_letter(text) and not text.begins_with("res://") and not text.begins_with("uid://"):
							texts[text] = "%s:%d (%s)" % [path, at + 1, named.get_string(1)]
			index += 1
	var property := RegEx.create_from_string("^(\\w+) = \"((?:[^\"\\\\]|\\\\.)*)\"$")
	var files: Array[String] = _scripts("res://scenes", ["tscn"])
	files.append_array(_scripts("res://resources", ["tres"]))
	for path: String in files:
		# Node by node: a node's `text` counts only while its automatic translation is on.
		for block: String in ("\n" + FileAccess.get_file_as_string(path)).split("\n["):
			var translated: bool = not "\nauto_translate_mode = 2" in block
			for line: String in block.split("\n"):
				var found: RegExMatch = property.search(line)
				if found == null:
					continue
				var text: String = found.get_string(2).c_unescape()
				var name: String = found.get_string(1)
				if (name in TEXT_PROPERTIES or (name in NODE_TEXT_PROPERTIES and translated)) and _has_letter(text):
					texts[text] = "%s (%s)" % [path, name]
	texts.merge(_card_texts(_dialogue_files()))
	return texts


## The texts of the story cards the conversations at `paths` show, each with where it is: the string
## arguments of each `card(…)` call, which may run over several lines. A `card(` whose arguments are not
## strings closed by `)` cannot be read: it is listed under the key `BROKEN_CARD` + where it is, so the
## coverage test fails on it rather than miss its texts.
func _card_texts(paths: Array[String]) -> Dictionary:
	var texts: Dictionary = {}
	var opening := RegEx.create_from_string("\\bcard\\(")
	var call := RegEx.create_from_string("\\bcard\\(\\s*((?:\"(?:[^\"\\\\]|\\\\.)*\"\\s*,?\\s*)*)\\)")
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path: String in paths:
		var source: String = FileAccess.get_file_as_string(path)
		var read: Dictionary = {}  # int start -> true
		for found: RegExMatch in call.search_all(source):
			read[found.get_start()] = true
			var line: int = source.substr(0, found.get_start()).count("\n") + 1
			for argument: RegExMatch in literal.search_all(found.get_string(1)):
				var text: String = argument.get_string(1).c_unescape()
				if _has_letter(text):
					texts[text] = "%s:%d (card)" % [path, line]
		for found: RegExMatch in opening.search_all(source):
			if not read.has(found.get_start()):
				var line: int = source.substr(0, found.get_start()).count("\n") + 1
				texts[BROKEN_CARD + "%s:%d" % [path, line]] = "%s:%d (a card that cannot be read)" % [path, line]
	return texts


func test_a_card_over_several_lines_is_read_and_one_that_cannot_be_read_is_reported() -> void:
	var path: String = "user://test_cards_%d.dialogue" % randi()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('~ start\ndo card("A title",\n\t"A body over the next line.")\ndo card(title_of("x"))\n=> END\n')
	file.close()
	var found: Dictionary = _card_texts([path] as Array[String])
	DirAccess.remove_absolute(path)
	assert_true(found.has("A title"))
	assert_true(found.has("A body over the next line."))
	assert_eq(found.keys().filter(func(key: String) -> bool: return key.begins_with(BROKEN_CARD)).size(), 1)


func test_the_cards_texts_are_found_in_a_conversation() -> void:
	var found: Dictionary = _card_texts(["res://tests/fixtures/test_scene.dialogue"] as Array[String])
	assert_true(found.has("Here the descent rests"))
	assert_true(found.has("The vault is quiet. The story rests here, for now."))


## Static texts in scenes on nodes whose automatic translation is off, each with where it is.
func _untranslated_scene_texts() -> Array[String]:
	var found: Array[String] = []
	var property := RegEx.create_from_string("^(\\w+) = \"((?:[^\"\\\\]|\\\\.)*)\"$")
	for path: String in _scripts("res://scenes", ["tscn"]):
		for block: String in ("\n" + FileAccess.get_file_as_string(path)).split("\n["):
			if not "\nauto_translate_mode = 2" in block:
				continue
			for line: String in block.split("\n"):
				var found_line: RegExMatch = property.search(line)
				if found_line != null and found_line.get_string(1) in NODE_TEXT_PROPERTIES and _has_letter(found_line.get_string(2)):
					var text: String = found_line.get_string(2).c_unescape()
					if not text in SHOWN_AS_WRITTEN:
						found.append("%s: %s" % [path, text])
	return found


func _missing(texts: Dictionary, catalogue: Dictionary) -> Array[String]:
	var missing: Array[String] = []
	for key: String in texts:
		if String(catalogue.get(key, "")).strip_edges().is_empty():
			missing.append(texts[key])
	return missing


func test_every_line_choice_and_speaker_has_spanish() -> void:
	var missing: Array[String] = _missing(_dialogue_texts(), _catalogue(DIALOGUE))
	assert_eq(missing, [] as Array[String], "conversation texts without Spanish:\n" + "\n".join(missing))


func test_every_interface_text_has_spanish() -> void:
	var missing: Array[String] = _missing(_interface_texts(), _catalogue(INTERFACE))
	assert_eq(missing, [] as Array[String], "interface texts without Spanish:\n" + "\n".join(missing))


func test_no_scene_text_is_kept_from_translation_but_the_games_name() -> void:
	var found: Array[String] = _untranslated_scene_texts()
	assert_eq(found, [] as Array[String], "text on a node with translation off:\n" + "\n".join(found))


func test_the_catalogues_hold_nothing_the_game_does_not_use() -> void:
	var stale: Array[String] = []
	for pair: Array in [[INTERFACE, _interface_texts()], [DIALOGUE, _dialogue_texts()]]:
		for key: String in _catalogue(pair[0]):
			if not (pair[1] as Dictionary).has(key):
				stale.append("%s: %s" % [pair[0], key.replace(char(4), " | ")])
	assert_eq(stale, [] as Array[String], "entries nothing uses:\n" + "\n".join(stale))


func test_spanish_differs_from_english_but_for_names() -> void:
	var same: Array[String] = []
	for path: String in [INTERFACE, DIALOGUE]:
		var entries: Dictionary = _catalogue(path)
		for key: String in entries:
			var english: String = key.get_slice(char(4), key.get_slice_count(char(4)) - 1)
			if entries[key] == english and not english in SAME_IN_BOTH:
				same.append("%s: %s" % [path, english])
	assert_eq(same, [] as Array[String], "left in English:\n" + "\n".join(same))


func test_spanish_keeps_the_places_filled_in_and_the_line_breaks() -> void:
	var wrong: Array[String] = []
	var place := RegEx.create_from_string("%[sd]")
	for path: String in [INTERFACE, DIALOGUE]:
		var entries: Dictionary = _catalogue(path)
		for key: String in entries:
			var english: String = key.get_slice(char(4), key.get_slice_count(char(4)) - 1)
			var spanish: String = entries[key]
			var ours: Array = place.search_all(english).map(func(m: RegExMatch) -> String: return m.get_string())
			var theirs: Array = place.search_all(spanish).map(func(m: RegExMatch) -> String: return m.get_string())
			if ours != theirs or english.count("\n") != spanish.count("\n"):
				wrong.append("%s: %s" % [path, english])
	assert_eq(wrong, [] as Array[String], "places or line breaks differ:\n" + "\n".join(wrong))


func test_every_spoken_line_and_choice_has_its_own_stable_id() -> void:
	var problems: Array[String] = []
	var seen: Dictionary = {}
	for path: String in _dialogue_files():
		var resource: DialogueResource = load(path)
		for id: String in resource.lines:
			var line: Dictionary = resource.lines[id]
			if not line.type in [DMConstants.TYPE_DIALOGUE, DMConstants.TYPE_RESPONSE]:
				continue
			var static_id: String = line.get("static_id", "")
			if static_id.is_empty() or static_id == line.text:
				problems.append("%s: no id: %s" % [path, line.text])
			elif seen.has(static_id):
				problems.append("%s: id %s also on: %s" % [path, static_id, seen[static_id]])
			else:
				seen[static_id] = line.text
	assert_eq(problems, [] as Array[String], "\n".join(problems))


func test_every_speaker_has_a_portrait_key() -> void:
	for path: String in _dialogue_files():
		for speaker: String in (load(path) as DialogueResource).character_names:
			assert_true(Portraits.SPEAKERS.has(speaker), speaker)


## Every text a player can read, in both languages, each with where it is: the interface's texts and
## their Spanish, the conversations' texts and theirs, each label pattern filled with sample names, and
## every other string written in `src/` (texts made in code, as a label's pattern, are not all
## constants given to `tr()`).
func _shown_texts() -> Dictionary:
	var texts: Dictionary = {}
	for pair: Array in [[_interface_texts(), INTERFACE], [_dialogue_texts(), DIALOGUE]]:
		var catalogue: Dictionary = _catalogue(pair[1])
		for key: String in pair[0]:
			var english: String = key.get_slice(char(4), key.get_slice_count(char(4)) - 1)
			for text: String in [english, String(catalogue.get(key, ""))]:
				texts[text] = pair[0][key]
				if "%s" in text:
					texts[text.replace("%s", "Álvar Íñigo Zahra")] = "%s (filled)" % pair[0][key]
	var literal := RegEx.create_from_string("(?<![&\\w])\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path: String in _scripts("res://src"):
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for index: int in lines.size():
			var code: String = lines[index]
			if code.strip_edges().begins_with("#"):
				continue
			for found: RegExMatch in literal.search_all(code):
				texts[found.get_string(1).c_unescape()] = "%s:%d" % [path, index + 1]
	return texts


## The characters of `text` that `font` cannot draw, each once, with its code point.
static func _lacking(font: Font, text: String) -> Array[String]:
	var lacking: Array[String] = []
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		var shown: String = "%s U+%04X" % [char(code), code]
		if code >= 0x20 and not font.has_char(code) and not shown in lacking:
			lacking.append(shown)
	return lacking


## The web build has no system font to fall back on: a character the shipped font lacks is a box. Every
## text is drawn in Alegreya, at the theme's two weights (its medium for text, its bold for names and
## headings, either of which may draw any text); the game's name only, in Pirata One.
func test_every_shown_character_is_in_the_font_that_draws_it() -> void:
	var theme: Theme = load("res://resources/ui/theme.tres")
	var text_fonts: Array[Font] = [theme.default_font, theme.get_font(&"font", &"HeaderLabel")]
	assert_ne(text_fonts[0], text_fonts[1], "the two weights")
	var missing: Array[String] = []
	var texts: Dictionary = _shown_texts()
	for text: String in texts:
		for font: Font in text_fonts:
			var lacking: Array[String] = _lacking(font, text)
			if not lacking.is_empty():
				missing.append("%s: %s in %s" % [texts[text], ", ".join(lacking), font.resource_path.get_file()])
	for text: String in SHOWN_AS_WRITTEN:
		var lacking: Array[String] = _lacking(theme.get_font(&"font", &"TitleLabel"), text)
		if not lacking.is_empty():
			missing.append("the title: %s" % ", ".join(lacking))
	assert_gt(texts.size(), 300, "the texts were found")
	assert_eq(missing, [] as Array[String], "characters the fonts lack:\n" + "\n".join(missing))
