## lobby.gd
## The Local Multiplayer screens (CLAUDE.md sections 7.4 and 9), shown over the
## main menu. Layout: scenes/ui/lobby.tscn.
##  HOST: "Hosting… your IP: x.x.x.x", device name, a "Waiting for opponent"
##        spinner and Cancel. When someone joins, the duel starts on both
##        devices a moment later.
##  JOIN: games found on the LAN (auto-refreshing, plus a Refresh button) and
##        an "Enter IP address" fallback, with clear error messages.
class_name Lobby
extends CanvasLayer

## The lobby was closed (Cancel / Esc); the menu shows itself again.
signal closed

## Seconds between "X joined!" and the duel starting.
const START_DELAY: float = 1.5
## After this long with no games found, show the "same Wi-Fi?" hint.
const NOT_FOUND_HINT_TIME: float = 4.0

enum View { NONE, HOST, JOIN }

var view: View = View.NONE

var _start_left: float = -1.0
var _waiting: bool = false        # show the animated "Waiting…" dots
var _waiting_text: String = ""
var _search_time: float = 0.0
var _connecting: bool = false
var _dots_time: float = 0.0

@onready var _title: Label = $Center/Panel/Margin/Box/Title
@onready var _info: Label = $Center/Panel/Margin/Box/Info
@onready var _list_header: Label = $Center/Panel/Margin/Box/ListHeader
@onready var _host_list: VBoxContainer = $Center/Panel/Margin/Box/HostList
@onready var _refresh: Button = $Center/Panel/Margin/Box/Refresh
@onready var _ip_header: Label = $Center/Panel/Margin/Box/IpHeader
@onready var _ip_row: Control = $Center/Panel/Margin/Box/IpRow
@onready var _ip_edit: LineEdit = $Center/Panel/Margin/Box/IpRow/IpEdit
@onready var _join_ip: Button = $Center/Panel/Margin/Box/IpRow/JoinIp
@onready var _status: Label = $Center/Panel/Margin/Box/Status
@onready var _cancel: Button = $Center/Panel/Margin/Box/Cancel


func _ready() -> void:
	visible = false
	_refresh.pressed.connect(_on_refresh)
	_join_ip.pressed.connect(_on_join_ip)
	_ip_edit.text_submitted.connect(func(_t: String) -> void: _on_join_ip())
	_cancel.pressed.connect(close)
	SessionManager.hosting_started.connect(_on_hosting_started)
	SessionManager.opponent_joined.connect(_on_opponent_joined)
	SessionManager.connected_to_game.connect(_on_connected)
	SessionManager.connection_failed.connect(_on_connection_failed)
	SessionManager.opponent_left.connect(_on_opponent_left)
	SessionManager.hosts_updated.connect(_on_hosts_updated)


# ------------------------------------------------------------------ open / close

## Opens the Host screen and starts hosting.
func open_host() -> void:
	_open(View.HOST)
	_title.text = "Host a game"
	_info.text = "Starting…"
	_set_status("", false)
	var err: Error = SessionManager.host_local_game()
	if err != OK:
		_waiting = false
		_info.text = "Could not host."


## Opens the Join screen and starts looking for games.
func open_join() -> void:
	_open(View.JOIN)
	_title.text = "Join a game"
	_info.text = "Looking for games on this Wi-Fi / hotspot…"
	_set_status("", false)
	_search_time = 0.0
	_connecting = false
	_clear_list()
	SessionManager.find_local_games()
	_refresh.grab_focus()


## Closes the lobby and the connection (Cancel / Esc).
func close() -> void:
	if not visible:
		return
	SessionManager.leave_game()
	view = View.NONE
	visible = false
	_start_left = -1.0
	_waiting = false
	closed.emit()


