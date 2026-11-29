class_name Ch3ExitSplitWall
extends Node3D

## Controls Chapter 3's Exit Wall at DoorPortal (east wall of L1: x=46.08, z=4.11).
## Requires key_main_exit; when activated, triggers DoorPortal's cinematic cutscene,
## slides MeshInstance3D3 (-Z) and MeshInstance3D2 (+Z) (+ colliders) apart sideways
## with dust particles & PortalLightGate glow, then walks the player out into white fade.

const ENDING_CREDITS_SCENE_PATH := "res://scenes/ending/ending_credits.tscn"
const WIND_STREAKS_SCRIPT: Script = preload("res://wind_streaks.gd")
const FALL_DEPTH: float = 12.0
const ASH_COLOR := Color(0.72, 0.70, 0.66)

@export var required_key_id: String = "key_main_exit"
@export var interact_range: float = 3.2
@export var split_offset_z: float = 2.15
@export var split_duration: float = 1.50

@export_group("Ending Cutscene")
## Node keyhole asli di dinding keluar (door_knob.glb).
@export var keyhole_node_path: NodePath = NodePath("Map_Static/Sketchfab_Scene2")
## Koreksi halus bila pusat mesh keyhole tidak pas di lubangnya.
@export var keyhole_anchor_offset: Vector3 = Vector3.ZERO
## Jarak kunci melayang di depan keyhole sebelum disisipkan.
@export var key_hover_distance: float = 0.45
## Kedalaman batang kunci yang masuk ke lubang (meter).
@export var key_insert_depth: float = 0.05
## Rotasi kunci saat menyentuh lubang.
@export var key_insert_euler_deg: Vector3 = Vector3(0.0, 0.0, 90.0)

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

# Referensi yang dipakai fase ending (kunci -> hutan -> jumpscare -> jatuh)
var _cut_cam: Camera3D = null
var _walkway: StaticBody3D = null
var _ending_floor_y: float = 0.065
var _ash_rect: ColorRect = null
var _ending_started: bool = false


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
		var wall := scene_root.get_node_or_null("Map_Static/lantai 1/tembok samping")
		if wall:
			_left_mesh = wall.get_node_or_null("MeshInstance3D3") as Node3D
			_right_mesh = wall.get_node_or_null("MeshInstance3D2") as Node3D
			_left_col = wall.get_node_or_null("Col_MeshInstance3D3") as Node3D
			_right_col = wall.get_node_or_null("Col_MeshInstance3D2") as Node3D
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
	_beacon_light.omni_range = 8.5
	_beacon_light.light_energy = 0.0
	_beacon_light.shadow_enabled = false
	add_child(_beacon_light)
	_beacon_light.position = Vector3(-0.75, 1.6, 0.0)

	if _portal and _portal.find_child("PortalLightGate", true, false) == null:
		call_deferred("_setup_portal_light_gate")


func _setup_portal_light_gate() -> void:
	if _portal == null or not is_instance_valid(_portal) or _portal.find_child("PortalLightGate", true, false) != null:
		return
	var gate_scene := load("res://scenes/props/portal_light_gate.tscn") as PackedScene
	if gate_scene:
		var gate := gate_scene.instantiate() as Node3D
		gate.name = "PortalLightGate"
		_portal.add_child(gate)
		gate.position = Vector3(0.62, 0.0, 0.0)
		gate.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		gate.scale = Vector3(1.4, 1.25, 1.0)
		var core_quad := gate.get_node_or_null("CoreGlowQuad") as Node3D
		if core_quad:
			core_quad.visible = false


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
		var am_lock: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
		if am_lock:
			am_lock.play_door_knock(global_position)
		else:
			Chapter3PuzzleManager.play_tone(self, 120.0, 75.0, 0.16, 16.0, -5.0, 0.35, global_position)
		return

	is_split = true
	_set_hint(false)
	set_beacon_active(false)
	var main_key := _manager.get_key_node(required_key_id) as Node3D
	_manager.consume_active_key(false)
	_manager.mark_exit_wall_split()
	_manager.mark_chapter_completed()

	if _portal:
		_portal.set("is_locked", false)
		_portal.set("is_triggered", true)
		_portal.set_deferred("monitoring", false)
		_portal.set_deferred("monitorable", false)

	# Stop monster & lock player for dramatic wall-splitting escape cutscene
	if get_tree():
		for enemy in get_tree().get_nodes_in_group("eraser_ai"):
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
				enemy.set_process(false)
				if enemy is Node3D:
					(enemy as Node3D).visible = false
	if _player:
		Chapter2PuzzleManager.set_player_cutscene_lock(_player, true)

	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.stop_chase(2.0)

	if DisplayServer.get_name() != "headless" and _player != null:
		call_deferred("_run_forest_ending_cutscene", main_key)
	else:
		animate_wall_split(split_duration)


