class_name MatchOptions

##What a player chose on the settings page. Every player has their own, and a match goes by those of its host: MatchManager hands them to the
##lobby, and only the server reads them.

const PATH : String = "user://match_options.cfg"
const SECTION : String = "options"

var map_editing : bool = true #whether the host can edit the map before the game starts
var computer_lords : int = 1 #how many play along
var three_lord_map : int = HomeLands.T_SHAPE #which map a game of three gets


static func load_from(path : String = PATH) -> MatchOptions:
	var file : ConfigFile = ConfigFile.new()
	var saved : Dictionary = {}
	if file.load(path) == OK and file.has_section(SECTION): #(there is no file until something is changed)
		for key in file.get_section_keys(SECTION):
			saved[key] = file.get_value(SECTION, key)
	return from_dictionary(saved)


func save_to(path : String = PATH) -> void:
	var file : ConfigFile = ConfigFile.new()
	var options : Dictionary = to_dictionary()
	for key : String in options:
		file.set_value(SECTION, key, options[key])
	var error : Error = file.save(path)
	if error != OK:
		push_warning("Cannot save the settings: %s" % error_string(error))


func to_dictionary() -> Dictionary:
	return {"map_editing": map_editing, "computer_lords": computer_lords, "three_lord_map": three_lord_map}


##Anything missing, or of the wrong type, keeps its default: this comes from a file or another player.
static func from_dictionary(dictionary : Dictionary) -> MatchOptions:
	var options : MatchOptions = MatchOptions.new()
	if dictionary.get("map_editing") is bool:
		options.map_editing = dictionary.map_editing
	if dictionary.get("computer_lords") is int:
		options.computer_lords = clampi(dictionary.computer_lords, 0, NpcLord.NAMES.size())
	if dictionary.get("three_lord_map") is int:
		options.three_lord_map = clampi(dictionary.three_lord_map, 0, HomeLands.NAMES.size() - 1)
	return options