func _open(v: View) -> void:
	view = v
	visible = true
	_start_left = -1.0
	_waiting = false
	var joining: bool = v == View.JOIN
	for c: Control in [_list_header, _host_list, _refresh, _ip_header, _ip_row]:
		c.visible = joining
	_cancel.text = "Cancel"
	if not joining:
		_cancel.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_dots_time += delta
	if _waiting:
		_status.text = _waiting_text + ".".repeat(1 + int(_dots_time * 2.0) % 3)
	if view == View.JOIN and not _connecting:
		_search_time += delta
		if _search_time > NOT_FOUND_HINT_TIME and _host_list.get_child_count() == 0 \
				and _status.text == "":
			_set_status("No games found yet. Make sure both devices are on the same Wi-Fi or "
				+ "hotspot and the other device pressed Host — or type its IP address below.", false)
	if _start_left >= 0.0:
		_start_left -= delta
		if _start_left < 0.0 and SessionManager.has_opponent():
			SessionManager.start_match()


# ------------------------------------------------------------------ host

func _on_hosting_started(ip: String) -> void:
	if view != View.HOST:
		return
	var shown_ip: String = ip if ip != "" else "unknown (are you on Wi-Fi?)"
	_info.text = "Your IP: %s\nDevice: %s\nThe other player taps Join (or types this IP)." % [
		shown_ip, SessionManager.device_name()]
	_wait_for("Waiting for opponent")


func _on_opponent_joined() -> void:
	if view != View.HOST:
		return
	var who: String = SessionManager.client_profile.display_name \
		if SessionManager.client_profile != null else "Opponent"
	_waiting = false
	_set_status("%s joined! Starting the duel…" % who, false)
	_start_left = START_DELAY


func _on_opponent_left() -> void:
	if not visible:
		return
	if view == View.HOST:
		_start_left = -1.0
		_wait_for("Opponent left. Waiting for opponent")
	else:
		_connecting = false
		_waiting = false
		_set_status("The host closed the game.", true)
		SessionManager.find_local_games()


# ------------------------------------------------------------------ join

func _on_hosts_updated(hosts: Array[Dictionary]) -> void:
	if view != View.JOIN:
		return
	_clear_list()
	for i: int in hosts.size():
		var h: Dictionary = hosts[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 50)
		var version_note: String = "" if int(h.get("version", 0)) == NetTypes.PROTOCOL_VERSION \
			else "  (different version!)"
		b.text = "%s   —   %s%s" % [h["name"], h["ip"], version_note]
		b.pressed.connect(_on_host_pressed.bind(i, String(h["ip"])))
		_host_list.add_child(b)
	if not hosts.is_empty() and not _connecting and _status.text.begins_with("No games"):
		_set_status("", false)


func _on_host_pressed(index: int, ip: String) -> void:
	_connecting = true
	_wait_for("Connecting to %s" % ip)
	SessionManager.join_local_game(index)


func _on_join_ip() -> void:
	var ip: String = _ip_edit.text.strip_edges()
	if ip == "":
		_set_status("Type the IP address shown on the host's screen (like 192.168.1.5).", true)
		return
	_connecting = true
	_wait_for("Connecting to %s" % ip)
	SessionManager.join_by_ip(ip)


func _on_refresh() -> void:
	_search_time = 0.0
	if not _connecting:
		_set_status("", false)
	_clear_list()
	SessionManager.stop_finding()
	SessionManager.find_local_games()


func _on_connected() -> void:
	if view != View.JOIN:
		return
	var host: String = SessionManager.host_profile.display_name \
		if SessionManager.host_profile != null else "the host"
	_wait_for("Connected to %s! Waiting for the duel to start" % host)
	_cancel.text = "Leave"


func _on_connection_failed(reason: String) -> void:
	if not visible:
		return
	_waiting = false
	_set_status(reason, true)
	if view == View.JOIN and _connecting:
		_connecting = false
		SessionManager.find_local_games()   # keep listing games after a failed join


# ------------------------------------------------------------------ helpers

func _wait_for(text: String) -> void:
	_waiting = true
	_waiting_text = text
	_status.modulate = Color.WHITE


func _set_status(text: String, is_error: bool) -> void:
	_status.text = text
	_status.modulate = Color(1.0, 0.55, 0.45) if is_error else Color.WHITE


func _clear_list() -> void:
	for c: Node in _host_list.get_children():
		c.queue_free()
