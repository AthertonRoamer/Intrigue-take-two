class_name Match
extends Node

##The game as the lobby loads it, on every peer. The server's copy (in single player, the player's own) runs the MatchServer. All others only send
##turns and show the views they are sent.

signal view_received(view : Dictionary)
signal waiting_changed(names : Array)

const PART_SIZE : int = 32 * 1024 #bytes of a view sent at once. WebRTC drops what is too big for it, without telling anybody
const STEP_PAUSE : float = 0.1 #seconds between two steps of the next season, so the game stays smooth while the server works ahead

var lobby : Lobby
var server : MatchServer #only on the server

var _until_step : float = 0.0 #seconds
var _received : PackedByteArray = PackedByteArray() #the parts of the next view so far


func _ready() -> void:
	lobby = (get_parent() as GameManager).lobby
	if not lobby.has_local_player(): #the lobby process has nobody to show the game to
		$MatchScreen.queue_free()


func _process(delta : float) -> void:
	_until_step -= delta
	if server != null and _until_step <= 0.0:
		server.work_ahead()
		_until_step = STEP_PAUSE


func start() -> void: #everybody has loaded the game
	if not lobby.is_master:
		return
	var names : Dictionary = {}
	for member in lobby.members:
		names[member.id] = member.name
	var options : MatchOptions = MatchOptions.from_dictionary(lobby.match_settings)
	var settings : GameSettings = GameSettings.new()
	settings.three_lord_map = options.three_lord_map
	server = MatchServer.new(randi(), names, options.computer_lords, settings)
	if not options.map_editing:
		server.start_game(server.map_editor(), server.world.land_kinds())
	Main.output("Game seed: %d" % server.game_seed)
	lobby.member_left.connect(_on_member_left)
	_send_views()


func end() -> void:
	$NetworkUnloader.initiate_unload()


func start_game(land : PackedByteArray) -> void:
	submit_map.rpc_id(1, land)


func end_season(season : int, orders : Array) -> void:
	submit_turn.rpc_id(1, season, orders)


func leave() -> void: #the lobby's host ends the match for everybody, others only leave it
	if lobby.has_authority:
		lobby.trigger_request_end_game()
	else:
		Main.mode.leave_lobby()


@rpc("any_peer", "call_local", "reliable")
func submit_map(land : PackedByteArray) -> void:
	if server != null and server.start_game(multiplayer.get_remote_sender_id(), land):
		_send_views()


@rpc("any_peer", "call_local", "reliable")
func submit_turn(season : int, orders : Array) -> void:
	if server != null and server.end_turn(multiplayer.get_remote_sender_id(), season, orders):
		_continue()


@rpc("authority", "call_local", "reliable")
func receive_view_part(part : PackedByteArray) -> void: #(they arrive in order)
	_received.append_array(part)


##The last part of a view: what only this player is told.
@rpc("authority", "call_local", "reliable")
func receive_own_view(own_view : Dictionary) -> void:
	var packed_view : PackedByteArray = _received
	_received = PackedByteArray()
	view_received.emit(bytes_to_var(packed_view.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)).merged(own_view))


@rpc("authority", "call_local", "reliable")
func receive_waiting(names : Array) -> void:
	waiting_changed.emit(names)


func _continue() -> void:
	if not server.started or server.advance_if_ready(): #(before the start, somebody else may be editing the map now)
		_send_views()
	else:
		for player : int in server.players():
			receive_waiting.rpc_id(player, server.waiting_for())


func _send_views() -> void:
	var packed_view : PackedByteArray = var_to_bytes(server.view_for_everybody()).compress(FileAccess.COMPRESSION_GZIP) #(a view is large, and mostly repeats)
	for player : int in server.players():
		for start in range(0, packed_view.size(), PART_SIZE):
			receive_view_part.rpc_id(player, packed_view.slice(start, start + PART_SIZE))
		receive_own_view.rpc_id(player, server.view_only_for(player))


func _on_member_left(member : LobbyMember) -> void:
	server.remove_player(member.id)
	_continue()


func _on_network_unloader_cease_rpcs_request_received() -> void:
	server = null #no more turns, so nothing is sent any more
	if lobby.member_left.is_connected(_on_member_left):
		lobby.member_left.disconnect(_on_member_left)
	$NetworkUnloader.register_as_ceased()
