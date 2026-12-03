# Net: the only file that knows HOW players connect.
#
# Right now it uses ENet over the local network (LAN). Everything else in the
# game talks to Godot's high-level multiplayer API (rpc, multiplayer.get_unique_id,
# peer_connected ...), which works the same over any transport.
# To move to Steam or a relay later, replace host() / join() / leave() and the
# lobby-code helpers below with the Steam versions. Nothing else should change.
extends Node

signal hosted                      # we are now the host
signal joined                      # we connected to a host
signal join_failed(reason: String) # could not connect
signal host_lost                   # the host closed the game or the network dropped

const PORT := 7777
const MAX_PLAYERS := 8
const JOIN_TIMEOUT := 6.0

# Lobby code alphabet: no 0/O or 1/I, so codes are easy to read out loud.
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var lobby_code := ""
var host_ip := ""
var _join_timer: SceneTreeTimer


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


func is_online() -> bool:
	return multiplayer.multiplayer_peer != null \
		and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


## Start hosting. Returns "" on success, or an error message.
func host() -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		return "Could not open port %d. Is another copy of the game already hosting?" % PORT
	multiplayer.multiplayer_peer = peer
	host_ip = get_lan_ip()
	lobby_code = code_from_ip(host_ip)
	hosted.emit()
	return ""


## Join using a 6-character lobby code, or a plain IP address.
## Returns "" if the attempt started; the result comes as joined / join_failed.
func join(code_or_ip: String) -> String:
	leave()
	var ip := ip_from_code(code_or_ip)
	if ip == "":
		return "That code doesn't look right. Check it with your host."
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		return "Could not start connecting to %s." % ip
	multiplayer.multiplayer_peer = peer
	host_ip = ip
	lobby_code = code_from_ip(ip)
	_join_timer = get_tree().create_timer(JOIN_TIMEOUT)
	_join_timer.timeout.connect(_on_join_timeout.bind(peer))
	return ""


func leave() -> void:
	_join_timer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	lobby_code = ""


func _on_connected() -> void:
	_join_timer = null
	joined.emit()


func _on_failed() -> void:
	_join_timer = null
	leave()
	join_failed.emit("Couldn't reach the host. Are you on the same Wi-Fi?")


func _on_join_timeout(peer: MultiplayerPeer) -> void:
	# Still trying to connect with this same peer after JOIN_TIMEOUT seconds.
	if multiplayer.multiplayer_peer == peer \
			and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
		leave()
		join_failed.emit("No lobby found with that code. Is the host on the same Wi-Fi?")


func _on_server_gone() -> void:
	leave()
	host_lost.emit()


# ---------------------------------------------------------------- lobby codes
# A LAN code stores the last three numbers of the host's IP address
# (e.g. 192.168.[1.23]) in 5 letters, plus 1 check letter.
# The joiner fills in the first number from its own IP, since both are on the same network.

func code_from_ip(ip: String) -> String:
	var parts := ip.split(".")
	if parts.size() != 4:
		return "------"
	var n := (int(parts[1]) << 16) | (int(parts[2]) << 8) | int(parts[3])
	var vals: Array[int] = []
	for i in 5:
		vals.push_front(n & 31)
		n >>= 5
	vals.append(_check(vals))
	var s := ""
	for v in vals:
		s += ALPHABET[v]
	return s


func ip_from_code(text: String) -> String:
	text = text.strip_edges().to_upper()
	if text.is_valid_ip_address():
		return text
	text = text.replace("-", "").replace(" ", "")
	if text.length() != 6:
		return ""
	var vals: Array[int] = []
	for ch in text:
		var v := ALPHABET.find(ch)
		if v < 0:
			return ""
		vals.append(v)
	if _check(vals.slice(0, 5)) != vals[5]:
		return ""
	var n := 0
	for i in 5:
		n = (n << 5) | vals[i]
	var first := get_lan_ip().split(".")[0]
	return "%s.%d.%d.%d" % [first, (n >> 16) & 255, (n >> 8) & 255, n & 255]


func _check(vals: Array) -> int:
	var s := 7
	for i in vals.size():
		s += vals[i] * (i * 2 + 3)
	return s % 32


## Best guess at this PC's address on the home network.
func get_lan_ip() -> String:
	var best := ""
	var best_score := -1
	for addr in IP.get_local_addresses():
		if not addr.is_valid_ip_address() or ":" in addr:
			continue
		var score := -1
		if addr.begins_with("192.168.56."):
			score = 1          # VirtualBox adapter, rarely the real network
		elif addr.begins_with("192.168."):
			score = 4
		elif addr.begins_with("10."):
			score = 3
		elif addr.begins_with("172."):
			var second := int(addr.split(".")[1])
			if second >= 16 and second <= 31:
				score = 2      # often Hyper-V / WSL, but can be real
		if score > best_score:
			best_score = score
			best = addr
	return best if best != "" else "127.0.0.1"


## "K7Q4XM" -> "K7Q-4XM"
func pretty_code(code: String) -> String:
	if code.length() != 6:
		return code
	return code.substr(0, 3) + "-" + code.substr(3, 3)
