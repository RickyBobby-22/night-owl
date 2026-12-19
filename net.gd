extends RefCounted
# Unified host-authoritative Co-op Networking Layer for Night Owl.
# Supports:
#   1. Steamworks Spacewar (AppID 480) P2P Lobbies & Friends Invites (when GodotSteam is present)
#   2. Direct UDP ENet LAN / IP Co-op (always available, zero dependencies, testable locally)
#   3. Offline Solo play (with Dee AI crewmate)
const VERSION := "1.0.0"
const DEFAULT_PORT := 7777
const MAX_PLAYERS := 4

var g
var mode := "solo"           # solo · enet_host · enet_client · steam_host · steam_client
var status := "SOLO"
var local_name := "PLAYER"
var local_slot := 0          # 0 = host, 1..3 = clients

# Steamworks (dynamically bound so the project runs cleanly in both GodotSteam and vanilla Godot)
var steam = null
var steam_ready := false
var steam_id := 0
var steam_lobby_id := 0
var steam_host_id := 0
var steam_lobbies: Array = []   # [{id, name, members}]

# ENet fallback
var enet: ENetMultiplayerPeer = null

# Peer tracking (Host side): peer_key -> {slot, name, input}
var peers := {}
var sync_t := 0.0
var prop_sync_t := 0.0
var input_t := 0.0

func _init(game) -> void:
	g = game
	if OS.has_environment("USERNAME"):
		local_name = OS.get_environment("USERNAME").to_upper().substr(0, 12)
	_init_steam()

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	steam = Engine.get_singleton("Steam")
	var init_res: Dictionary = steam.call("steamInitEx") if steam.has_method("steamInitEx") else {"status": 0}
	var st: int = int(init_res.get("status", 1))
	if st == 0:
		steam_ready = true
		steam_id = int(steam.call("getSteamID"))
		var sn: String = String(steam.call("getPersonaName"))
		if sn != "":
			local_name = sn.to_upper().substr(0, 12)
		if steam.has_signal("lobby_created"):
			steam.connect("lobby_created", _on_steam_lobby_created)
		if steam.has_signal("lobby_joined"):
			steam.connect("lobby_joined", _on_steam_lobby_joined)
		if steam.has_signal("lobby_chat_update"):
			steam.connect("lobby_chat_update", _on_steam_lobby_chat_update)
		if steam.has_signal("join_requested"):
			steam.connect("join_requested", _on_steam_join_requested)
		if steam.has_signal("lobby_match_list"):
			steam.connect("lobby_match_list", _on_steam_lobby_list)
		if steam.has_signal("p2p_session_request"):
			steam.connect("p2p_session_request", _on_steam_p2p_request)
		status = "STEAM READY (SPACEWAR 480)"
		# Auto-join if launched from a Steam Friend invite (+connect_lobby <id>)
		var args := OS.get_cmdline_args()
		var idx := args.find("+connect_lobby")
		if idx >= 0 and idx + 1 < args.size():
			join_steam(int(args[idx + 1]))

func is_host() -> bool:
	return mode in ["solo", "enet_host", "steam_host"]

func is_client() -> bool:
	return mode in ["enet_client", "steam_client"]

func is_coop() -> bool:
	return mode != "solo"

func peer_count() -> int:
	return 1 + peers.size()

# ---------------------------------------------------------------- connection lifecycle
func disconnect_all() -> void:
	if enet != null:
		enet.close()
		enet = null
	if steam_ready and steam_lobby_id != 0:
		steam.call("leaveLobby", steam_lobby_id)
		steam_lobby_id = 0
		steam_host_id = 0
	peers.clear()
	mode = "solo"
	local_slot = 0
	status = "STEAM READY" if steam_ready else "SOLO"

func host_enet(port := DEFAULT_PORT) -> bool:
	disconnect_all()
	enet = ENetMultiplayerPeer.new()
	var err := enet.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		status = "HOST FAILED (PORT %d)" % port
		enet = null
		return false
	mode = "enet_host"
	local_slot = 0
	status = "HOSTING LAN :%d" % port
	g.toast("Co-op LAN host open on port %d" % port)
	return true

func join_enet(ip: String, port := DEFAULT_PORT) -> bool:
	disconnect_all()
	enet = ENetMultiplayerPeer.new()
	var err := enet.create_client(ip, port)
	if err != OK:
		status = "CONNECT FAILED"
		enet = null
		return false
	mode = "enet_client"
	local_slot = 1
	status = "CONNECTING TO %s:%d..." % [ip, port]
	return true

func host_steam(public_lobby := true) -> bool:
	if not steam_ready:
		status = "STEAM NOT RUNNING (USE LAN/IP)"
		g.toast("Start Steam to host a Spacewar lobby, or use Direct LAN/IP.")
		return false
	disconnect_all()
	mode = "steam_host"
	local_slot = 0
	status = "CREATING STEAM LOBBY..."
	# LOBBY_TYPE_PUBLIC = 2, LOBBY_TYPE_FRIENDS_ONLY = 1
	steam.call("createLobby", 2 if public_lobby else 1, MAX_PLAYERS)
	return true

