extends TestCase

const PATH : String = "user://test_match_options.cfg"


func test_settings_page_saves_changes() -> void:
	DirAccess.remove_absolute(PATH)
	var page : SettingsMenu = _open_page()
	check(page.get_node("%MapEditing").button_pressed, "map editing is on until somebody turns it off")
	check_equal(page.get_node("%ComputerLords").value, 1.0, "computer lords until somebody changes it")
	check_equal(page.get_node("%ThreeLordMap").selected, HomeLands.WEDGES, "map until somebody changes it")
	page.get_node("%MapEditing").button_pressed = false
	page.get_node("%ComputerLords").value = 2.0
	page.get_node("%ThreeLordMap").select(HomeLands.T_SHAPE)
	page.get_node("%ThreeLordMap").item_selected.emit(HomeLands.T_SHAPE)
	check(not MatchOptions.load_from(PATH).map_editing, "saved")
	check_equal(MatchOptions.load_from(PATH).computer_lords, 2, "computer lords saved")
	check_equal(MatchOptions.load_from(PATH).three_lord_map, HomeLands.T_SHAPE, "map saved")
	check_equal(_open_page().get_node("%ThreeLordMap").selected, HomeLands.T_SHAPE, "map shown the next time")
	check(not _open_page().get_node("%MapEditing").button_pressed, "shown the next time")
	DirAccess.remove_absolute(PATH)


func test_nonsense_keeps_the_defaults() -> void:
	check_equal(MatchOptions.from_dictionary({"computer_lords": 99}).computer_lords, NpcLord.NAMES.size(), "far too many")
	check_equal(MatchOptions.from_dictionary({"computer_lords": "two"}).computer_lords, 1, "not a number")
	check_equal(MatchOptions.from_dictionary({"three_lord_map": 99}).three_lord_map, HomeLands.NAMES.size() - 1, "no such map")
	for nonsense : Dictionary in [{}, {"map_editing": "no"}, {"something": 1}]:
		check(MatchOptions.from_dictionary(nonsense).map_editing, str(nonsense))


func test_a_new_host_hands_over_their_settings() -> void:
	var lobby : Lobby = Lobby.new()
	lobby.is_master = true #(as in single player)
	var manager : MatchManager = MatchManager.new()
	manager.lobby = lobby
	lobby.authority_acknowleged.connect(manager._on_authority_acknowledged)
	lobby.authority_acknowleged.emit(false)
	check_equal(lobby.match_settings, {}, "not the host")
	lobby.authority_acknowleged.emit(true)
	check_equal(lobby.match_settings, MatchOptions.load_from().to_dictionary(), "the host's settings")
	manager.free()
	lobby.free()


func _open_page() -> SettingsMenu:
	var page : SettingsMenu = load("res://game/ui/settings_menu.tscn").instantiate()
	page.options_path = PATH
	add_child(page)
	return page
