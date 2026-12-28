class_name MatchServer

##Runs one game: gives every player a lord, gathers their turns and advances the season once everybody has ended theirs.
##It is plain data and code, and knows players only by a number.

const MAX_ORDERS : int = 100 #in one turn, so nobody can flood the server

var world : World
var game_seed : int
var turn_log : Array[Dictionary] = [] #by season: the orders of every lord. With the seed and the names, enough to replay the game
var _lord_of_player : Dictionary = {}
var _turns : Dictionary = {} #lord id -> orders, of the players who have ended this season


##player_names: player number -> name, in the order the lords should have.
func _init(new_seed : int, player_names : Dictionary, settings : GameSettings = GameSettings.new()) -> void:
	game_seed = new_seed
	var names : Array[String] = []
	for player in player_names:
		_lord_of_player[player] = names.size()
		names.append(player_names[player])
	world = WorldGenerator.generate(game_seed, names, settings)


func players() -> Array:
	return _lord_of_player.keys()


##Takes a player's turn, and returns whether it was accepted. An order that breaks the rules is left out, and the rest of the turn still counts.
##The season says which one the turn was meant for, so a late message can't end the next one.
func end_turn(player : int, season : int, orders : Array) -> bool:
	if not _lord_of_player.has(player) or season != world.season or _turns.has(_lord_of_player[player]):
		return false
	_turns[_lord_of_player[player]] = orders.slice(0, MAX_ORDERS).filter(Orders.is_legal)
	return true


##Nobody waits for a player who has left. Their lord stays, and changes nothing any more.
func remove_player(player : int) -> void:
	_lord_of_player.erase(player)


##The names of the lords whose players haven't ended the season yet.
func waiting_for() -> Array[String]:
	var names : Array[String] = []
	for lord_id : int in _lord_of_player.values():
		if not _turns.has(lord_id):
			names.append(world.lords[lord_id].name)
	return names


##Advances the season if everybody is ready, and returns whether it did.
func advance_if_ready() -> bool:
	if _lord_of_player.is_empty() or not waiting_for().is_empty():
		return false
	turn_log.append(_turns)
	Simulation.advance(world, _turns)
	_turns = {}
	return true


func view_for(player : int) -> Dictionary:
	return WorldView.for_lord(world, _lord_of_player[player])
