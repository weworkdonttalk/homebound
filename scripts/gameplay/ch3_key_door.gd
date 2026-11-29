class_name Ch3KeyDoor
extends Node3D

## Locked door opened with a specific Chapter 3 FloatingKey.
## Supports NORMAL_UNLOCK, TRAP_JUMPSCARE (triggers monster jumpscare + full reset),
## and MAIN_KEY_SPAWN (reveals key_main_exit inside the doorway).

@export var required_key_id: String = "key_start"
@export_enum("NORMAL_UNLOCK", "TRAP_JUMPSCARE", "MAIN_KEY_SPAWN") var door_role: String = "NORMAL_UNLOCK"
@export var is_trial_door: bool = false
@export var open_angle_degrees: float = 100.0
@export var interact_range: float = 2.9
@export var unlocks_nav_link_path: NodePath = NodePath("")
@export var main_key_spawn_offset: Vector3 = Vector3(0.0, 0.25, 0.72)

var is_open: bool = false
var _hinge: Node3D = null
var _col: CollisionShape3D = null
var _center: Vector3 = Vector3.ZERO
var _base_y: float = 0.0
var _player: CharacterBody3D = null
var _manager: Chapter3PuzzleManager = null
var _clue_light: OmniLight3D = null
var _hint_active: bool = false
var _tween: Tween = null


func _ready() -> void:
	var rig := Chapter3PuzzleManager.setup_door_rig(self)
	_hinge = rig.get("hinge") as Node3D
	_col = rig.get("collider") as CollisionShape3D
	_center = rig.get("center", global_position) as Vector3
	_base_y = float(rig.get("base_y", 0.0))
	_player = Chapter2PuzzleManager.find_player(self)

	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		_manager = scene_root.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
	if _manager == null and get_tree():
		_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager:
		_manager.register_door(self)
	if scene_root:
		if scene_root.has_signal("dimension_shifted") and not scene_root.is_connected("dimension_shifted", _on_dimension_shifted):
			scene_root.connect("dimension_shifted", _on_dimension_shifted)
		if is_trial_door:
			_setup_clue_light()
			var mem := bool(scene_root.get("in_memory")) if "in_memory" in scene_root else true
			_on_dimension_shifted(mem)


func _setup_clue_light() -> void:
	if _clue_light != null:
		return
	_clue_light = OmniLight3D.new()
	_clue_light.name = "TrialClueLight"
	_clue_light.omni_range = 2.4
	_clue_light.shadow_enabled = false
	_clue_light.light_energy = 0.0
	if door_role == "MAIN_KEY_SPAWN":
		_clue_light.light_color = Color(1.0, 0.85, 0.42)
	else:
		_clue_light.light_color = Color(0.88, 0.16, 0.22)
	add_child(_clue_light)
	_clue_light.global_position = Vector3(_center.x, maxf(_center.y - 0.85, 0.25), _center.z + 0.55)


func _on_dimension_shifted(in_memory: bool) -> void:
	if _clue_light == null or is_open:
		if _clue_light and is_open:
			_clue_light.light_energy = 0.0
		return
	if in_memory:
		_clue_light.light_energy = 0.0
	else:
		_clue_light.light_energy = 0.72 if door_role == "MAIN_KEY_SPAWN" else 0.52


func _process(_delta: float) -> void:
	if is_open:
		_set_hint(false)
		return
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
	if _player and _player.has_method("set_custom_interact_hint"):
		var has_key := _manager != null and _manager.has_key(required_key_id)
		var msg := "[E] Buka Pintu" if has_key else "[E] Pintu Terkunci (Butuh Kunci)"
		_player.call("set_custom_interact_hint", self, msg if active else "")


func try_priority_interact() -> bool:
	if is_open or not _hint_active:
		return false
	try_open()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not _hint_active:
		return
	if Chapter2PuzzleManager.is_interact_pressed(event):
		try_open()
		get_viewport().set_input_as_handled()


func try_open() -> bool:
	if is_open:
		return true
	if _manager and _manager.has_key(required_key_id):
		_manager.consume_active_key()
		if door_role == "TRAP_JUMPSCARE":
			_trigger_trap_sequence()
			return true
		open_door(true)
		if door_role == "MAIN_KEY_SPAWN":
			var spawn_pos := Vector3(_center.x, maxf(_center.y - 0.85, 0.35), _center.z) + main_key_spawn_offset
			_manager.reveal_main_key(spawn_pos)
		return true

	# Locked rattle feedback
	Chapter3PuzzleManager.play_tone(self, 160.0, 95.0, 0.14, 18.0, -5.0, 0.35, _center)
	if _hinge:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y + 2.2, 0.06)
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y - 2.0, 0.06)
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y, 0.08)
	return false


func _trigger_trap_sequence() -> void:
	is_open = true
	_set_hint(false)
	if _clue_light:
		_clue_light.light_energy = 0.0
	Chapter3PuzzleManager.play_tone(self, 115.0, 72.0, 0.45, 5.5, -2.0, 0.55, _center)
	if _hinge:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y + open_angle_degrees * 0.72, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.24).timeout
	if is_inside_tree() and _manager:
		_manager.trigger_trap_door_jumpscare_and_reset(self, name)


func open_door(play_sfx: bool = true) -> void:
	if is_open:
		return
	is_open = true
	_set_hint(false)
	if _clue_light:
		_clue_light.light_energy = 0.0
	if _col:
		_col.set_deferred("disabled", true)
	if not unlocks_nav_link_path.is_empty():
		var link := get_node_or_null(unlocks_nav_link_path) as NavigationLink3D
		if link:
			link.enabled = true
	if _manager and required_key_id == "key_start":
		_manager.mark_initial_door_unlocked()

	if play_sfx:
		Chapter3PuzzleManager.play_tone(self, 340.0, 190.0, 0.38, 7.5, -5.0, 0.25, _center)
	if _hinge:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y + open_angle_degrees, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func reset_door() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_set_hint(false)
	restore_open(false)


func restore_open(opened: bool) -> void:
	is_open = opened
	if _col:
		_col.set_deferred("disabled", opened)
	if not unlocks_nav_link_path.is_empty():
		var link := get_node_or_null(unlocks_nav_link_path) as NavigationLink3D
		if link:
			link.enabled = opened
	if _hinge:
		_hinge.rotation_degrees.y = (_base_y + open_angle_degrees) if opened else _base_y
