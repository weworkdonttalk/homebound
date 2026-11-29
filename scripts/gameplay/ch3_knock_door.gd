class_name Ch3KnockDoor
extends Node3D

## Door-themed non-key puzzle ("Echo Knock Door"):
## Listen to the eerie 3-knock rhythm from behind the door (clearer in Forgotten [T]),
## then knock back with [E] in a matching Long-Short rhythm to unbolt the door.

enum KnockState { IDLE, PLAYING_PATTERN, LISTENING, UNLOCKED }

@export var open_angle_degrees: float = 100.0
@export var interact_range: float = 3.0
@export var unlocks_nav_link_path: NodePath = NodePath("")

var state: KnockState = KnockState.IDLE
var is_open: bool = false

var _hinge: Node3D = null
var _col: CollisionShape3D = null
var _center: Vector3 = Vector3.ZERO
var _base_y: float = 0.0
var _player: CharacterBody3D = null
var _manager: Chapter3PuzzleManager = null
var _echo_light: OmniLight3D = null
var _hint_active: bool = false
var _tween: Tween = null
var _in_memory: bool = true

var _player_knock_times: Array[float] = []
var _listen_timeout: float = 0.0
var _pattern_serial: int = 0


func _ready() -> void:
	var rig := Chapter3PuzzleManager.setup_door_rig(self)
	_hinge = rig.get("hinge") as Node3D
	_col = rig.get("collider") as CollisionShape3D
	_center = rig.get("center", global_position) as Vector3
	_base_y = float(rig.get("base_y", 0.0))
	_player = Chapter2PuzzleManager.find_player(self)

	_echo_light = OmniLight3D.new()
	_echo_light.name = "KnockEchoLight"
	_echo_light.light_color = Color(0.45, 0.78, 1.0)
	_echo_light.omni_range = 3.2
	_echo_light.shadow_enabled = false
	_echo_light.light_energy = 0.0
	add_child(_echo_light)
	_echo_light.global_position = _center + Vector3(0.0, 0.2, 0.35)

	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		_manager = scene_root.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
	if _manager == null and get_tree():
		_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager:
		_manager.register_knock_door(self)
	if scene_root:
		if scene_root.has_signal("dimension_shifted") and not scene_root.is_connected("dimension_shifted", _on_dimension_shifted):
			scene_root.connect("dimension_shifted", _on_dimension_shifted)
		if "in_memory" in scene_root:
			_in_memory = bool(scene_root.get("in_memory"))


func _on_dimension_shifted(in_memory: bool) -> void:
	_in_memory = in_memory
	_refresh_hint_text()


func _process(delta: float) -> void:
	if is_open or state == KnockState.UNLOCKED:
		_set_hint(false)
		return
	if state == KnockState.LISTENING:
		_listen_timeout -= delta
		if _listen_timeout <= 0.0 and not _player_knock_times.is_empty():
			_player_knock_times.clear()
			_refresh_hint_text()
	if _player == null or not is_instance_valid(_player):
		_player = Chapter2PuzzleManager.find_player(self)
		return
	if Chapter2PuzzleManager.is_player_busy(_player):
		_set_hint(false)
		return
	var d := Vector2(_player.global_position.x - _center.x, _player.global_position.z - _center.z).length()
	var vert_ok := absf(_player.global_position.y - _center.y) < 3.0
	_set_hint(vert_ok and d <= interact_range)


func _set_hint(active: bool) -> void:
	if _hint_active == active:
		return
	_hint_active = active
	if active:
		if not is_in_group("ch3_priority_interact"):
			add_to_group("ch3_priority_interact")
	else:
		if is_in_group("ch3_priority_interact"):
			remove_from_group("ch3_priority_interact")
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _player == null or not is_instance_valid(_player) or not _player.has_method("set_custom_interact_hint"):
		return
	if not _hint_active or is_open:
		_player.call("set_custom_interact_hint", self, "")
		return
	var msg := ""
	match state:
		KnockState.IDLE:
			msg = "[E] Dengarkan Gema Pintu (atau [T] Pergelas)" if _in_memory else "[E] Dengarkan Ketukan Gema"
		KnockState.PLAYING_PATTERN:
			msg = "Dengarkan ketukan: Tok ... Tok-Tok"
		KnockState.LISTENING:
			msg = "[E] Balas Ketukan (%d/3) — Jeda, lalu Cepat" % _player_knock_times.size()
	_player.call("set_custom_interact_hint", self, msg)


