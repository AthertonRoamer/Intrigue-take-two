extends TestCase

##A whole match over ENet, with a lobby process's peer and two players inside this one process, each with its own MultiplayerAPI.

const PORT : int = 34567
const MATCH_SCENE : PackedScene = preload("res://game/match/match.tscn")
const TIMEOUT_MSEC : int = 5000

var _matches : Array[Match] = [] #the server's, then the players'
var _views : Dictionary = {} #match -> the last view it got
var _lobbies : Array[Lobby] = []


func test_two_players_play_over_the_network() -> void:
	var server_peer : ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	server_peer.set_bind_ip("127.0.0.1")
	check_equal(server_peer.create_server(PORT), OK, "server")
	var server_branch : Node = _add_branch(server_peer)
	var branches : Array[Node] = [server_branch]
	for i in 2:
		var peer : ENetMultiplayerPeer = ENetMultiplayerPeer.new()
		peer.create_client("127.0.0.1", PORT)
		branches.append(_add_branch(peer))
	check(await _until(func() -> bool: return server_branch.multiplayer.get_peers().size() == 2), "the players connect")

	var members : Array[LobbyMember] = []
	for i in 2:
		var member : LobbyMember = LobbyMember.new()
		member.id = branches[i + 1].multiplayer.get_unique_id()
		member.name = ["Ada", "Bo"][i]
		members.append(member)
	for branch in branches:
		_add_match(branch, members, branch == server_branch)
	for game in _matches:
		game.start()
	var ada : Match = _matches[1]
	var bo : Match = _matches[2]
	check(await _until(func() -> bool: return _views.size() == 2), "both players get a first view")
	check(not _views.has(_matches[0]), "the server isn't a player")
	check_equal([_views[ada].you, _views[bo].you], [0, 1], "lords")
	check(ada.server == null, "a player's machine runs no server")

	check(bo.get_node("MatchScreen/%EndSeason").disabled and not ada.get_node("MatchScreen/%EndSeason").disabled, "only Ada can start")
	var land : PackedByteArray = _matches[0].server.world.land_kinds()
	var painted : int = land.find(Land.PASTURE)
	ada.get_node("MatchScreen/%MapEditor").kind = Land.MINE
	ada.get_node("MatchScreen/%Map").points_selected.emit([painted] as Array[int])
	ada.get_node("MatchScreen/%EndSeason").pressed.emit()
	check(await _until(func() -> bool: return _views[bo].map_editor == World.NOBODY), "the game starts for Bo")
	check_equal(_views[bo].regions[painted / 16].points[painted % 16].kind, Land.MINE, "Bo sees Ada's mine")

	ada.end_season(1, [Orders.set_tax(0.55)])
	check(await _until(func() -> bool: return ada.get_node("MatchScreen/%Status").text == "Waiting for Bo"), "Ada sees who is late")
	check_equal(_views[bo].season, 1, "season before Bo is done")
	var world : World = _matches[0].server.world
	var home : int = world.towns[5].region
	var next_door : int = range(world.region_lord.size()).filter(func(region : int) -> bool:
		return world.are_neighbours(region, home) and world.towns.all(func(town : Town) -> bool: return town.region != region))[0]
	check_equal(_views[ada].regions[next_door].soldiers, 0, "soldiers next to Bo's city")
	bo.end_season(1, [Orders.march(home, next_door, 6, false)])
	check(await _until(func() -> bool: return _views[ada].season == 2 and _views[bo].season == 2), "both see the next season")
	check_equal(_views[bo].lords[0].tax_rate, 0.55, "Ada's tax, as Bo sees it")
	check_equal(_views[ada].regions[next_door].lord, 1, "whose region it is, as Ada sees it")
	check(_views[ada].regions[next_door].soldiers > 0, "Ada doesn't see Bo's march")

	ada.end_season(2, [])
	_lobbies[0].member_left.emit(members[1])
	check(await _until(func() -> bool: return _views[ada].season == 3), "the game goes on when Bo leaves")

	for game in _matches:
		game.get_parent().get_parent().multiplayer.multiplayer_peer.close()
	for lobby in _lobbies:
		lobby.free()


##A browser drops whatever doesn't fit into this buffer, and then waits for the next season forever.
func test_a_long_game_of_four_fits_through_webrtc() -> void:
	var world : World = make_world(["Ada", "Bo", "Cy", "Di"])
	play(world, 6, 0.1)
	var view_size : int = var_to_bytes(WorldView.for_lord(world, 0)).compress(FileAccess.COMPRESSION_GZIP).size()
	check(view_size > 2 * Match.PART_SIZE, "a view of %d bytes needs several parts" % view_size)
	var buffer : int = ProjectSettings.get_setting("network/limits/webrtc/max_channel_in_buffer_kb") * 1024
	check(buffer > 10 * view_size, "a buffer of %d bytes for a view of %d" % [buffer, view_size])


func test_host_settings_can_skip_the_map_editor() -> void:
	var branch : Node = Node.new()
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var ada : LobbyMember = LobbyMember.new()
	ada.id = 1
	_add_match(branch, [ada], true)
	_lobbies[0].single_player = true
	_lobbies[0].match_settings = {"map_editing": false, "computer_lords": 1}
	_matches[0].start()
	check_equal(_views[_matches[0]].map_editor, World.NOBODY, "nobody edits")
	check_equal(_views[_matches[0]].agents.size(), 2 * people_of_a_lord(), "people, the computer lord's included")
	_lobbies[0].free()


func _add_branch(peer : MultiplayerPeer) -> Node:
	var branch : Node = Node.new()
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	branch.multiplayer.multiplayer_peer = peer
	return branch


func _add_match(branch : Node, members : Array[LobbyMember], is_server : bool) -> void:
	var lobby : Lobby = Lobby.new() #(only holds the data here, outside the tree)
	lobby.is_master = is_server
	lobby.members = members.duplicate()
	lobby.match_settings = {"computer_lords": 0}
	_lobbies.append(lobby)
	var manager : GameManager = GameManager.new()
	manager.name = "GameManager"
	manager.lobby = lobby
	branch.add_child(manager)
	var game : Match = MATCH_SCENE.instantiate()
	game.view_received.connect(func(view : Dictionary) -> void: _views[game] = view)
	manager.add_child(game)
	_matches.append(game)


func _until(condition : Callable) -> bool:
	var deadline : int = Time.get_ticks_msec() + TIMEOUT_MSEC
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await get_tree().process_frame
	return true
