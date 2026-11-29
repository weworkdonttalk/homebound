class_name Ch3ExitSplitWall
extends Node3D

## Controls Chapter 3's Exit Wall at DoorPortal (18.6, 0.06, 0.45).
## Requires key_main_exit; when activated, splits the back wall panels
## (MeshInstance3D4 & MeshInstance3D5 + colliders) apart sideways ("tembok terbelah")
## and triggers DoorPortal's blinding white exit transition.

@export var required_key_id: String = "key_main_exit"
@export var interact_range: float = 3.0
@export var split_offset_x: float = 1.15
@export var split_duration: float = 1.45

var is_split: bool = false

var _portal: Area3D = null
var _player: CharacterBody3D = null
var _manager: Chapter3PuzzleManager = null
var _left_mesh: Node3D = null
var _right_mesh: Node3D = null
var _left_col: Node3D = null
var _right_col: Node3D = null
var _left_mesh_closed: Vector3 = Vector3.ZERO
var _right_mesh_closed: Vector3 = Vector3.ZERO
var _left_col_closed: Vector3 = Vector3.ZERO
var _right_col_closed: Vector3 = Vector3.ZERO
var _beacon_light: OmniLight3D = null
var _hint_active: bool = false
var _tween: Tween = null


func _ready() -> void:
	_portal = get_parent() as Area3D
	if _portal:
		_portal.set("is_locked", true)
	_player = Chapter2PuzzleManager.find_player(self)

	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		_manager = scene_root.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
	if _manager == null and get_tree():
		_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager:
		_manager.register_exit_gate(self)
	if scene_root == null and get_parent() and get_parent().get_parent():
		scene_root = get_parent().get_parent()
	if scene_root:

		var wall := scene_root.get_node_or_null("Map_Static/lantai 1/tembok lantai 1")
		if wall:
			_left_mesh = wall.get_node_or_null("MeshInstance3D4") as Node3D
			_right_mesh = wall.get_node_or_null("MeshInstance3D5") as Node3D
			_left_col = wall.get_node_or_null("Col_MeshInstance3D4") as Node3D
			_right_col = wall.get_node_or_null("Col_MeshInstance3D5") as Node3D
			if _left_mesh:
				_left_mesh_closed = _left_mesh.position
			if _right_mesh:
				_right_mesh_closed = _right_mesh.position
			if _left_col:
				_left_col_closed = _left_col.position
			if _right_col:
				_right_col_closed = _right_col.position

	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "ExitBeaconLight"
	_beacon_light.light_color = Color(0.85, 0.94, 1.0)
	_beacon_light.omni_range = 7.5
	_beacon_light.light_energy = 0.0
	_beacon_light.shadow_enabled = false
	add_child(_beacon_light)
	_beacon_light.position = Vector3(0.0, 1.6, 0.85)


func set_beacon_active(active: bool) -> void:
	if _beacon_light:
		var tw := create_tween()
		tw.tween_property(_beacon_light, "light_energy", 2.2 if active else 0.0, 0.8)


func _process(_delta: float) -> void:
	if is_split:
		_set_hint(false)
		return
	if _player == null or not is_instance_valid(_player):
		_player = Chapter2PuzzleManager.find_player(self)
		return
	if Chapter2PuzzleManager.is_player_busy(_player):
		_set_hint(false)
		return
	var origin := _portal.global_position if _portal else global_position
	var d := Vector2(_player.global_position.x - origin.x, _player.global_position.z - origin.z).length()
	var vert_ok := absf(_player.global_position.y - origin.y) < 3.0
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
		var has_main := _manager != null and _manager.has_key(required_key_id)
		var msg := "[E] Masukkan Main Key (Belah Tembok Keluar)" if has_main else "[E] Tembok Segel (Butuh Main Key)"
		_player.call("set_custom_interact_hint", self, msg if active else "")


func try_priority_interact() -> bool:
	if is_split or not _hint_active:
		return false
	try_split_and_exit()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if is_split or not _hint_active:
		return
	if Chapter2PuzzleManager.is_interact_pressed(event):
		try_split_and_exit()
		get_viewport().set_input_as_handled()


func try_split_and_exit() -> void:
	if is_split:
		return
	if _manager == null or not _manager.has_key(required_key_id):
		Chapter3PuzzleManager.play_tone(self, 120.0, 75.0, 0.16, 16.0, -5.0, 0.35, global_position)
		return

	is_split = true
	_set_hint(false)
	_manager.consume_active_key()
	_manager.mark_exit_wall_split()
	_manager.mark_chapter_completed()

	# Stop monster & lock player for dramatic wall-splitting escape
	if get_tree():
		for enemy in get_tree().get_nodes_in_group("eraser_ai"):
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
	if _player:
		Chapter2PuzzleManager.set_player_cutscene_lock(_player, true)

	Chapter3PuzzleManager.play_tone(self, 62.0, 42.0, 1.35, 3.2, -1.0, 0.55, global_position)
	var scene_root := get_tree().current_scene if get_tree() else null
	var rig := scene_root.find_child("CameraRig", true, false) if scene_root else null
	if rig and rig.has_method("trigger_dimension_shake"):
		rig.call("trigger_dimension_shake", 1.15, 0.34)

	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _left_mesh:
		_tween.tween_property(_left_mesh, "position:x", _left_mesh_closed.x - split_offset_x, split_duration)
	if _left_col:
		_tween.tween_property(_left_col, "position:x", _left_col_closed.x - split_offset_x, split_duration)
	if _right_mesh:
		_tween.tween_property(_right_mesh, "position:x", _right_mesh_closed.x + split_offset_x, split_duration)
	if _right_col:
		_tween.tween_property(_right_col, "position:x", _right_col_closed.x + split_offset_x, split_duration)

	var spot := _portal.get_node_or_null("BlindingPortalSpot") as SpotLight3D if _portal else null
	if spot:
		spot.visible = true
		_tween.tween_property(spot, "light_energy", 32.0, split_duration)

	await _tween.finished
	if not is_inside_tree():
		return

	if _portal:
		_portal.set("is_locked", false)
		if _portal.has_method("start_cinematic_cutscene") and _player:
			_portal.call("start_cinematic_cutscene", _player)


func reset_gate() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	is_split = false
	_set_hint(false)
	if _left_mesh:
		_left_mesh.position = _left_mesh_closed
	if _right_mesh:
		_right_mesh.position = _right_mesh_closed
	if _left_col:
		_left_col.position = _left_col_closed
	if _right_col:
		_right_col.position = _right_col_closed
	if _portal:
		_portal.set("is_locked", true)
		var spot := _portal.get_node_or_null("BlindingPortalSpot") as SpotLight3D
		if spot:
			spot.light_energy = 0.0
			spot.visible = false
	set_beacon_active(false)


func restore_split() -> void:
	is_split = true
	if _left_mesh:
		_left_mesh.position.x = _left_mesh_closed.x - split_offset_x
	if _left_col:
		_left_col.position.x = _left_col_closed.x - split_offset_x
	if _right_mesh:
		_right_mesh.position.x = _right_mesh_closed.x + split_offset_x
	if _right_col:
		_right_col.position.x = _right_col_closed.x + split_offset_x
	if _portal:
		_portal.set("is_locked", false)
