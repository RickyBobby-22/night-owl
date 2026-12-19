extends RefCounted
# Unified host-authoritative Co-op Networking Layer for Night Owl.
# Supports:
#   1. Steamworks Spacewar (AppID 480) P2P Lobbies & Friends Invites (when GodotSteam is present)
#   2. Direct UDP ENet LAN / IP Co-op (always available, zero dependencies, testable locally)
#   3. Offline solo play
const VERSION := "2.1.0"
const DEFAULT_PORT := 7777
const Font5 = preload("res://font.gd")
const MAX_PLAYERS := 4

var g
var mode := "solo"           # solo · enet_host · enet_client · steam_host · steam_client
var status := "SOLO"
var local_name := "YOU"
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
var joined := false
var hello_t := 1.5
var silence := 0.            # guest side: seconds since the host was last heard

func _init(game) -> void:
	g = game
	_init_steam()

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	# automated checks must never show up as the owner playing something
	for a in OS.get_cmdline_user_args():
		if a in ["--test", "--shots", "--fps", "--host-test", "--join-test", "--no-steam"]:
			return
	steam = Engine.get_singleton("Steam")
	var init_res: Dictionary = steam.call("steamInitEx") if steam.has_method("steamInitEx") else {"status": 0}
	var st: int = int(init_res.get("status", 1))
	if st == 0:
		steam_ready = true
		steam_id = int(steam.call("getSteamID"))
		var sn: String = String(steam.call("getPersonaName"))
		if sn != "":
			local_name = sn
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

# What your friends read over your head: what you typed, else your Steam name, else something neutral.
func my_name() -> String:
	var own := clean(String(g.save.get("name", "")))
	if own != "" and own != "YOU":
		return own
	return clean(local_name) if local_name != "YOU" and clean(local_name) != "" else "OWL"

# The pixel font has capitals and a few signs. Anything else would show as a question mark.
static func clean(s: String) -> String:
	var out := ""
	for ch in s.to_upper():
		if ch == " " or Font5.GLYPHS.has(ch):
			out += ch
	return out.strip_edges().left(12)

func is_host() -> bool:
	return mode in ["solo", "enet_host", "steam_host"]

func is_client() -> bool:
	return mode in ["enet_client", "steam_client"]

func is_coop() -> bool:
	return mode != "solo"

func peer_count() -> int:
	return 1 + peers.size()

# ---------------------------------------------------------------- connection lifecycle
func disconnect_all(restore := true) -> void:
	var was_connected := is_coop()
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
	joined = false
	if restore and was_connected:
		g.go_solo()
	status = "STEAM READY" if steam_ready else "SOLO"

func host_enet(port := DEFAULT_PORT) -> bool:
	disconnect_all()
	enet = ENetMultiplayerPeer.new()
	var err := enet.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		status = "HOST FAILED (PORT %d)" % port
		enet = null
		return false
	enet.peer_disconnected.connect(_remove_peer)
	mode = "enet_host"
	local_slot = 0
	status = "HOSTING LAN :%d" % port
	g.toast("Co-op LAN host open on port %d" % port)
	return true

func _remove_peer(peer_id: int) -> void:
	if not peers.has(peer_id):
		return
	var peer: Dictionary = peers[peer_id]
	peers.erase(peer_id)
	g.peer_left(peer.slot)

func join_enet(ip: String, port := DEFAULT_PORT) -> bool:
	disconnect_all()
	enet = ENetMultiplayerPeer.new()
	var err := enet.create_client(ip, port)
	if err != OK:
		status = "CONNECT FAILED"
		enet = null
		return false
	mode = "enet_client"
	silence = 0.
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
	silence = 0.
	status = "JOINING STEAM LOBBY..."
	steam.call("joinLobby", lobby_id)
	return true

func refresh_steam_lobbies() -> void:
	if not steam_ready:
		return
	steam_lobbies.clear()
	steam.call("addRequestLobbyListDistanceFilter", 3) # WORLDWIDE
	steam.call("addRequestLobbyListStringFilter", "game", "NightOwl2", 0)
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
	steam.call("setLobbyData", lobby_id, "game", "NightOwl2")
	steam.call("setLobbyData", lobby_id, "name", my_name() + "'S CREW")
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
		send_to_host({"t": "hello", "name": my_name(), "version": VERSION}, true)

func _on_steam_lobby_chat_update(_lobby_id: int, changed_id: int, _making_id: int, state: int) -> void:
	# 2 = LEFT, 4 = DISCONNECTED
	var left := state & (2 | 4 | 8 | 16) != 0
	if is_client() and left and changed_id == steam_host_id:
		lose_host()
	elif is_host() and left and peers.has(changed_id):
		var slot: int = peers[changed_id].slot
		peers.erase(changed_id)
		g.peer_left(slot)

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

