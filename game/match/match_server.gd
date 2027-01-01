class_name MatchServer

##Runs one game: gives every player a lord, adds the computer's, lets the first of them edit the map, then gathers everybody's turns and advances the season once all
##have ended theirs.
##It is plain data and code, and knows players only by a number.

const MAX_ORDERS : int = 100 #in one turn, so nobody can flood the server

var world : World
var game_seed : int
var started : bool = false #until then the map can be edited, and nobody lives on it
var land : PackedByteArray #the map the game started with
var turn_log : Array[Dictionary] = [] #by season: the orders of every lord. With the seed, the names and the land, enough to replay the game
var _lord_of_player : Dictionary = {}
var _npc_lords : Array[int] = [] #lord ids
var _view : Dictionary = {} #see view_for_everybody, or empty until somebody needs it
var _ahead : World = null #a copy of the world on its way through the next season, or null
var _ahead_orders : Dictionary #the early orders it goes by
var _ahead_steps : Array[Callable] = [] #those still to take
var _turns : Dictionary = {} #lord id -> orders, of the players who have ended this season, and of the computer's lords once they have planned


##player_names: player number -> name, in the order the lords should have. The computer's lords come after them.
func _init(new_seed : int, player_names : Dictionary, npc_count : int = 0, settings : GameSettings = GameSettings.new()) -> void:
	game_seed = new_seed
	var names : Array[String] = []
	for player in player_names:
		_lord_of_player[player] = names.size()
		names.append(player_names[player])
	for i in npc_count:
		_npc_lords.append(names.size())
		names.append(NpcLord.NAMES[i])
	world = WorldGenerator.lay_out(game_seed, names, settings)


func players() -> Array:
	return _lord_of_player.keys()


##The player who may edit the map and start the game: the lobby's host, who is always its first member.
func map_editor() -> int:
	return _lord_of_player.keys()[0]


##Starts the game on this map, and returns whether it did.
func start_game(player : int, edited_land : PackedByteArray) -> bool:
	if started or not _lord_of_player.has(player) or player != map_editor() or not WorldGenerator.is_legal_map(world, edited_land):
		return false
	land = edited_land
	WorldGenerator.settle(world, land)
	_view = {}
	started = true
	return true


##Takes a player's turn, and returns whether it was accepted. An order that breaks the rules is left out, and the rest of the turn still counts.
##The season says which one the turn was meant for, so a late message can't end the next one.
func end_turn(player : int, season : int, orders : Array) -> bool:
	if not started or not _lord_of_player.has(player) or season != world.season or _turns.has(_lord_of_player[player]):
		return false
	_turns[_lord_of_player[player]] = _legal(orders)
	if Simulation.early_orders(_turns) != _ahead_orders:
		_ahead = null #(it starts again with these)
	return true


func _legal(orders : Array) -> Array:
	return orders.slice(0, MAX_ORDERS).filter(Orders.is_legal)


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
	if not started or _lord_of_player.is_empty() or not waiting_for().is_empty():
		return false
	_plan_computer_turns()
	turn_log.append(_turns)
	if _ahead != null and _ahead_orders == Simulation.early_orders(_turns):
		for step in _ahead_steps:
			step.call()
		Simulation.finish(_ahead, _turns)
		world = _ahead
	else:
		Simulation.advance(world, _turns)
	_ahead = null
	_turns = {}
	_view = {}
	return true


func _plan_computer_turns() -> void:
	for lord_id in _npc_lords:
		if not _turns.has(lord_id):
			_turns[lord_id] = _legal(NpcLord.plan(view_for_everybody().merged(WorldView.only_for(world, lord_id)), world.settings))


##Takes one step of the next season while the players are planning, as if those who haven't ended theirs changed nothing. Often only taxes and marches
##change, which come last, and then there is little left to do once everybody is ready. It should be called all the time.
func work_ahead() -> void:
	if not started or _lord_of_player.is_empty():
		return
	if _ahead == null:
		_plan_computer_turns()
		_ahead = Copier.copy_world(world)
		_ahead_orders = Simulation.early_orders(_turns)
		_ahead_steps = Simulation.steps(_ahead, _ahead_orders)
	elif not _ahead_steps.is_empty():
		_ahead_steps.pop_front().call()


##What all players see of the world as it is now.
func view_for_everybody() -> Dictionary:
	if _view.is_empty():
		_view = WorldView.for_everybody(world)
	return _view


##What only one player sees. map_editor is the lord whose player is editing the map, or World.NOBODY once the game has started.
func view_only_for(player : int) -> Dictionary:
	var view : Dictionary = WorldView.only_for(world, _lord_of_player[player])
	view.map_editor = World.NOBODY if started else _lord_of_player[map_editor()]
	return view
