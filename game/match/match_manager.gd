class_name MatchManager
extends BasicGameManager

##Loads the match, and hands the player's settings to the lobby whenever this player becomes its host. (The lobby takes them from nobody else.)


func _ready() -> void:
	super()
	lobby.authority_acknowleged.connect(_on_authority_acknowledged)


func _on_authority_acknowledged(is_host : bool) -> void:
	if is_host:
		lobby.trigger_set_match_settings(MatchOptions.load_from().to_dictionary())
