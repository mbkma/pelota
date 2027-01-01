## Mods: what the example mod adds, what is refused, and saved games that need one.
extends TestSuite

## The example the documentation offers, too
const EXAMPLE: String = "res://tests/mods/example-mod"
const FOLDER: String = "user://tests/mods"
const ZIP: String = "user://tests/mod.zip"
const SAVE: String = "mod_match.tres"

static var _is_example_loaded: bool = false


func before_each() -> void:
	Mods.folder = FOLDER
	Mods.packed_folder = FOLDER.path_join("packed")
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_clear(FOLDER)
	Mods.scan()


func after_each() -> void:
	PlayerConfig.erase_section(Mods.SECTION)
	_clear(FOLDER)
	Mods.folder = "user://mods"
	Mods.packed_folder = "user://mods_packed"
	Mods.scan()
	SaveFiles.delete(SAVE)


func test_example_has_no_mistakes() -> void:
	var mod: Mod = Mod.open(EXAMPLE)
	Mods.examine(mod)
	check_equal(mod.errors, PackedStringArray(), "errors")
	for part: String in ["Players: 2", "Rackets: 1", "Venues: 1", "Languages: 1", "Gameplay: 1"]:
		check(part in mod.summary, "%s in '%s'" % [part, mod.summary])


func test_example_adds_its_things() -> void:
	_load_example()
	var player: PlayerData = Mods.players[0]
	check_equal(player.full_name(), "Tomás Exemplo", "name")
	check_equal([player.hand, player.backhand, player.rank], ["L", 1, 12], "facts")
	check_equal(player.stats.forehand, 90.0, "forehand")
	check_equal(player.racket, Mods.rackets[0], "racket")
	check_equal(player.appearance.kits().size(), 2, "outfits")
	check_equal(player.appearance.kit.logos.size(), 1, "logos")
	check_equal(player.resource_path, "mod://example-mod/players/tomas-exemplo", "path")
	var venue: Venue = Mods.venues[0]
	check_equal(venue.surface, CourtSurface.Type.HARD, "surface")
	check(venue.boards() is ImageTexture, "boards")
	check_equal(Venue.for_matches().back(), venue, "a venue for matches")
	check_equal(UiSettings.languages().back(), "pt", "language")


func test_example_changes_the_game() -> void:
	var sinner: PlayerData = load(ModPlayerBuilder.DATA_DIR + "sinner.tres")
	var clay: CourtSurface = CourtSurface.of_type(CourtSurface.Type.CLAY)
	var kits: int = sinner.appearance.kits().size()
	_load_example()
	check_equal(load(sinner.resource_path), sinner, "the same Sinner")
	check(sinner.appearance.kits().size() in [kits, kits + 1], "one more outfit at most")
	check_equal(sinner.appearance.kits().back().display_name, "Example", "the new outfit")
	check_near(clay.speed_retention, 0.45, 0.001, "slower clay")
	var towel: Texture2D = load("res://scenes/environments/venues/tour/towel.png")
	check(towel is ImageTexture, "the towel is replaced")
	TranslationServer.set_locale("pt")
	check_equal(tr("Modes"), "Modos", "Portuguese")
	TranslationServer.set_locale("en")


func test_saved_game_names_the_mod() -> void:
	_load_example()
	var saved := SavedMatch.new()
	saved.players.assign([Mods.players[0], GlobalGameData.get_ranked_players()[0]])
	saved.venue = Mods.venues[0]
	SaveFiles.save_resource(saved, SAVE)
	check(FileAccess.get_size(SaveFiles.path(SAVE)) < 4000, "the save has no copy of the mod")
	var loaded: SavedMatch = SaveFiles.load_resource(SAVE)
	check_equal(loaded.players[0], Mods.players[0], "player")
	check_equal(loaded.venue, Mods.venues[0], "venue")


func test_career_of_a_mod_player() -> void:
	_load_example()
	var players: Array[PlayerData] = GlobalGameData.get_ranked_players()
	if Mods.players[0] not in players:
		players.append(Mods.players[0])
	Season.create(players, Mods.players[0], 3).save()
	var loaded: Season = Season.load_saved()
	check_equal(loaded.player, Mods.players[0], "player")
	check_equal(loaded.rank_of(loaded.player) > 0, true, "ranked")
	SaveFiles.delete(Season.FILE_NAME)