func join_steam(lobby_id: int) -> bool:
	if not steam_ready or lobby_id <= 0:
		status = "STEAM NOT RUNNING"
		return false
	disconnect_all()
	mode = "steam_client"
	status = "JOINING STEAM LOBBY..."
	steam.call("joinLobby", lobby_id)
	return true

func refresh_steam_lobbies() -> void:
	if not steam_ready:
		return
	steam_lobbies.clear()
	steam.call("addRequestLobbyListDistanceFilter", 3) # WORLDWIDE
	steam.call("addRequestLobbyListStringFilter", "game", "NightOwl", 0)
	steam.call("requestLobbyList")

func open_steam_invite() -> void:
	if steam_ready and steam_lobby_id != 0:
		steam.call("activateGameOverlayInviteDialog", steam_lobby_id)

# ---------------------------------------------------------------- Steam callbacks
func _on_steam_lobby_created(connect_code: int, lobby_id: int) -> void:
	if connect_code != 1:
		status = "STEAM LOBBY ERROR %d" % connect_code
		mode = "solo"
		return
	steam_lobby_id = lobby_id
	steam_host_id = steam_id
	steam.call("setLobbyData", lobby_id, "game", "NightOwl")
	steam.call("setLobbyData", lobby_id, "name", local_name + "'S CREW")
	steam.call("setLobbyData", lobby_id, "ver", VERSION)
	DisplayServer.clipboard_set(str(lobby_id))
	status = "STEAM LOBBY %d (COPIED!)" % lobby_id
	g.toast("Steam Lobby ready! Code copied to clipboard.")

func _on_steam_lobby_joined(lobby_id: int, _perms: int, _locked: bool, resp: int) -> void:
	if resp != 1:
		status = "FAILED TO JOIN LOBBY"
		mode = "solo"
		return
	steam_lobby_id = lobby_id
	steam_host_id = int(steam.call("getLobbyOwner", lobby_id))
	if steam_host_id == steam_id:
		mode = "steam_host"
		local_slot = 0
		status = "STEAM HOST %d" % lobby_id
	else:
		mode = "steam_client"
		status = "CONNECTED TO STEAM CREW"
		send_to_host({"t": "hello", "name": local_name}, true)

func _on_steam_lobby_chat_update(_lobby_id: int, changed_id: int, _making_id: int, state: int) -> void:
	# 2 = LEFT, 4 = DISCONNECTED
	if is_host() and (state & 2 != 0 or state & 4 != 0) and peers.has(changed_id):
		var slot: int = peers[changed_id].slot
		var nm: String = peers[changed_id].name
		peers.erase(changed_id)
		g.on_peer_left(slot, nm)

func _on_steam_join_requested(lobby_id: int, _friend_id: int) -> void:
	join_steam(lobby_id)

func _on_steam_lobby_list(lobbies: Array) -> void:
	steam_lobbies.clear()
	for lid in lobbies:
		var nm: String = String(steam.call("getLobbyData", lid, "name"))
		var cnt: int = int(steam.call("getNumLobbyMembers", lid))
		if nm == "":
			nm = "NIGHT OWL CREW"
		steam_lobbies.append({"id": int(lid), "name": nm, "members": cnt})

func _on_steam_p2p_request(remote_id: int) -> void:
	if steam_ready:
		steam.call("acceptP2PSessionWithUser", remote_id)

