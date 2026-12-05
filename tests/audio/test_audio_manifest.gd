# tests/audio/test_audio_manifest.gd
extends GutTest
## The sound files against their manifest (`AudioManifest`): the game's own (every file listed with its
## source and licence, every entry with its file as the tool made it, every file the sound table names
## listed, nothing private outside the git-ignored folder); what the check catches, on the test tones'
## manifest; and the audio section of `CREDITS.md`, written from the manifest (when it is stale this test
## writes it afresh and fails, so the change is seen and committed).

const FIXTURE: String = "res://tests/fixtures/audio/manifest.json"
const FIXTURE_DIR: String = "res://tests/fixtures/audio/files"
const CREDITS: String = "res://CREDITS.md"


func _fixture() -> Dictionary:
	return AudioManifest.read(FIXTURE)


func test_the_games_files_match_their_manifest() -> void:
	var manifest: Dictionary = AudioManifest.read()
	assert_eq(manifest.get("version"), 1.0)
	assert_eq(AudioManifest.problems(manifest, AudioManifest.AUDIO_DIR, SoundTable.from_file()), [] as Array[String])


func test_private_material_stays_out_of_the_repository() -> void:
	var ignored: String = FileAccess.get_file_as_string("res://.gitignore")
	assert_true(ignored.split("\n").has(AudioManifest.PRIVATE_DIR), "the private folder is git-ignored")
	for path: String in ["res://export_presets.cfg"]:
		assert_false(FileAccess.get_file_as_string(path).contains("assets/audio/src"),
				"the sources are no part of the export's own filters")


func test_the_test_tones_match_their_manifest() -> void:
	assert_eq(AudioManifest.problems(_fixture(), FIXTURE_DIR), [] as Array[String])


func test_the_check_catches_what_is_wrong() -> void:
	var manifest: Dictionary = _fixture()
	var files: Array = manifest["files"]
	var unlisted: Dictionary = files.pop_back()
	assert_has(AudioManifest.problems(manifest, FIXTURE_DIR),
			"%s has no entry in the manifest" % unlisted["file"], "a file without an entry")
	manifest = _fixture()
	(manifest["files"] as Array).append({"file": "tests/fixtures/audio/files/absent.ogg", "licence": "CC0-1.0",
			"source": {"kind": "recording", "path": "x.wav", "url": "https://example.org", "author": "A"}})
	assert_has(AudioManifest.problems(manifest, FIXTURE_DIR),
			"tests/fixtures/audio/files/absent.ogg is listed but there is no such file", "an entry without a file")
	manifest = _fixture()
	manifest["files"][0]["sha256"] = "0"
	manifest["files"][1].erase("licence")
	var problems: Array[String] = AudioManifest.problems(manifest, FIXTURE_DIR)
	assert_has(problems, "%s is not the file the tool made (its SHA-256 differs)" % manifest["files"][0]["file"])
	assert_has(problems, "%s has no licence" % manifest["files"][1]["file"])
	manifest = _fixture()
	manifest["files"][0]["source"] = {"kind": "recording", "path": "x.wav", "url": "https://example.org"}
	manifest["files"][1]["private"] = true
	problems = AudioManifest.problems(manifest, FIXTURE_DIR)
	assert_has(problems, "%s's source has no author" % manifest["files"][0]["file"], "a recording names its author")
	assert_has(problems, "%s is private but not under %s" % [manifest["files"][1]["file"], AudioManifest.PRIVATE_DIR])
	var table := SoundTable.new()
	table.define(&"effects", &"t_listed", {"files": ["res://tests/fixtures/audio/files/tone_a.wav"]})
	table.define(&"effects", &"t_unlisted", {"files": ["res://assets/audio/effects/nowhere.ogg"]})
	assert_eq(AudioManifest.problems(_fixture(), FIXTURE_DIR, table),
			["the sound table names assets/audio/effects/nowhere.ogg, which the manifest does not list"] as Array[String])


func test_a_private_entry_may_be_absent_and_the_game_runs_without_it() -> void:
	var manifest: Dictionary = _fixture()
	(manifest["files"] as Array).append({"file": AudioManifest.PRIVATE_DIR + "generated.ogg", "private": true,
			"licence": "proprietary", "source": {"kind": "generated", "path": "g.wav", "generator": "G",
			"prompt": "a bolt in flesh", "seed": 3}})
	assert_eq(AudioManifest.problems(manifest, FIXTURE_DIR), [] as Array[String], "absent, and so not in the repository")
	var table := SoundTable.new()
	table.define(&"effects", &"t_private", {"files": ["res://" + AudioManifest.PRIVATE_DIR + "generated.ogg"]})
	assert_eq(table.streams(&"effects", &"t_private"), [] as Array[AudioStream], "the game plays nothing in its place")
	assert_push_warning("cannot be loaded")


func test_the_credits_are_written_from_the_manifest() -> void:
	var section: String = AudioManifest.credits(_fixture())
	assert_string_contains(section, "Test tone 440 Hz, `tests/fixtures/audio/files/tone_a.wav`")
	assert_string_contains(section, "Python wave module")
	assert_string_contains(section, "CC0-1.0")
	assert_eq(AudioManifest.credits({"files": []}).split("\n")[1], "No sound files yet.")
	var text: String = FileAccess.get_file_as_string(CREDITS)
	var wanted: String = AudioManifest.with_section(text, AudioManifest.credits(AudioManifest.read()))
	if wanted != text:
		var file := FileAccess.open(CREDITS, FileAccess.WRITE)
		file.store_string(wanted)
		file.close()
	assert_eq(text, wanted, "CREDITS.md's audio section follows the manifest (written afresh now: commit it)")
	assert_eq(AudioManifest.with_section(wanted, AudioManifest.credits(AudioManifest.read())), wanted, "and stays so")