func test_saved_game_without_its_mod_is_kept() -> void:
	var file := FileAccess.open(SaveFiles.path(SAVE), FileAccess.WRITE)
	file.store_string(
		(
			'[gd_resource type="Resource" format=3]\n\n'
			+ '[ext_resource type="Resource" path="mod://gone/players/nobody" id="1"]\n\n'
			+ '[resource]\nmetadata/player = ExtResource("1")\n'
		)
	)
	file.close()
	check_equal(SaveFiles.missing_mods(SAVE), PackedStringArray(["gone"]), "what is missing")
	check_equal(SaveFiles.load_resource(SAVE), null, "not loaded")
	check(FileAccess.file_exists(SaveFiles.path(SAVE)), "still there")


func test_pack_and_install() -> void:
	check_equal(Mod.open(EXAMPLE).archive.pack(ZIP), OK, "packed")
	var mod: Mod = Mods.install(ZIP)
	check_equal(mod.errors, PackedStringArray(), "errors")
	check(mod.is_enabled and not mod.is_loaded and Mods.needs_restart(), "on after a new start")
	check_equal(Mods.all.size(), 1, "one mod")
	check_equal(Mods.install(ZIP).errors, PackedStringArray(), "installed again")
	check_equal(Mods.all.size(), 1, "still one mod")
	Mods.set_enabled(Mods.all[0], false)
	check(not Mods.needs_restart(), "off again")


## The older version may have any file name, like the one it was downloaded with.
func test_update_takes_the_place_of_the_old_zip() -> void:
	_zip({"mod.json": _manifest()})
	DirAccess.make_dir_recursive_absolute(Mods.folder)
	DirAccess.copy_absolute(ZIP, Mods.folder.path_join("old name (1).zip"))
	Mods.scan()
	check_equal(Mods.install(ZIP).errors, PackedStringArray(), "errors")
	check_equal(
		DirAccess.get_files_at(Mods.folder), PackedStringArray(["test-mod.zip"]), "only the new one"
	)


func test_mod_the_game_crashed_over_is_off() -> void:
	_zip({"mod.json": _manifest()})
	check(Mods.install(ZIP).is_enabled, "on")
	# As it is left when the game ends in the middle of loading it
	PlayerConfig.set_config(Mods.SECTION, Mods.LOADING_KEY, "test-mod")
	Mods._turn_off_crashed_mod()
	Mods.scan()
	check(not Mods.find("test-mod").is_enabled, "off")
	check_equal(Mods.crashed_mod, "test-mod", "named in the menu")
	Mods._turn_off_crashed_mod()
	check_equal(Mods.crashed_mod, "", "once")


func test_zip_of_a_folder() -> void:
	_zip({"my mod/mod.json": _manifest(), "__MACOSX/x": "", "my mod/.DS_Store": ""})
	check_equal(Mod.open(ZIP).errors, PackedStringArray(), "errors")


func test_code_is_refused() -> void:
	for file: String in [
		"run.gd", "x.tscn", "x.tres", "x.res", "x.pck", "x.gdextension", "x.so", "x.dll", "x.exe"
	]:
		_zip({"mod.json": _manifest(), file: "x"})
		check_equal(Mod.open(ZIP).errors.size(), 1, file)
		check(Mods.install(ZIP).errors.size() == 1, "%s is not installed" % file)
	check(Mods.all.is_empty(), "nothing installed")


func test_paths_out_of_the_mod_are_refused() -> void:
	for file: String in [
		"../x.json", "a/../../x.json", "/x.json", "C:/x.json", "a\\x.json", "a//x.png"
	]:
		_zip({"mod.json": _manifest(), file: "{}"})
		check_equal(Mod.open(ZIP).errors.size(), 1, file)


func test_damaged_zips_are_refused() -> void:
	_zip({"mod.json": _manifest()})
	var good: PackedByteArray = FileAccess.get_file_as_bytes(ZIP)
	var end: int = good.size() - ModArchive.ZIP_END_SIZE
	var entry: int = good.decode_u32(end + 16)
	# Where a number is changed, and to what
	var changes: Dictionary[String, Array] = {
		"size": [entry + 24, ModArchive.MAX_FILE_SIZE + 1],
		"start of the directory": [end + 16, 0],
		"size of the directory": [end + 12, 0x7FFFFFFF],
		"length of the name": [entry + 28, 0xFFFF],
		"encrypted": [entry + 8, 1 | 8 << 16],
	}
	for what in changes:
		var bad: PackedByteArray = good.duplicate()
		bad.encode_u32(changes[what][0], changes[what][1])
		_store(ZIP, bad)
		check_equal(Mod.open(ZIP).errors.size(), 1, what)
	for length: int in [0, 10, end, good.size() - 1]:
		_store(ZIP, good.slice(0, length))
		check_equal(Mod.open(ZIP).errors.size(), 1, "only %d bytes" % length)
	_store(ZIP, good + good.slice(end))
	check_equal(Mod.open(ZIP).errors.size(), 1, "two ends")