# ---------------------------------------------------------------- packet send / recv
func _encode_pkt(pkt: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(pkt)
	if raw.size() > 384:
		var comp := raw.compress(FileAccess.COMPRESSION_ZSTD)
		if comp.size() + 5 < raw.size():
			var out := PackedByteArray()
			out.resize(5)
			out[0] = 1
			out.encode_u32(1, raw.size())
			out.append_array(comp)
			return out
	var out := PackedByteArray()
	out.resize(1)
	out[0] = 0
	out.append_array(raw)
	return out

func _decode_pkt(buf: PackedByteArray):
	if buf.size() < 2 or buf.size() > 65536:
		return null
	var raw: PackedByteArray
	if buf[0] == 1:
		if buf.size() < 6:
			return null
		var orig_sz := buf.decode_u32(1)
		if orig_sz == 0 or orig_sz > 65536:
			return null
		raw = buf.slice(5).decompress(orig_sz, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != orig_sz:
			return null
	elif buf[0] == 0:
		raw = buf.slice(1)
	else:
		return null
	return bytes_to_var(raw)

func send_to_host(pkt: Dictionary, reliable := true) -> void:
	var raw := _encode_pkt(pkt)
	if mode == "enet_client" and enet != null:
		enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
		enet.set_target_peer(1)
		enet.put_packet(raw)
	elif mode == "steam_client" and steam_ready and steam_host_id != 0:
		steam.call("sendP2PPacket", steam_host_id, raw, 2 if reliable else 0, 0 if reliable else 1)

func send_to_peer(peer_key, pkt: Dictionary, reliable := true) -> void:
	var raw := _encode_pkt(pkt)
	if mode == "enet_host" and enet != null:
		enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
		enet.set_target_peer(int(peer_key))
		enet.put_packet(raw)
	elif mode == "steam_host" and steam_ready:
		steam.call("sendP2PPacket", int(peer_key), raw, 2 if reliable else 0, 0 if reliable else 1)

func broadcast(pkt: Dictionary, reliable := false) -> void:
	if peers.is_empty():
		return
	for pk in peers.keys():
		send_to_peer(pk, pkt, reliable)

func send_fx(kind: String, data := {}) -> void:
	if is_host() and not peers.is_empty():
		var pkt := data.duplicate()
		pkt["t"] = "fx"
		pkt["k"] = kind
		broadcast(pkt, true)

func send_action(kind: String, arg = null) -> void:
	if is_client():
		send_to_host({"t": "act", "k": kind, "arg": arg}, true)

# ---------------------------------------------------------------- per-frame poll & sync
func poll(dt: float) -> void:
	if steam_ready:
		steam.call("run_callbacks")
		for ch in [0, 1]:
			var guard := 0
			while guard < 48:
				guard += 1
				var sz: int = int(steam.call("getAvailableP2PPacketSize", ch))
				if sz <= 0:
					break
				var res: Dictionary = steam.call("readP2PPacket", sz, ch)
				if res.is_empty():
					break
				var raw: PackedByteArray = res.get("data", PackedByteArray())
				var sender: int = int(res.get("remote_steam_id", res.get("steam_id_remote", 0)))
				if not raw.is_empty():
					var pkt = _decode_pkt(raw)
					if pkt is Dictionary:
						_handle_packet(sender, pkt)
	if enet != null:
		enet.poll()
		if mode == "enet_client" and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and status.begins_with("CONNECTING"):
			status = "CONNECTED (LAN)"
			send_to_host({"t": "hello", "name": local_name}, true)
		elif mode == "enet_client" and enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			status = "DISCONNECTED"
			disconnect_all()
			g.toast("Lost connection to host.")
			return
		var guard := 0
		while guard < 64 and enet.get_available_packet_count() > 0:
			guard += 1
			var sender := enet.get_packet_peer()
			var raw := enet.get_packet()
			var pkt = _decode_pkt(raw)
			if pkt is Dictionary:
				_handle_packet(sender, pkt)
		# Detect dropped ENet peers on host
		if mode == "enet_host":
			for pk in peers.keys():
				peers[pk].stale = peers[pk].get("stale", 0.) + dt
				if peers[pk].stale > 12.0:
					var slot: int = peers[pk].slot
					var nm: String = peers[pk].name
					peers.erase(pk)
					g.on_peer_left(slot, nm)

	# Host: broadcast compact snapshots to clients at 20 Hz + props at 2 Hz.
	if is_host() and not peers.is_empty():
		sync_t += dt
		if sync_t >= 0.05:
			sync_t = 0.0
			broadcast(g.build_net_state(), false)
		prop_sync_t += dt
		if prop_sync_t >= 0.45:
			prop_sync_t = 0.0
			broadcast({"t": "props", "d": g.props.export_state()}, true)

	# Client: stream local inputs to host at 30 Hz once connected.
	if is_client() and (mode == "steam_client" or (enet != null and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)):
		input_t += dt
		if input_t >= 0.033:
			input_t = 0.0
			send_to_host(g.build_client_input(), false)

func _handle_packet(sender, pkt: Dictionary) -> void:
	var t: String = String(pkt.get("t", ""))
	if is_host():
		if peers.has(sender):
			peers[sender].stale = 0.0
		match t:
			"hello":
				var slot := _alloc_slot()
				if slot < 0:
					send_to_peer(sender, {"t": "full"}, true)
					return
				var nm: String = String(pkt.get("name", "CREW %d" % (slot + 1))).substr(0, 12)
				peers[sender] = {"slot": slot, "name": nm, "stale": 0.0, "in": {}}
				g.on_peer_joined(slot, nm)
				send_to_peer(sender, {"t": "welcome", "slot": slot, "snap": g.build_full_welcome()}, true)
			"in":
				if peers.has(sender):
					peers[sender]["in"] = pkt
			"act":
				if peers.has(sender):
					g.on_peer_action(peers[sender].slot, String(pkt.get("k", "")), pkt.get("arg"))
	elif is_client():
		match t:
			"welcome":
				local_slot = int(pkt.get("slot", 1))
				g.apply_full_welcome(local_slot, pkt.get("snap", {}))
				status = "IN CO-OP (P%d)" % (local_slot + 1)
				g.toast("Joined crew as Player %d!" % (local_slot + 1))
			"full":
				g.toast("Lobby is full (4/4).")
				disconnect_all()
			"state":
				g.apply_net_state(pkt)
			"props":
				g.props.apply_state(pkt.get("d", []))
			"fx":
				g.apply_net_fx(pkt)

func _alloc_slot() -> int:
	var used := [0]
	for p in peers.values():
		used.append(p.slot)
	for s in range(1, MAX_PLAYERS):
		if not used.has(s):
			return s
	return -1