func try_priority_interact() -> bool:
	if is_open or not _hint_active:
		return false
	_handle_interact()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not _hint_active:
		return
	if Chapter2PuzzleManager.is_interact_pressed(event):
		_handle_interact()
		get_viewport().set_input_as_handled()


func _handle_interact() -> void:
	match state:
		KnockState.IDLE:
			_play_knock_pattern()
		KnockState.PLAYING_PATTERN:
			return
		KnockState.LISTENING:
			_register_player_knock()


func _play_knock_pattern() -> void:
	state = KnockState.PLAYING_PATTERN
	_player_knock_times.clear()
	_pattern_serial += 1
	var my_serial := _pattern_serial
	_refresh_hint_text()

	# Pattern: Tok (0.0s) ... Tok (0.70s) - Tok (1.02s)
	_emit_door_knock(true)
	await get_tree().create_timer(0.70).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return
	_emit_door_knock(true)
	await get_tree().create_timer(0.32).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return
	_emit_door_knock(true)
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return

	state = KnockState.LISTENING
	_listen_timeout = 5.5
	_refresh_hint_text()


func _emit_door_knock(is_echo: bool) -> void:
	var vol := -4.0 if (not is_echo or not _in_memory) else -11.0
	var freq := 135.0 if is_echo else 195.0
	Chapter3PuzzleManager.play_tone(self, freq, freq * 0.62, 0.14, 18.0, vol, 0.35, _center)
	if _echo_light:
		var strength := (1.8 if not _in_memory else 0.75) if is_echo else 0.95
		_echo_light.light_color = Color(0.45, 0.78, 1.0) if is_echo else Color(1.0, 0.85, 0.55)
		_echo_light.light_energy = strength
		var ltw := create_tween()
		ltw.tween_property(_echo_light, "light_energy", 0.0, 0.24)
	if _hinge:
		var ktw := create_tween()
		ktw.tween_property(_hinge, "rotation_degrees:y", _base_y + (1.6 if is_echo else -1.4), 0.05)
		ktw.tween_property(_hinge, "rotation_degrees:y", _base_y, 0.08)


func _register_player_knock() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_player_knock_times.append(now)
	_listen_timeout = 4.5
	_emit_door_knock(false)
	_refresh_hint_text()

	if _player_knock_times.size() < 3:
		return

	var gap1 := _player_knock_times[1] - _player_knock_times[0]
	var gap2 := _player_knock_times[2] - _player_knock_times[1]
	# Valid rhythm: first pause clearly longer than quick second knock (generous window)
	if gap1 >= 0.38 and gap1 <= 1.85 and gap2 >= 0.08 and gap2 <= 0.75 and gap1 > gap2 * 1.15:
		_solve_puzzle()
	else:
		_player_knock_times.clear()
		Chapter3PuzzleManager.play_tone(self, 92.0, 64.0, 0.32, 9.0, -4.0, 0.45, _center)
		state = KnockState.IDLE
		_refresh_hint_text()


func _solve_puzzle() -> void:
	state = KnockState.UNLOCKED
	is_open = true
	_set_hint(false)
	if _col:
		_col.set_deferred("disabled", true)
	if not unlocks_nav_link_path.is_empty():
		var link := get_node_or_null(unlocks_nav_link_path) as NavigationLink3D
		if link:
			link.enabled = true
	if _manager:
		_manager.mark_knock_puzzle_completed()

	Chapter3PuzzleManager.play_tone(self, 440.0, 290.0, 0.38, 7.5, -5.0, 0.15, _center)
	if _hinge:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y + open_angle_degrees, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func reset_door() -> void:
	_pattern_serial += 1
	if _tween and _tween.is_valid():
		_tween.kill()
	_player_knock_times.clear()
	_set_hint(false)
	restore_open(false)


func restore_open(opened: bool) -> void:
	is_open = opened
	state = KnockState.UNLOCKED if opened else KnockState.IDLE
	if _col:
		_col.set_deferred("disabled", opened)
	if not unlocks_nav_link_path.is_empty():
		var link := get_node_or_null(unlocks_nav_link_path) as NavigationLink3D
		if link:
			link.enabled = opened
	if _hinge:
		_hinge.rotation_degrees.y = (_base_y + open_angle_degrees) if opened else _base_y