func test_huge_pictures_are_refused() -> void:
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGB8)
	var png: PackedByteArray = image.save_png_to_buffer()
	# The width, where it is only written in the header
	png[16] = 0x7F
	var racket: String = '{"like": "wilson_blade", "model": "X", "frame": "x.png"}'
	_zip({"mod.json": _manifest(), "rackets/x.json": racket, "x.png": png})
	_check_mistake("larger than 4096 pixels")


func test_mistakes_are_named() -> void:
	var racket: String = '{"like": "wilson_blade", %s}'
	var cases: Dictionary[String, Array] = {
		"is unknown": ["rackets/x.json", racket % '"modle": "X"'],
		"has to be one of: aero, box": ["rackets/y.json", racket % '"shape": "../box"'],
		"There is no picture": ["rackets/z.json", racket % '"frame": "res://icon.png"'],
		"line 2": ["rackets/x.json", '{\n"like" "x"}'],
		"no such kind of file": ["racket/x.json", "{}"],
		"no such file to replace": ["replace/scenes/nothing.png", "x"],
		"has to be from 0.3 to 1.0": ["tuning/x.json", '{"clay": {"speed_retention": 7}}'],
		"has to be a number": ["tuning/x.json", '{"clay": {"speed_retention": "x"}}'],
		"letters that are not allowed": ["rackets/x.json", racket % '"model": "[url]"'],
		"needs the same %": ["translations/pt.po", 'msgid "%d m"\nmsgstr "%s m"\n'],
		"is missing": ["players/x.json", '{"last_name": "X"}'],
	}
	for message in cases:
		_zip({"mod.json": _manifest(), cases[message][0]: cases[message][1]})
		_check_mistake(message)


func test_manifest_is_checked() -> void:
	for change: Dictionary in [
		{"id": "../x"},
		{"id": "Mod"},
		{"name": ""},
		{"homepage": "file:///etc/passwd"},
		{"game_version": "99.0.0"},
		{"format": 2},
		{"version": "1/2"},
		{"script": "x"},
	]:
		var manifest: Dictionary = JSON.parse_string(_manifest())
		manifest.merge(change, true)
		_zip({"mod.json": JSON.stringify(manifest)})
		check_equal(Mod.open(ZIP).errors.size(), 1, str(change))


func test_menu_lists_mods() -> void:
	Mod.open(EXAMPLE).archive.pack(ZIP)
	Mods.install(ZIP)
	var menu: ModsMenu = load("res://scenes/menus/mods_menu/mods_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	check_equal(menu._rows.get_child_count(), 1, "rows")
	check("Example Mod" in menu._name_label.text, "details")
	check(menu._restart_button.visible, "restart")
	menu.queue_free()


func _check_mistake(message: String) -> void:
	var mod: Mod = Mod.open(ZIP)
	Mods.examine(mod)
	check(message in "\n".join(mod.errors), "'%s' in %s" % [message, mod.errors])


## Loads the example as at the start of the game, once for all tests.
func _load_example() -> void:
	if _is_example_loaded:
		return
	_is_example_loaded = true
	Mod.open(EXAMPLE).archive.pack(FOLDER.path_join("example-mod.zip"))
	PlayerConfig.set_config(Mods.SECTION, "example-mod", true)
	Mods.scan()
	Mods._apply_replacements()
	Mods._load_contents()
	check(Mods.all[0].is_loaded, "loaded: %s" % Mods.all[0].errors)


func _manifest() -> String:
	return '{"id": "test-mod", "name": "Test Mod"}'


## Makes the zip with `files`: texts or bytes by their names
func _zip(files: Dictionary) -> void:
	var packer := ZIPPacker.new()
	packer.open(ZIP)
	for file: String in files:
		packer.start_file(file)
		var data: Variant = files[file]
		packer.write_file(data.to_utf8_buffer() if data is String else data)
		packer.close_file()
	packer.close()


func _store(path: String, data: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(data)


func _clear(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for sub_folder in DirAccess.get_directories_at(folder):
		_clear(folder.path_join(sub_folder))
		DirAccess.remove_absolute(folder.path_join(sub_folder))
