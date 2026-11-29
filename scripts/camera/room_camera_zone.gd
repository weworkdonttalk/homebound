extends Area3D
class_name RoomCameraZone

## Zona ruangan berbasis Area3D untuk mengunci batas X/Y/Z CinematicCameraRig
## dan menyalakan/mematikan lampu ruangan secara dinamis.

@export var min_x: float = -10.0
@export var max_x: float = 55.0
@export var camera_y: float = 2.75
@export var camera_z_offset: float = 7.2
@export var room_lights: Array[NodePath] = []
@export var fade_duration: float = 0.65
@export var instant_snap_on_enter: bool = false

var _light_base_energies: Dictionary = {}
var _light_tween: Tween = null
var _is_active: bool = false


func _ready() -> void:
	add_to_group("room_camera_zones")
	collision_layer = 0
	collision_mask = 2 # Layer Player
	monitoring = true
	monitorable = false

	var scene_root: Node = get_tree().current_scene if (get_tree() and get_tree().current_scene) else owner
	if scene_root and "chapter_3" in scene_root.scene_file_path.to_lower():
		# Instant snap hanya untuk ruangan tertutup dinding (L1 Spawn, Desk, MainKeyRoom)
		# agar saat naik tangga / jalan di koridor L2-L3 kamera tidak patah-patah.
		instant_snap_on_enter = name in ["Room_L1_MainKeyRoom", "Room_L1_Spawn", "Room_L1_Desk"]

	for np in room_lights:
		var light := get_node_or_null(np) as Light3D
		if light:
			_light_base_energies[light] = light.light_energy if light.light_energy > 0.05 else 6.5

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Inisialisasi state awal frame 0 berdasarkan posisi Player saat spawn
	var player := _find_player()
	if player and _is_point_inside_zone(player.global_position):
		_activate_room(true)
	else:
		_set_lights_immediate(false)


func _on_body_entered(body: Node3D) -> void:
	if not _is_player(body) or _is_active:
		return
	_activate_room(false)


func _on_body_exited(body: Node3D) -> void:
	if not _is_player(body):
		return
	_deactivate_room(false)
	for zone in get_tree().get_nodes_in_group("room_camera_zones"):
		if zone != self and zone is RoomCameraZone:
			var other := zone as RoomCameraZone
			if other._is_point_inside_zone(body.global_position) and not other._is_active:
				other._activate_room(false)
				break


func _activate_room(immediate: bool) -> void:
	_is_active = true
	for zone in get_tree().get_nodes_in_group("room_camera_zones"):
		if zone != self and zone is RoomCameraZone and zone._is_active:
			(zone as RoomCameraZone)._deactivate_room(immediate)

	var cam := _find_camera_rig()
	if cam:
		if instant_snap_on_enter and not immediate and cam.has_method("set_room_zone_immediate"):
			var p := _find_player()
			var ppos := p.global_position if p else Vector3.ZERO
			cam.call("set_room_zone_immediate", min_x, max_x, camera_y, camera_z_offset, ppos)
		elif cam.has_method("set_room_zone"):
			cam.call("set_room_zone", min_x, max_x, camera_y, camera_z_offset)

	if immediate:
		_set_lights_immediate(true)
	else:
		_fade_lights(true)


func _deactivate_room(immediate: bool) -> void:
	_is_active = false
	if immediate:
		_set_lights_immediate(false)
	else:
		_fade_lights(false)


func _set_lights_immediate(on: bool) -> void:
	if _light_tween and _light_tween.is_valid():
		_light_tween.kill()
	for light: Light3D in _light_base_energies.keys():
		if not is_instance_valid(light):
			continue
		light.visible = on
		light.light_energy = float(_light_base_energies[light]) if on else 0.0


func _fade_lights(on: bool) -> void:
	if _light_tween and _light_tween.is_valid():
		_light_tween.kill()
	if _light_base_energies.is_empty():
		return

	_light_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for light: Light3D in _light_base_energies.keys():
		if not is_instance_valid(light):
			continue
		if on:
			light.visible = true
			_light_tween.tween_property(light, "light_energy", float(_light_base_energies[light]), fade_duration)
		else:
			_light_tween.tween_property(light, "light_energy", 0.0, fade_duration)

	if not on:
		_light_tween.chain().tween_callback(func() -> void:
			if not _is_active:
				for light: Light3D in _light_base_energies.keys():
					if is_instance_valid(light):
						light.visible = false
		)


func _is_player(node: Node) -> bool:
	return node != null and (node.name == "Player" or node.is_in_group("player"))


func _find_player() -> Node3D:
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent().get_parent()
	if scene_root:
		var p := scene_root.get_node_or_null("Player") as Node3D
		if p:
			return p
	return null


func _find_camera_rig() -> Node:
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent().get_parent()
	if scene_root:
		var c := scene_root.get_node_or_null("CameraRig")
		if c:
			return c
	return null


func _is_point_inside_zone(world_pos: Vector3) -> bool:
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var col := child as CollisionShape3D
			var local_pos := col.global_transform.affine_inverse() * world_pos
			var half := (col.shape as BoxShape3D).size * 0.5
			if absf(local_pos.x) <= half.x and absf(local_pos.y) <= half.y and absf(local_pos.z) <= half.z:
				return true
	return false