func in_lobby(id: int) -> bool:
	if steam_lobby_id == 0:
		return false
	for i in int(steam.call("getNumLobbyMembers", steam_lobby_id)):
		if int(steam.call("getLobbyMemberByIndex", steam_lobby_id, i)) == id:
			return true
	return false

func lose_host() -> void:
	disconnect_all()
	g.toast("Lost connection to host.")

func _on_steam_p2p_request(remote_id: int) -> void:
	# only people in our lobby get to talk to us
	if steam_ready and in_lobby(remote_id):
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
		# A full block, smoke grid and forty strokes exceed 64 KiB before compression.
		var limit := 196608 if is_client() and not joined else 65536
		if orig_sz == 0 or orig_sz > limit:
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
	reliable = reliable or raw.size() > 1200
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

func send_ev(kind: String, args: Array) -> void:
	if is_host() and not peers.is_empty():
		broadcast({"t": "ev", "k": kind, "a": args}, true)

func act(kind: String, args: Array) -> void:
	if is_client() and joined:
		send_to_host({"t": "act", "k": kind, "a": args}, true)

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
			send_to_host({"t": "hello", "name": my_name(), "version": VERSION}, true)
		elif mode == "enet_client" and enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			status = "DISCONNECTED"
			disconnect_all()
			g.toast("Lost connection to host.")
			return
		var guard := 0
		while guard < 64 and enet != null and enet.get_available_packet_count() > 0:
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
					_remove_peer(pk)

	if is_host() and not peers.is_empty():
		sync_t += dt
		if sync_t >= 0.05:
			sync_t = 0.0
			broadcast(g.world_state())
	if is_client() and mode != "solo":
		silence += dt
		# keep knocking until the host answers: the first hello can arrive before the lobby lists us
		if not joined and (steam_host_id != 0 if mode == "steam_client" else enet != null and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED):
			hello_t -= dt
			if hello_t <= 0.:
				hello_t = 1.5
				send_to_host({"t": "hello", "name": my_name(), "version": VERSION}, true)
		if silence > 10.:
			lose_host()
			return
	if is_client() and joined:
		input_t += dt
		if input_t >= 0.033:
			input_t = 0.0
			send_to_host({"t": "in", "s": g.pack_player(g.local())}, false)

func _handle_packet(sender, pkt: Dictionary) -> void:
	var t: String = String(pkt.get("t", ""))
	if is_host():
		if peers.has(sender):
			peers[sender].stale = 0.0
		match t:
			"hello":
				if peers.has(sender):
					return
				if pkt.get("version", "") != VERSION:
					send_to_peer(sender, {"t": "version"}, true)
					return
				if g.scene != "den":
					send_to_peer(sender, {"t": "busy"}, true)
					return
				var slot := _alloc_slot()
				if slot < 0:
					send_to_peer(sender, {"t": "full"}, true)
					return
				var nm: String = clean(String(pkt.get("name", "")))
				if nm == "" or g.players.any(func(q): return q.name == nm):
					nm = (nm if nm != "" else "CREW").left(10) + " %d" % (slot + 1)
				g.peer_joined(slot, nm)
				send_ev("peer", [slot, nm])
				peers[sender] = {"slot": slot, "name": nm, "stale": 0.0}
				send_to_peer(sender, {"t": "welcome", "version": VERSION, "slot": slot, "snap": g.welcome()}, true)
			"in":
				if peers.has(sender):
					var st: Array = pkt.get("s", [])
					if st.size() == 19 and int(st[0]) == peers[sender].slot:
						g.put_state(st)
			"act":
				if peers.has(sender):
					g.peer_act(peers[sender].slot, String(pkt.get("k", "")), pkt.get("a", []))
	elif is_client():
		if mode == "steam_client" and sender != steam_host_id:
			return
		silence = 0.
		match t:
			"version":
				disconnect_all()
				g.toast("Different game versions. Both of you: close the game and start it with the launcher.")
			"welcome":
				if pkt.get("version", "") != VERSION:
					disconnect_all()
					g.toast("Different game versions. Both of you: close the game and start it with the launcher.")
					return
				local_slot = int(pkt.get("slot", 1))
				g.take_welcome(local_slot, pkt.get("snap", {}))
				joined = true
				status = "IN CO-OP (P%d)" % (local_slot + 1)
				g.toast("Joined crew as Player %d!" % (local_slot + 1))
			"full":
				g.toast("Lobby is full (4/4).")
				disconnect_all()
			"busy":
				disconnect_all()
				g.toast("They're out on a job. Try again when they're back at the hideout.")
			"state":
				if joined:
					g.take_world_state(pkt)
			"ev":
				if joined:
					g.apply_ev(String(pkt.k), pkt.a)

func _alloc_slot() -> int:
	var used := [0]
	for p in peers.values():
		used.append(p.slot)
	for s in range(1, MAX_PLAYERS):
		if not used.has(s):
			return s
	return -1