func _run_forest_ending_cutscene(main_key: Node3D) -> void:
	if not is_inside_tree():
		return
	var scene_root := get_tree().current_scene
	if scene_root == null or _player == null or not is_instance_valid(_player):
		animate_wall_split(split_duration)
		return

	# Keep the gameplay locomotion state machine from replacing scripted Walk/Fall clips.
	Chapter2PuzzleManager.set_player_cutscene_lock(_player, true)

	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	var base_y := maxf(_player.global_position.y, 0.065)
	var stand_pos := Vector3(44.25, base_y, 4.11)
	var turn_pos := Vector3(52.5, base_y, 4.11)
	var first_walk_dir := (turn_pos - stand_pos).normalized()
	# Follow the right-hand branch visible from the chapter's entrance.
	var turn_right_dir := Vector3(-first_walk_dir.z, 0.0, first_walk_dir.x)
	var walk_end_pos := turn_pos + first_walk_dir * 4.0 + turn_right_dir * 4.4
	var ambush_pos := walk_end_pos + first_walk_dir * 2.0 + turn_right_dir * 2.0
	var bush_focus := ambush_pos + Vector3(0.0, 1.4, 0.0)
	var turn_walk_dir := (walk_end_pos - turn_pos).normalized()
	var v_node := _player.get("visual_node") as Node3D
	var b_node := _player.get("body") as Node3D
	var anim_player := _get_player_animation_player(_player)

	# --- Titik keyhole diambil dari node asli, bukan angka mati ---------------
	var anchor := _resolve_keyhole_anchor(scene_root)
	var hole_pos: Vector3 = anchor.get("pos", Vector3(45.545, 1.62, 4.06))
	var out_dir: Vector3 = anchor.get("normal", Vector3.LEFT)
	var in_dir := -out_dir

	# --- Panggung hutan di luar tembok ---------------------------------------
	var walkway := StaticBody3D.new()
	walkway.name = "ExitForestWalkway"
	var w_shape := CollisionShape3D.new()
	var w_box := BoxShape3D.new()
	w_box.size = Vector3(34.0, 0.5, 12.0)
	w_shape.shape = w_box
	walkway.add_child(w_shape)
	var turn_shape := CollisionShape3D.new()
	var turn_box := BoxShape3D.new()
	turn_box.size = Vector3(14.0, 0.5, 24.0)
	turn_shape.shape = turn_box
	turn_shape.position = Vector3(-1.5, 0.0, 3.8)
	walkway.add_child(turn_shape)
	scene_root.add_child(walkway)
	walkway.global_position = Vector3(58.0, base_y - 0.25, 4.11)
	_walkway = walkway
	_ending_floor_y = base_y

	var corridor_fill := OmniLight3D.new()
	corridor_fill.name = "CorridorEndingFill"
	corridor_fill.light_color = Color(0.92, 0.89, 0.84)
	corridor_fill.omni_range = 16.0
	corridor_fill.light_energy = 0.55
	corridor_fill.shadow_enabled = false
	scene_root.add_child(corridor_fill)
	corridor_fill.global_position = Vector3(43.4, base_y + 2.45, 4.11)

	var sky_moon := DirectionalLight3D.new()
	sky_moon.name = "ForestEndingSkyDir"
	sky_moon.light_color = Color(0.74, 0.85, 1.0)
	sky_moon.light_energy = 0.42
	sky_moon.light_volumetric_fog_energy = 1.6
	sky_moon.shadow_enabled = false
	sky_moon.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	scene_root.add_child(sky_moon)

	var moon_spot := SpotLight3D.new()
	moon_spot.name = "ForestEndingMoonSpot"
	moon_spot.light_color = Color(0.78, 0.90, 1.0)
	moon_spot.light_energy = 6.0
	moon_spot.light_volumetric_fog_energy = 2.2
	moon_spot.spot_range = 55.0
	moon_spot.spot_angle = 78.0
	moon_spot.shadow_enabled = false
	scene_root.add_child(moon_spot)
	moon_spot.global_position = Vector3(56.0, base_y + 11.5, 6.0)
	moon_spot.look_at(Vector3(56.5, base_y + 0.5, 4.11), Vector3.UP)

	var path_fill := OmniLight3D.new()
	path_fill.name = "ForestPathFill"
	path_fill.light_color = Color(0.78, 0.88, 1.0)
	path_fill.omni_range = 28.0
	path_fill.light_energy = 0.85
	path_fill.light_volumetric_fog_energy = 1.6
	path_fill.shadow_enabled = false
	scene_root.add_child(path_fill)
	path_fill.global_position = Vector3(56.5, base_y + 4.0, 4.11)

	var exit_practical := OmniLight3D.new()
	exit_practical.name = "ForestExitPractical"
	exit_practical.light_color = Color(1.0, 0.78, 0.60)
	exit_practical.omni_range = 10.0
	exit_practical.light_energy = 0.0
	exit_practical.light_volumetric_fog_energy = 0.35
	exit_practical.shadow_enabled = false
	scene_root.add_child(exit_practical)
	exit_practical.global_position = Vector3(49.0, base_y + 2.8, 4.11)

	var rev := scene_root.find_child("MonsterRevealCutscene", true, false)
	if rev:
		rev.set("has_triggered", true)
		rev.set_process(false)

	# --- Cahaya kecil di lubang kunci ---------------------------------------
	var lock_light := OmniLight3D.new()
	lock_light.name = "ExitKeyholeLight"
	lock_light.light_color = Color(1.0, 0.84, 0.45)
	lock_light.omni_range = 3.2
	lock_light.light_energy = 0.0
	lock_light.shadow_enabled = false
	scene_root.add_child(lock_light)
	lock_light.global_position = hole_pos + out_dir * 0.55 + Vector3(0.0, 0.12, 0.0)

	# --- Kamera sinematik ----------------------------------------------------
	var rig := scene_root.find_child("CameraRig", true, false)
	var prev_cam := get_viewport().get_camera_3d()
	if rig:
		rig.set_process(false)
		rig.set_physics_process(false)
		if "is_cutscene_override" in rig:
			rig.set("is_cutscene_override", true)
		if "_is_focusing" in rig:
			rig.set("_is_focusing", true)

	var cut_cam := Camera3D.new()
	cut_cam.name = "EndingForestCutsceneCam"
	cut_cam.fov = prev_cam.fov if prev_cam else 52.0
	scene_root.add_child(cut_cam)
	cut_cam.global_transform = prev_cam.global_transform if prev_cam else Transform3D(Basis(), Vector3(43.4, base_y + 1.7, 4.9))
	cut_cam.make_current()
	_cut_cam = cut_cam

	var camera_key := SpotLight3D.new()
	camera_key.name = "ForestCameraKeyLight"
	camera_key.light_color = Color(1.0, 0.88, 0.72)
	camera_key.light_energy = 0.0
	camera_key.spot_range = 18.0
	camera_key.spot_angle = 46.0
	camera_key.light_volumetric_fog_energy = 0.2
	camera_key.shadow_enabled = false
	cut_cam.add_child(camera_key)
	camera_key.position = Vector3(0.0, -0.15, -0.3)

	var vig := scene_root.find_child("VignetteRect", true, false)
	if vig:
		vig.set("camera", cut_cam)
		if "vignette_opacity" in vig:
			create_tween().tween_property(vig, "vignette_opacity", 0.36, 0.8)
		if "inner_radius" in vig:
			create_tween().tween_property(vig, "inner_radius", 0.56, 0.8)
		if "outer_radius" in vig:
			create_tween().tween_property(vig, "outer_radius", 1.32, 0.8)

	if is_instance_valid(main_key):
		main_key.visible = true
		if main_key.global_position.distance_to(_player.global_position) > 4.0:
			main_key.global_position = _player.global_position + Vector3(-0.34, 0.92, 0.28)

	# ======================= FASE 1: PREP (0.00 - 0.55) =======================
	_play_anim(anim_player, "Idle", 0.15, 1.0)
	var face_yaw := atan2(first_walk_dir.x, first_walk_dir.z)
	var prep_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	prep_tw.tween_property(_player, "global_position", stand_pos, 0.45)
	if v_node and v_node != _player:
		prep_tw.tween_property(v_node, "global_position", stand_pos, 0.45)
		prep_tw.tween_property(v_node, "rotation:y", face_yaw, 0.40)
	if b_node:
		prep_tw.tween_property(b_node, "rotation:y", face_yaw, 0.40)
	var cam_back_xform := Transform3D(
		Basis(), hole_pos + out_dir * 2.90 + Vector3(0.0, 0.34, 0.52)
	).looking_at(hole_pos + Vector3(0.0, -0.08, 0.0), Vector3.UP)
	prep_tw.tween_property(cut_cam, "global_transform", cam_back_xform, 0.55)
	prep_tw.tween_property(cut_cam, "fov", 50.0, 0.55)
	await prep_tw.finished
	if not is_inside_tree():
		return

	# ================== FASE 2: KUNCI MELAYANG (0.55 - 1.60) ==================
	var lock_pos_hover := hole_pos + out_dir * key_hover_distance
	var lock_pos_insert := hole_pos + in_dir * key_insert_depth
	var key_target_basis := Basis.from_euler(Vector3(
		deg_to_rad(key_insert_euler_deg.x),
		deg_to_rad(key_insert_euler_deg.y),
		deg_to_rad(key_insert_euler_deg.z)
	))
	var key_target_scale := Vector3(0.00120, 0.00120, 0.00120)
	var cam_closeup_xform := Transform3D(
		Basis(), hole_pos + out_dir * 1.15 + Vector3(0.0, 0.10, 0.44)
	).looking_at(hole_pos, Vector3.UP)

	if am:
		am.play_sfx(am.SFX_KEY_PICKUP, -4.0)

	var fly_tw := create_tween().set_parallel(true)
	fly_tw.tween_property(cut_cam, "global_transform", cam_closeup_xform, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	fly_tw.tween_property(cut_cam, "fov", 42.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly_tw.tween_property(lock_light, "light_energy", 0.40, 0.90)

	if is_instance_valid(main_key):
		var start_key_pos := main_key.global_position
		var start_key_scale := main_key.scale
		var start_key_quat := main_key.global_transform.basis.orthonormalized().get_rotation_quaternion()
		var end_key_quat := key_target_basis.get_rotation_quaternion()
		fly_tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(main_key):
				return
			var arc_y := sin(t * PI) * 0.42
			var p := start_key_pos.lerp(lock_pos_hover, t)
			p.y += arc_y
			main_key.global_position = p
			main_key.scale = start_key_scale.lerp(key_target_scale, t)
			var q := start_key_quat.slerp(end_key_quat, minf(t * 1.15, 1.0))
			main_key.global_transform = Transform3D(Basis(q).scaled(main_key.scale), p)
		, 0.0, 1.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await fly_tw.finished
	if not is_inside_tree():
		return

	# ================= FASE 3: MASUK LUBANG (1.60 - 1.95) =====================
	var insert_tw := create_tween().set_parallel(true)
	if is_instance_valid(main_key):
		insert_tw.tween_property(main_key, "global_position", lock_pos_insert, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	insert_tw.tween_property(lock_light, "light_energy", 0.50, 0.35)
	await insert_tw.finished
	if not is_inside_tree():
		return

	if am:
		am.play_sfx_3d(am.SFX_CLOCK_MUTER, lock_pos_insert, 0.0, 18.0)

	# =================== FASE 4: DIPUTAR (1.95 - 2.70) =======================
	var turn_tw := create_tween().set_parallel(true)
	if is_instance_valid(main_key):
		turn_tw.tween_method(func(angle_rad: float) -> void:
			if not is_instance_valid(main_key):
				return
			var spun_basis := Basis(in_dir, angle_rad) * key_target_basis
			main_key.global_transform = Transform3D(spun_basis.scaled(key_target_scale), lock_pos_insert)
		, 0.0, PI, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	turn_tw.tween_property(lock_light, "light_energy", 0.75, 0.75)
	await turn_tw.finished
	if not is_inside_tree():
		return

	# ============= FASE 5: UNLOCK + KUNCI MEMUDAR (2.70 - 3.90) ==============
	if am:
		am.play_sfx(am.SFX_UI_UNLOCK, -2.0)
		am.play_sfx(am.SFX_PORTAL_SOLVED, -4.0)
	await get_tree().create_timer(0.60).timeout
	if not is_inside_tree():
		return

	if is_instance_valid(main_key):
		var key_out := create_tween().set_parallel(true)
		key_out.tween_property(main_key, "scale", Vector3(0.00001, 0.00001, 0.00001), 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		key_out.tween_property(main_key, "global_position", lock_pos_insert + in_dir * 0.05, 0.60)
		key_out.tween_property(lock_light, "light_energy", 0.0, 0.60)
		key_out.chain().tween_callback(func() -> void:
			if is_instance_valid(main_key):
				main_key.visible = false
		)
	_spawn_keyhole_spark(scene_root, lock_pos_insert, out_dir)

	# ================= FASE 6: TEMBOK BELAH (3.90 - 5.50) ====================
	var cam_reveal_xform := Transform3D(
		Basis(), hole_pos + out_dir * 2.60 + Vector3(0.0, 0.30, 0.95)
	).looking_at(Vector3(hole_pos.x + 6.0, base_y + 1.30, 4.11), Vector3.UP)
	var split_cam_tw := create_tween().set_parallel(true)
	split_cam_tw.tween_property(cut_cam, "global_transform", cam_reveal_xform, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	split_cam_tw.tween_property(cut_cam, "fov", 54.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var we := scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		var forest_env_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		forest_env_tw.tween_property(we.environment, "ambient_light_energy", 0.28, 1.8)
		forest_env_tw.tween_property(we.environment, "ambient_light_color", Color(0.22, 0.28, 0.40), 1.8)
		forest_env_tw.tween_property(we.environment, "fog_depth_begin", 12.0, 1.8)
		forest_env_tw.tween_property(we.environment, "fog_depth_end", 70.0, 1.8)
		forest_env_tw.tween_property(we.environment, "fog_density", 0.010, 1.8)
		forest_env_tw.tween_property(we.environment, "volumetric_fog_density", 0.010, 1.8)
		forest_env_tw.tween_property(we.environment, "volumetric_fog_albedo", Color(0.42, 0.50, 0.66), 1.8)
		forest_env_tw.tween_property(we.environment, "volumetric_fog_anisotropy", 0.76, 1.8)
		forest_env_tw.tween_property(we.environment, "adjustment_brightness", 0.78, 1.8)
		forest_env_tw.tween_property(we.environment, "adjustment_contrast", 1.08, 1.8)
		forest_env_tw.tween_property(we.environment, "adjustment_saturation", 0.90, 1.8)
		forest_env_tw.tween_property(we.environment, "glow_intensity", 0.36, 1.8)
		forest_env_tw.tween_property(we.environment, "glow_bloom", 0.06, 1.8)
	var forest_lights_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	forest_lights_tw.tween_property(exit_practical, "light_energy", 0.45, 1.4)
	forest_lights_tw.tween_property(camera_key, "light_energy", 1.2, 1.2)
	var map_moon_beam := scene_root.find_child("MoonBeam_L4", true, false) as SpotLight3D
	if map_moon_beam:
		forest_lights_tw.tween_property(map_moon_beam, "light_energy", 2.8, 1.8)
		forest_lights_tw.tween_property(map_moon_beam, "light_volumetric_fog_energy", 4.8, 1.8)
	var entrance_moon_beam := scene_root.find_child("MoonBeam_L3", true, false) as SpotLight3D
	if entrance_moon_beam:
		forest_lights_tw.tween_property(entrance_moon_beam, "light_energy", 1.8, 1.8)
		forest_lights_tw.tween_property(entrance_moon_beam, "light_volumetric_fog_energy", 3.8, 1.8)
	var player_headlamp := _player.find_child("HeadlampSpotLight", true, false) as SpotLight3D
	if player_headlamp:
		forest_lights_tw.tween_property(player_headlamp, "light_energy", 0.55, 1.4)
		forest_lights_tw.tween_property(player_headlamp, "light_volumetric_fog_energy", 0.8, 1.4)
	var player_rim := _player.get_node_or_null("PlayerRimLight") as OmniLight3D
	if player_rim:
		forest_lights_tw.tween_property(player_rim, "light_energy", 0.45, 1.4)

	animate_wall_split(maxf(split_duration, 1.65))
	await get_tree().create_timer(1.60).timeout
	if not is_inside_tree():
		return

	# ================== FASE 7: JALAN KE HUTAN (5.50 - 14.30) ================
	_play_anim(anim_player, "Walk", 0.2, 0.65)
	var cam_turn_xform := Transform3D(
		Basis(), turn_pos - turn_walk_dir * 3.1 + Vector3(0.0, 0.95, 0.0)
	).looking_at(turn_pos + turn_walk_dir * 2.0 + Vector3(0.0, 0.90, 0.0), Vector3.UP)
	var first_walk_cam_xform := Transform3D(
		Basis(), turn_pos - first_walk_dir * 3.1 + Vector3(0.0, 0.95, 0.0)
	).looking_at(turn_pos + first_walk_dir * 2.0 + Vector3(0.0, 0.90, 0.0), Vector3.UP)
	var first_walk_tw := create_tween().set_parallel(true)
	first_walk_tw.tween_property(_player, "global_position", turn_pos, 4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if v_node and v_node != _player:
		first_walk_tw.tween_property(v_node, "global_position", turn_pos, 4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	first_walk_tw.tween_property(cut_cam, "global_transform", first_walk_cam_xform, 4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	first_walk_tw.tween_property(cut_cam, "fov", 52.0, 4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await first_walk_tw.finished
	if not is_inside_tree():
		return

	var turn_yaw := atan2(turn_walk_dir.x, turn_walk_dir.z)
	var corner_cam_start := cut_cam.global_position
	var corner_cam_end := cam_turn_xform.origin
	var corner_focus_start := turn_pos + first_walk_dir * 2.0 + Vector3(0.0, 0.90, 0.0)
	var corner_focus_end := turn_pos + turn_walk_dir * 2.0 + Vector3(0.0, 0.90, 0.0)
	var corner_turn_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if v_node and v_node != _player:
		corner_turn_tw.tween_property(v_node, "rotation:y", turn_yaw, 1.05)
	if b_node:
		corner_turn_tw.tween_property(b_node, "rotation:y", turn_yaw, 1.05)
	corner_turn_tw.tween_method(func(t: float) -> void:
		var cam_pos := corner_cam_start.lerp(corner_cam_end, t) + turn_right_dir * (0.85 * sin(t * PI))
		var focus := corner_focus_start.lerp(corner_focus_end, t)
		cut_cam.global_transform = Transform3D(Basis(), cam_pos).looking_at(focus, Vector3.UP)
	, 0.0, 1.0, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await corner_turn_tw.finished
	if not is_inside_tree():
		return

	var cam_walk_end := Transform3D(
		Basis(), walk_end_pos - turn_walk_dir * 3.1 + Vector3(0.0, 0.95, 0.0)
	).looking_at(walk_end_pos + turn_walk_dir * 2.0 + Vector3(0.0, 0.90, 0.0), Vector3.UP)
	var second_walk_dur := turn_pos.distance_to(walk_end_pos) / 1.75
	var second_walk_tw := create_tween().set_parallel(true)
	second_walk_tw.tween_property(_player, "global_position", walk_end_pos, second_walk_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if v_node and v_node != _player:
		second_walk_tw.tween_property(v_node, "global_position", walk_end_pos, second_walk_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	second_walk_tw.tween_property(cut_cam, "global_transform", cam_walk_end, second_walk_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	second_walk_tw.tween_property(cut_cam, "fov", 52.0, second_walk_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if am:
		for step_i in 18:
			get_tree().create_timer(0.30 + float(step_i) * 0.50).timeout.connect(func() -> void:
				if is_instance_valid(am) and is_inside_tree():
					am.play_sfx(am.SFX_STEP_DIRT, -9.0, randf_range(0.94, 1.06))
			)

	await second_walk_tw.finished
	if not is_inside_tree():
		return

	# ================== FASE 8: MELIHAT SEMAK (14.30 - 17.70) =================
	_play_anim(anim_player, "Idle", 0.28, 1.0)
	var bush_dir := bush_focus - _player.global_position
	bush_dir.y = 0.0
	bush_dir = bush_dir.normalized()
	var bush_yaw := atan2(bush_dir.x, bush_dir.z)
	var bush_cam_xform := Transform3D(
		Basis(), walk_end_pos - turn_walk_dir * 2.5 + Vector3(0.0, 1.55, 0.0)
	).looking_at(bush_focus, Vector3.UP)
	var look_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if v_node and v_node != _player:
		look_tw.tween_property(v_node, "rotation:y", bush_yaw, 0.7)
	if b_node:
		look_tw.tween_property(b_node, "rotation:y", bush_yaw, 0.7)
	look_tw.tween_property(cut_cam, "global_transform", bush_cam_xform, 0.7)
	look_tw.tween_property(cut_cam, "fov", 46.0, 0.7)
	await look_tw.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	if am:
		am.stop_ambience(1.2)
		am.stop_bgm(1.2)
		am.play_sfx_3d(am.SFX_ERASER_DRONE, ambush_pos, -2.0, 30.0)
	if is_instance_valid(moon_spot):
		create_tween().tween_property(moon_spot, "light_energy", 3.6, 1.50).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(sky_moon):
		create_tween().tween_property(sky_moon, "light_energy", 0.32, 1.50).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(path_fill):
		create_tween().tween_property(path_fill, "light_energy", 0.55, 1.50).set_trans(Tween.TRANS_SINE)

	await get_tree().create_timer(1.50).timeout
	if not is_inside_tree():
		return

	# ============= FASE 9: MONSTER MUNCUL (17.70 - 19.20) ====================
	var eraser := scene_root.find_child("TheEraser", true, false) as Node3D
	var monster_spot := SpotLight3D.new()
	monster_spot.name = "MonsterRevealSpot"
	monster_spot.light_color = Color(0.74, 0.82, 1.0)
	monster_spot.light_energy = 8.0
	monster_spot.spot_range = 18.0
	monster_spot.spot_angle = 48.0
	monster_spot.shadow_enabled = false
	scene_root.add_child(monster_spot)
	monster_spot.global_position = _player.global_position + Vector3(-1.0, 3.0, -1.5)
	monster_spot.look_at(ambush_pos + Vector3(0.0, 1.8, 0.0), Vector3.UP)

	var monster_fill := OmniLight3D.new()
	monster_fill.name = "MonsterRevealFill"
	monster_fill.light_color = Color(0.82, 0.62, 0.42)
	monster_fill.omni_range = 8.0
	monster_fill.light_energy = 1.4
	monster_fill.shadow_enabled = false
	scene_root.add_child(monster_fill)
	monster_fill.global_position = ambush_pos + Vector3(-1.5, 1.8, -1.0)
	var reveal_light_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reveal_light_tw.tween_property(exit_practical, "light_energy", 0.45, 0.8)
	reveal_light_tw.tween_property(camera_key, "light_energy", 1.2, 0.8)
	if eraser:
		eraser.visible = true
		eraser.set_physics_process(true)
		eraser.set_process(true)
		eraser.global_position = ambush_pos
		if eraser.has_method("enter_cutscene_mode"):
			eraser.call("enter_cutscene_mode", _player.global_position)
		eraser.velocity = Vector3.ZERO
		eraser.set_physics_process(false)
	if am:
		am.play_sfx_3d(am.SFX_ERASER_EXPOSE_HIT, ambush_pos, 2.0, 28.0)

	var reveal_target := (eraser.global_position if eraser else ambush_pos) + Vector3(0.0, 2.10, 0.0)
	var reveal_player_focus := _player.global_position + Vector3(0.0, 1.0, 0.0)
	var reveal_focus := reveal_player_focus.lerp(reveal_target, 0.55)
	var reveal_cam_pos := _player.global_position - turn_walk_dir * 3.5 + Vector3(0.0, 2.0, 0.0)
	var reveal_cam_xform := Transform3D(
		Basis(), reveal_cam_pos
	).looking_at(reveal_focus, Vector3.UP)
	var reveal_tw := create_tween().set_parallel(true)
	reveal_tw.tween_property(cut_cam, "global_transform", reveal_cam_xform, 1.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal_tw.tween_property(cut_cam, "fov", 54.0, 1.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await reveal_tw.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return

	# ============== FASE 10: JUMPSCARE (19.20 - 21.40) =======================
	if eraser and eraser.has_method("play_ending_jumpscare"):
		eraser.call("play_ending_jumpscare", _player, _start_ending_fall)
	else:
		_start_ending_fall()


## Titik lubang kunci diambil dari mesh door_knob asli, jadi kunci selalu masuk
## ke lubangnya walau prop dipindah-pindah di editor.
func _resolve_keyhole_anchor(scene_root: Node) -> Dictionary:
	var fallback := Vector3(45.545, 1.62, 4.06)
	var normal := Vector3.LEFT
	var player_pos := _player.global_position if _player else Vector3(43.5, 0.0, 4.11)
	var keyhole := scene_root.get_node_or_null(keyhole_node_path) as Node3D
	if keyhole == null:
		keyhole = scene_root.get_node_or_null("Map_Static/Sketchfab_Scene2") as Node3D
	if keyhole == null:
		return {"pos": fallback, "normal": normal}

	var box := AABB()
	var has_box := false
	for child in keyhole.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var world_box: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = world_box if not has_box else box.merge(world_box)
		has_box = true

	# Titik masuk = pusat knob (lubang kunci sebenarnya), bukan pusat pelat.
	var anchor := fallback
	var knob := keyhole.find_child("knob", true, false) as Node3D
	if knob:
		anchor = knob.global_position
	elif has_box:
		anchor = box.get_center()

	if has_box:
		# Pelat kunci itu tipis: sumbu dengan tebal terkecil = normal dinding.
		if box.size.x <= box.size.z:
			normal = Vector3.LEFT if anchor.x > player_pos.x else Vector3.RIGHT
		else:
			normal = Vector3.FORWARD if anchor.z > player_pos.z else Vector3.BACK

	return {"pos": anchor + keyhole_anchor_offset, "normal": normal}


## Percikan kecil saat kunci larut di dalam lubang.
func _spawn_keyhole_spark(scene_root: Node, at: Vector3, out_dir: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var spark := GPUParticles3D.new()
	spark.one_shot = true
	spark.explosiveness = 0.9
	spark.amount = 18
	spark.lifetime = 0.7
	var pm := ParticleProcessMaterial.new()
	pm.direction = out_dir
	pm.spread = 38.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0.0, -0.9, 0.0)
	spark.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.55, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.42)
	sm.material = mat
	spark.draw_pass_1 = sm
	scene_root.add_child(spark)
	spark.global_position = at
	spark.emitting = true
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		if is_instance_valid(spark):
			spark.queue_free()
	)


## Fase jatuh: dipanggil dari callback blackout TheEraser.
func _start_ending_fall() -> void:
	if _ending_started or not is_inside_tree():
		return
	_ending_started = true
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	var anim_player := _get_player_animation_player(_player)
	var v_node: Node3D = (_player.get("visual_node") as Node3D) if _player else null

	# Keep the monster grounded after removing the temporary walkway for the fall.
	var eraser := scene_root.find_child("TheEraser", true, false) as CharacterBody3D
	if eraser:
		var support_floor := StaticBody3D.new()
		support_floor.name = "EndingMonsterSupportFloor"
		support_floor.collision_layer = 1
		var support_shape := CollisionShape3D.new()
		var support_box := BoxShape3D.new()
		support_box.size = Vector3(3.2, 0.5, 3.2)
		support_shape.shape = support_box
		support_floor.add_child(support_shape)
		scene_root.add_child(support_floor)
		support_floor.global_position = Vector3(
			eraser.global_position.x,
			_ending_floor_y - 0.25,
			eraser.global_position.z
		)

	# 1. Remove the forest walkway so the scripted fall can pass through it.
	if is_instance_valid(_walkway):
		_walkway.queue_free()
		_walkway = null

	# 2. Kamera sinematik kembali aktif (jumpscare cam sudah dibuang)
	if is_instance_valid(_cut_cam):
		_cut_cam.make_current()
		var vig := scene_root.find_child("VignetteRect", true, false)
		if vig:
			vig.set("camera", _cut_cam)
			if "vignette_opacity" in vig:
				vig.set("vignette_opacity", 0.40)

	# 3. Kelopak mata membuka celah: pemain sadar sedang jatuh
	_peek_through_eyelids(scene_root)

	# 4. Keep the player framed while the camera descends at the same rate.
	_play_anim(anim_player, "Fall", 0.12, 1.0)
	var fall_dur := 1.85
	var v_from := v_node.global_position if v_node else Vector3.ZERO
	var fall_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _player:
		fall_tw.tween_property(_player, "global_position", _player.global_position + Vector3(0.0, -FALL_DEPTH, 0.0), fall_dur)
	if v_node:
		fall_tw.tween_property(v_node, "global_position", v_from + Vector3(0.0, -FALL_DEPTH, 0.0), fall_dur)
	if is_instance_valid(_cut_cam):
		fall_tw.tween_property(_cut_cam, "global_position", _cut_cam.global_position + Vector3(0.0, -FALL_DEPTH, 0.0), fall_dur)
		fall_tw.tween_property(_cut_cam, "fov", 66.0, fall_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		fall_tw.tween_property(_cut_cam, "rotation_degrees:z", 14.0, fall_dur)

	# 5. Garis angin + grade abu
	_create_wind_overlay(scene_root)
	var ash := _create_ash_overlay(scene_root)
	_ash_rect = ash
	var env := scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and env.environment:
		var grade := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		grade.tween_property(env.environment, "adjustment_saturation", 0.05, 1.60).set_delay(0.25)
		grade.tween_property(env.environment, "adjustment_contrast", 1.18, 1.60).set_delay(0.25)
		grade.tween_property(env.environment, "adjustment_brightness", 0.72, 1.60).set_delay(0.25)
	if ash:
		var ash_tw := create_tween()
		ash_tw.tween_property(ash, "color:a", 1.0, 1.55).set_delay(0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# 6. Musik ingatan naik, nyambung ke credits (play_bgm tidak restart)
	if am:
		am.stop_ambience(0.6)
		am.play_bgm(am.BGM_REMEMBERED, 2.2, -10.5)

	await fall_tw.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return

	get_tree().call_deferred("change_scene_to_file", ENDING_CREDITS_SCENE_PATH)


func _peek_through_eyelids(scene_root: Node) -> void:
	var layer := scene_root.find_child("ConsciousnessLayer", true, false)
	if layer == null:
		return
	var top := layer.get_node_or_null("TopEyelid") as ColorRect
	var bot := layer.get_node_or_null("BottomEyelid") as ColorRect
	if top == null or bot == null:
		return
	var slit := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slit.tween_property(top, "anchor_bottom", 0.36, 0.50)
	slit.tween_property(bot, "anchor_top", 0.44, 0.50)
	var open_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	open_tw.tween_property(top, "anchor_bottom", 0.05, 1.10).set_delay(0.45)
	open_tw.tween_property(bot, "anchor_top", 0.95, 1.10).set_delay(0.45)


func _create_wind_overlay(scene_root: Node) -> void:
	var layer := CanvasLayer.new()
	layer.name = "EndingFallOverlay"
	layer.layer = 70
	scene_root.add_child(layer)
	var streaks := WIND_STREAKS_SCRIPT.new() as Control
	if streaks == null:
		return
	streaks.name = "EndingWindStreaks"
	streaks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(streaks)
	streaks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	streaks.set("streak_speed", 1500.0)
	streaks.set("streak_spawn_rate", 26.0)
	streaks.set("streak_color", Color(0.86, 0.87, 0.90, 0.30))
	streaks.set("streak_area_min_x", 0.0)
	streaks.set("streak_area_width", 4000.0)


func _create_ash_overlay(scene_root: Node) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.name = "EndingAshLayer"
	layer.layer = 95
	scene_root.add_child(layer)
	var rect := ColorRect.new()
	rect.name = "EndingAshRect"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(ASH_COLOR.r, ASH_COLOR.g, ASH_COLOR.b, 0.0)
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


func _get_player_animation_player(char_player: CharacterBody3D) -> AnimationPlayer:
	if char_player == null:
		return null
	if "anim_player" in char_player and char_player.get("anim_player") is AnimationPlayer:
		return char_player.get("anim_player") as AnimationPlayer
	if char_player.has_node("char no light/AnimationPlayer"):
		return char_player.get_node("char no light/AnimationPlayer") as AnimationPlayer
	return char_player.find_child("AnimationPlayer", true, false) as AnimationPlayer


func _play_anim(anim_player: AnimationPlayer, anim_name: String, blend: float, spd: float) -> void:
	if anim_player == null:
		return
	anim_player.speed_scale = spd
	if anim_player.has_animation(anim_name):
		anim_player.play(anim_name, blend)
	elif anim_player.has_animation(anim_name.to_lower()):
		anim_player.play(anim_name.to_lower(), blend)


## Called by DoorPortal Fase 3 so wall panels slide open in sync with cinematic camera & PortalLightGate.
func animate_wall_split(dur: float = -1.0) -> void:
	var use_dur := split_duration if dur <= 0.0 else dur
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_sfx_3d(am.SFX_DOOR_SLIDING_HEAVY, global_position, 2.0, 35.0)
		am.play_sfx_3d(am.SFX_DOOR_SLAM, global_position, 2.0, 35.0)
	else:
		Chapter3PuzzleManager.play_tone(self, 62.0, 42.0, 1.35, 3.2, -1.0, 0.55, global_position)

	var scene_root := get_tree().current_scene if get_tree() else null
	var rig := scene_root.find_child("CameraRig", true, false) if scene_root else null
	if rig and rig.has_method("trigger_dimension_shake"):
		rig.call("trigger_dimension_shake", 1.15, 0.28)

	_spawn_split_dust()

	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _left_mesh:
		_tween.tween_property(_left_mesh, "position:z", _left_mesh_closed.z - split_offset_z, use_dur)
	if _left_col:
		_tween.tween_property(_left_col, "position:z", _left_col_closed.z - split_offset_z, use_dur)
	if _right_mesh:
		_tween.tween_property(_right_mesh, "position:z", _right_mesh_closed.z + split_offset_z, use_dur)
	if _right_col:
		_tween.tween_property(_right_col, "position:z", _right_col_closed.z + split_offset_z, use_dur)

	var spot := _portal.get_node_or_null("BlindingPortalSpot") as SpotLight3D if _portal else null
	if spot:
		spot.visible = true
		_tween.tween_property(spot, "light_energy", 12.0, use_dur)
	if _portal:
		var light_gate := _portal.find_child("PortalLightGate", true, false)
		if light_gate:
			var core_quad := light_gate.get_node_or_null("CoreGlowQuad") as Node3D
			if core_quad:
				core_quad.visible = false


func _spawn_split_dust() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root == null:
		return
	var dust := GPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.65
	dust.amount = 28
	dust.lifetime = 1.25
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(-1.0, 0.35, 0.0)
	pm.spread = 55.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, -1.5, 0.0)
	dust.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.028
	sm.height = 0.056
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.72, 0.68, 0.32)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	dust.draw_pass_1 = sm
	scene_root.add_child(dust)
	dust.global_position = Vector3(45.95, 0.45, 4.11)
	dust.emitting = true
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		if is_instance_valid(dust):
			dust.queue_free()
	)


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
		var light_gate := _portal.find_child("PortalLightGate", true, false)
		if light_gate and light_gate.has_method("set_light_state_instant"):
			light_gate.call("set_light_state_instant", false)
	set_beacon_active(false)


func restore_split() -> void:
	is_split = true
	if _left_mesh:
		_left_mesh.position.z = _left_mesh_closed.z - split_offset_z
	if _left_col:
		_left_col.position.z = _left_col_closed.z - split_offset_z
	if _right_mesh:
		_right_mesh.position.z = _right_mesh_closed.z + split_offset_z
	if _right_col:
		_right_col.position.z = _right_col_closed.z + split_offset_z
	if _portal:
		_portal.set("is_locked", false)
