class_name Chapter3PuzzleManager
extends Node

## Orchestrates Chapter 3 ("Rumah Seribu Pintu") puzzle state, single-key inventory,
## full trap-door reset, Main Key monster reveal cutscene, and autosave state.

signal initial_door_unlocked
signal knock_puzzle_completed
signal trap_door_triggered(door_id: String)
signal full_chapter_reset
signal main_key_revealed
signal main_key_obtained
signal falling_doors_triggered
signal chase_started
signal exit_wall_split_started
signal chapter_completed
signal carried_key_changed(new_key_id: String, old_key_id: String)

@export var initial_spawn_pos: Vector3 = Vector3(14.5, 0.065, 4.5)

var active_carried_key: String = ""
var active_key_node: Node = null
var initial_door_open: bool = false
var knock_puzzle_solved: bool = false
var main_key_revealed_flag: bool = false
var main_key_picked: bool = false
var falling_doors_done: bool = false
var chase_active: bool = false
var exit_wall_split_done: bool = false
var chapter_done: bool = false

var _keys_by_id: Dictionary = {}
var _key_home_paths: Dictionary = {}
var _consumed_keys: Dictionary = {}
var _doors: Array[Node] = []
var _knock_doors: Array[Node] = []
var _falling_sequences: Array[Node] = []
var _exit_gates: Array[Node] = []
var _is_restoring: bool = false
var _is_trap_resetting: bool = false


func _enter_tree() -> void:
	add_to_group("chapter3_manager")


func _ready() -> void:
	call_deferred("_prepare_dormant_monster")


func _prepare_dormant_monster() -> void:
	if chase_active:
		return
	var eraser := _find_eraser()
	if eraser == null:
		return
	if "dormant_until_activated" in eraser:
		eraser.set("dormant_until_activated", true)
	eraser.visible = false
	eraser.set_physics_process(false)
	var col := eraser.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)
	var hb := eraser.get_node_or_null("HitboxArea") as Area3D
	if hb:
		hb.set_deferred("monitoring", false)


const KEY_DEFAULTS: Dictionary = {
	"key_start": {"label": "Kunci Pembatas L1", "purpose": "Buka Pintu Koridor L1", "dim": "Always"},
	"key_l2_locker": {"label": "Kunci Gerbang L3", "purpose": "Buka Pintu Pertama Lantai 3", "dim": "Forgotten"},
	"key_left_trap": {"label": "Kunci Sofa L1", "purpose": "Untuk Pintu Kiri Aula L1", "dim": "Remembered"},
	"key_right_trap": {"label": "Kunci Resepsionis", "purpose": "Untuk Pintu Kanan Aula L1", "dim": "Forgotten"},
	"key_middle_real": {"label": "Kunci Lantai 3", "purpose": "Buka Pintu Tengah (Ruang Main Key)", "dim": "Always"},
	"key_main_exit": {"label": "Main Key", "purpose": "Belah Tembok Keluar Ujung Timur L1", "dim": "Always"},
}


func register_key(key_id: String, key_node: Node) -> void:
	if key_id.is_empty() or key_node == null:
		return
	_keys_by_id[key_id] = key_node
	_key_home_paths[key_id] = str(key_node.get_path())
	if KEY_DEFAULTS.has(key_id):
		var cfg: Dictionary = KEY_DEFAULTS[key_id]
		if "key_label" in key_node and (String(key_node.get("key_label")).is_empty() or String(key_node.get("key_label")) == "Kunci"):
			key_node.set("key_label", cfg["label"])
		if "key_purpose" in key_node and String(key_node.get("key_purpose")).is_empty():
			key_node.set("key_purpose", cfg["purpose"])
		if "home_dimension" in key_node and String(key_node.get("home_dimension")) == "Always":
			key_node.set("home_dimension", cfg["dim"])
		if key_node.has_method("_apply_dimension_visibility"):
			key_node.call("_apply_dimension_visibility")


func register_door(door_node: Node) -> void:
	if door_node != null and not _doors.has(door_node):
		_doors.append(door_node)


func register_knock_door(door_node: Node) -> void:
	if door_node != null and not _knock_doors.has(door_node):
		_knock_doors.append(door_node)


func register_falling_sequence(seq_node: Node) -> void:
	if seq_node != null and not _falling_sequences.has(seq_node):
		_falling_sequences.append(seq_node)


func register_exit_gate(gate_node: Node) -> void:
	if gate_node != null and not _exit_gates.has(gate_node):
		_exit_gates.append(gate_node)


func get_key_node(key_id: String) -> Node:
	var k: Variant = _keys_by_id.get(key_id, null)
	if is_instance_valid(k):
		return k as Node
	return null


func try_pickup_key(key_id: String, key_node: Node) -> bool:
	if key_id.is_empty() or key_node == null or _is_trap_resetting:
		return false
	if _consumed_keys.get(key_id, false):
		return false
	if active_key_node == key_node:
		return false

	var old_id: String = active_carried_key
	var old_node: Node = active_key_node
	if old_node != null and is_instance_valid(old_node) and old_node != key_node:
		if old_node.has_method("return_to_home"):
			old_node.call("return_to_home", false)

	active_carried_key = key_id
	active_key_node = key_node
	carried_key_changed.emit(active_carried_key, old_id)

	if key_id == "key_middle_real":
		call_deferred("_trigger_l3_monster_spawn_cutscene")
	elif key_id == "key_main_exit":
		mark_main_key_obtained()
		call_deferred("_activate_exit_beacon_and_ensure_chase")

	return true


func has_key(key_id: String) -> bool:
	return active_carried_key == key_id


func consume_active_key(hide_key_visual: bool = true) -> String:
	var used_id: String = active_carried_key
	if used_id.is_empty():
		return ""
	_consumed_keys[used_id] = true
	if is_instance_valid(active_key_node):
		if hide_key_visual and active_key_node.has_method("consume_key"):
			active_key_node.call("consume_key")
		elif not hide_key_visual and active_key_node.has_method("detach_for_cutscene"):
			active_key_node.call("detach_for_cutscene")
	active_carried_key = ""
	active_key_node = null
	carried_key_changed.emit("", used_id)
	return used_id


func return_active_key_to_home(immediate: bool = false) -> void:
	var old_id: String = active_carried_key
	if is_instance_valid(active_key_node) and active_key_node.has_method("return_to_home"):
		active_key_node.call("return_to_home", immediate)
	active_carried_key = ""
	active_key_node = null
	if not old_id.is_empty():
		carried_key_changed.emit("", old_id)


func reveal_main_key(world_pos: Variant = null) -> void:
	main_key_revealed_flag = true
	var main_k := get_key_node("key_main_exit")
	if main_k and main_k.has_method("reveal_key"):
		main_k.call("reveal_key", world_pos)
	main_key_revealed.emit()


func mark_initial_door_unlocked() -> void:
	if initial_door_open:
		return
	initial_door_open = true
	initial_door_unlocked.emit()


func mark_knock_puzzle_completed() -> void:
	if knock_puzzle_solved:
		return
	knock_puzzle_solved = true
	knock_puzzle_completed.emit()


func mark_trap_door_triggered(door_id: String) -> void:
	trap_door_triggered.emit(door_id)


func mark_main_key_obtained() -> void:
	if main_key_picked:
		return
	main_key_picked = true
	main_key_obtained.emit()


func mark_falling_doors_triggered() -> void:
	if falling_doors_done:
		return
	falling_doors_done = true
	falling_doors_triggered.emit()


func mark_chase_started() -> void:
	if chase_active:
		return
	chase_active = true
	chase_started.emit()


func mark_exit_wall_split() -> void:
	if exit_wall_split_done:
		return
	exit_wall_split_done = true
	exit_wall_split_started.emit()


func mark_chapter_completed() -> void:
	if chapter_done:
		return
	chapter_done = true
	chapter_completed.emit()


func trigger_trap_door_jumpscare_and_reset(door_node: Node3D, door_id: String = "") -> void:
	if _is_trap_resetting:
		return
	_is_trap_resetting = true
	mark_trap_door_triggered(door_id if not door_id.is_empty() else (door_node.name if door_node else "trap_door"))

	var scene_root := get_tree().current_scene if get_tree() else null
	var player := Chapter2PuzzleManager.find_player(self)
	var eraser := _find_eraser()

	if DisplayServer.get_name() == "headless" or eraser == null or not eraser.has_method("trigger_trap_jumpscare"):
		_perform_full_chapter_reset(player)
		_is_trap_resetting = false
		return

	# Posisikan monster sesaat di ambang pintu jebakan menghadap player (aman di ruang terbuka)
	if door_node and player:
		var door_pos: Vector3 = door_node.call("_current_center") if door_node.has_method("_current_center") else door_node.global_position
		var to_player := player.global_position - door_pos
		to_player.y = 0.0
		var dir := to_player.normalized() if to_player.length_squared() > 0.001 else Vector3.BACK
		var floor_y := maxf(player.global_position.y, 0.065)
		eraser.global_position = Vector3(door_pos.x, floor_y, door_pos.z) + dir * 1.15
		eraser.rotation.y = atan2(dir.x, dir.z)
		if to_player.length() < 2.4:
			player.global_position = Vector3(door_pos.x, floor_y, door_pos.z) + dir * 2.5

	if "dormant_until_activated" in eraser:
		eraser.set("dormant_until_activated", false)
	var atree := eraser.get_node_or_null("AnimationTree") as AnimationTree
	if atree:
		atree.active = true
	eraser.visible = true
	eraser.set_physics_process(true)
	var col := eraser.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)

	await eraser.call("trigger_trap_jumpscare", player, func() -> void:
		_perform_full_chapter_reset(player)
	)
	if not is_inside_tree():
		return
	_prepare_dormant_monster()
	_is_trap_resetting = false


func _perform_full_chapter_reset(player: CharacterBody3D) -> void:
	# 1. Reset status progres manajer dari awal ("bener-bener dari awal")
	active_carried_key = ""
	active_key_node = null
	_consumed_keys.clear()
	initial_door_open = false
	knock_puzzle_solved = false
	main_key_revealed_flag = false
	main_key_picked = false
	falling_doors_done = false
	chase_active = false
	exit_wall_split_done = false

	# 2. Kembalikan seluruh kunci ke titik asal (dan sembunyikan MainKey sampai Pintu Tengah terbuka lagi)
	for k_id in _keys_by_id:
		var kn: Node = get_key_node(String(k_id))
		if kn and kn.has_method("reset_to_home_full"):
			kn.call("reset_to_home_full")
		elif kn and kn.has_method("return_to_home"):
			kn.call("return_to_home", true)

	# 3. Kunci & tutup kembali seluruh pintu (door2, 3 trial doors, L2 locker door, Echo Knock door)
	for d in _doors:
		if is_instance_valid(d):
			if d.has_method("reset_door"):
				d.call("reset_door")
			elif d.has_method("restore_open"):
				d.call("restore_open", false)

	for kd in _knock_doors:
		if is_instance_valid(kd) and kd.has_method("reset_door"):
			kd.call("reset_door")

	for seq in _falling_sequences:
		if is_instance_valid(seq) and seq.has_method("reset_sequence"):
			seq.call("reset_sequence")

	for eg in _exit_gates:
		if is_instance_valid(eg) and eg.has_method("reset_gate"):
			eg.call("reset_gate")

	# 4. Kembalikan player ke posisi awal Chapter 3 & snap kamera
	if player and is_instance_valid(player):
		if player.has_method("force_exit_hiding"):
			player.call("force_exit_hiding")
		player.velocity = Vector3.ZERO
		player.global_position = initial_spawn_pos
		var vis := player.get("visual_node") as Node3D
		if vis:
			vis.global_position = initial_spawn_pos
		if player.has_method("update_interact_hint"):
			player.call("update_interact_hint")

	var scene_root := get_tree().current_scene if get_tree() else null
	var rig := scene_root.find_child("CameraRig", true, false) if scene_root else null
	if rig and rig.has_method("snap_to_room"):
		rig.call("snap_to_room", initial_spawn_pos)

	carried_key_changed.emit("", "")
	_prepare_dormant_monster()
	full_chapter_reset.emit()


func _activate_exit_beacon_and_ensure_chase() -> void:
	for eg in _exit_gates:
		if is_instance_valid(eg) and eg.has_method("set_beacon_active"):
			eg.call("set_beacon_active", true)
	if not chase_active and not _is_restoring:
		_trigger_l3_monster_spawn_cutscene()


func _trigger_l3_monster_spawn_cutscene() -> void:
	if chase_active or _is_restoring:
		return
	var scene_root := get_tree().current_scene if get_tree() else null
	var player := Chapter2PuzzleManager.find_player(self)
	var eraser := _find_eraser()

	if eraser == null:
		mark_chase_started()
		return

	# Spawn monster dari salah satu pintu Lantai 3 (EraserSpawnMarker di dekat door5 L3)
	var spawn_pos := Vector3(15.46, 7.68, 3.90)
	var spawn_marker := scene_root.find_child("EraserSpawnMarker", true, false) as Marker3D if scene_root else null
	if spawn_marker:
		spawn_pos = spawn_marker.global_position
	var l3_door := scene_root.get_node_or_null("Map_Static/lantai 3/door5") as Node3D if scene_root else null
	if l3_door:
		var hinge := l3_door.find_child("DoorHinge", true, false) as Node3D
		if hinge:
			var tw := create_tween()
			tw.tween_property(hinge, "rotation_degrees:y", hinge.rotation_degrees.y + 95.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	eraser.global_position = spawn_pos
	if "dormant_until_activated" in eraser:
		eraser.set("dormant_until_activated", false)
	eraser.visible = true
	eraser.set_physics_process(true)
	var col := eraser.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", false)
	var hb := eraser.get_node_or_null("HitboxArea") as Area3D
	if hb:
		hb.set_deferred("monitoring", true)

	mark_chase_started()

	var reveal_cutscene := scene_root.find_child("MonsterRevealCutscene", true, false) if scene_root else null
	if reveal_cutscene and reveal_cutscene.has_method("trigger_reveal") and player:
		reveal_cutscene.set("has_triggered", false)
		reveal_cutscene.call("trigger_reveal", player)
	elif eraser.has_method("exit_cutscene_mode"):
		eraser.call("exit_cutscene_mode", true)


func _find_eraser() -> Node3D:
	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		var e := scene_root.find_child("TheEraser", true, false) as Node3D
		if e:
			return e
	return null


func get_save_state() -> Dictionary:
	return {
		"active_carried_key": active_carried_key,
		"consumed_keys": _consumed_keys.duplicate(),
		"initial_door_open": initial_door_open,
		"knock_puzzle_solved": knock_puzzle_solved,
		"main_key_revealed": main_key_revealed_flag,
		"main_key_picked": main_key_picked,
		"falling_doors_done": falling_doors_done,
		"chase_active": chase_active,
		"exit_wall_split_done": exit_wall_split_done,
		"chapter_done": chapter_done,
	}


func restore_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	_is_restoring = true
	active_carried_key = String(data.get("active_carried_key", ""))
	var saved_consumed: Variant = data.get("consumed_keys", {})
	if saved_consumed is Dictionary:
		_consumed_keys = (saved_consumed as Dictionary).duplicate()
	initial_door_open = bool(data.get("initial_door_open", false))
	knock_puzzle_solved = bool(data.get("knock_puzzle_solved", false))
	main_key_revealed_flag = bool(data.get("main_key_revealed", false))
	main_key_picked = bool(data.get("main_key_picked", false))
	falling_doors_done = bool(data.get("falling_doors_done", false))
	chase_active = bool(data.get("chase_active", false))
	exit_wall_split_done = bool(data.get("exit_wall_split_done", false))
	chapter_done = bool(data.get("chapter_done", false))

	for k_id in _keys_by_id:
		var kn: Node = get_key_node(String(k_id))
		if kn == null:
			continue
		if _consumed_keys.get(k_id, false):
			if kn.has_method("restore_consumed"):
				kn.call("restore_consumed")
		elif String(k_id) == active_carried_key:
			active_key_node = kn
			if kn.has_method("restore_carried"):
				kn.call("restore_carried")
		elif String(k_id) == "key_main_exit":
			if main_key_revealed_flag and kn.has_method("reveal_key"):
				kn.call("reveal_key", null)
			elif kn.has_method("reset_to_home_full"):
				kn.call("reset_to_home_full")
		else:
			if kn.has_method("return_to_home"):
				kn.call("return_to_home", true)

	for d in _doors:
		if is_instance_valid(d) and "required_key_id" in d:
			var req := String(d.get("required_key_id"))
			if not req.is_empty() and _consumed_keys.get(req, false) and d.has_method("restore_open"):
				d.call("restore_open", true)

	for kd in _knock_doors:
		if is_instance_valid(kd) and kd.has_method("restore_open"):
			kd.call("restore_open", knock_puzzle_solved)

	for seq in _falling_sequences:
		if is_instance_valid(seq) and falling_doors_done and seq.has_method("restore_fallen"):
			seq.call("restore_fallen")

	for eg in _exit_gates:
		if is_instance_valid(eg):
			if exit_wall_split_done and eg.has_method("restore_split"):
				eg.call("restore_split")
			elif main_key_picked and eg.has_method("set_beacon_active"):
				eg.call("set_beacon_active", true)

	if chase_active:
		var eraser := _find_eraser()
		if eraser:
			if "dormant_until_activated" in eraser:
				eraser.set("dormant_until_activated", false)
			eraser.visible = true
			eraser.set_physics_process(true)
			var col := eraser.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if col:
				col.set_deferred("disabled", false)
			var hb := eraser.get_node_or_null("HitboxArea") as Area3D
			if hb:
				hb.set_deferred("monitoring", true)
			if eraser.has_method("exit_cutscene_mode"):
				eraser.call("exit_cutscene_mode", true)

	_is_restoring = false


## Shared door rig builder for non-destructive door.glb hierarchies in Chapter 3.
static func setup_door_rig(door_node: Node3D) -> Dictionary:
	var result := {"hinge": null, "collider": null, "center": Vector3.ZERO, "base_y": 0.0}
	if door_node == null:
		return result

	var leaf: MeshInstance3D = null
	var max_faces := -1
	for child in door_node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi and mi.mesh:
			var faces: int = mi.mesh.get_faces().size()
			if faces > max_faces:
				max_faces = faces
				leaf = mi

	var hinge := door_node.find_child("DoorHinge", true, false) as Node3D
	var col_shape := door_node.find_child("DoorLeafCol", true, false) as CollisionShape3D

	if leaf:
		var aabb: AABB = leaf.get_aabb()
		var leaf_scale: Vector3 = leaf.global_transform.basis.get_scale().abs()
		var door_basis: Basis = door_node.global_transform.basis.orthonormalized()
		var center: Vector3 = leaf.to_global(aabb.get_center())
		result["center"] = center

		if col_shape == null:
			var body := StaticBody3D.new()
			body.name = "DoorLeafBody"
			body.collision_layer = 1
			body.collision_mask = 0
			door_node.add_child(body)
			body.global_transform = Transform3D(door_basis, center)
			col_shape = CollisionShape3D.new()
			col_shape.name = "DoorLeafCol"
			var box := BoxShape3D.new()
			box.size = Vector3(
				maxf(aabb.size.x * leaf_scale.x, 0.30),
				maxf(aabb.size.y * leaf_scale.y, 1.0),
				maxf(aabb.size.z * leaf_scale.z, 0.28)
			)
			col_shape.shape = box
			body.add_child(col_shape)

		if hinge == null:
			var hinge_local_x := aabb.position.x
			var handle_probe := door_node.find_child("Maneta_1", true, false) as MeshInstance3D
			if handle_probe == null:
				var m1 := door_node.find_child("Maneta_1", true, false)
				if m1:
					for sub in m1.find_children("*", "MeshInstance3D", true, false):
						handle_probe = sub as MeshInstance3D
						break
			if handle_probe and leaf.to_local(handle_probe.to_global(handle_probe.get_aabb().get_center())).x < aabb.get_center().x:
				hinge_local_x = aabb.end.x
			var hinge_pos := leaf.to_global(Vector3(hinge_local_x, aabb.position.y, aabb.get_center().z))
			hinge = Node3D.new()
			hinge.name = "DoorHinge"
			door_node.add_child(hinge)
			hinge.global_transform = Transform3D(door_basis, hinge_pos)
			leaf.reparent(hinge, true)
			for handle_name in ["Maneta_1", "Maneta_2", "Parte_Pomo", "Marco_Pomo"]:
				var hn := door_node.find_child(handle_name, true, false) as Node3D
				if hn and hn != leaf and hn.get_parent() != hinge:
					hn.reparent(hinge, true)

		result["base_y"] = hinge.rotation_degrees.y
	else:
		result["center"] = door_node.global_position + Vector3(0.0, 1.4, 0.0)

	result["hinge"] = hinge
	result["collider"] = col_shape
	return result


## Shared cinematic camera cutscene when opening any Chapter 3 door.
static func play_ch3_door_cutscene(
	host: Node,
	door: Node3D,
	door_center: Vector3,
	player: CharacterBody3D,
	open_dur: float = 0.85,
	hold_after_open: float = 0.95,
	on_after_open: Callable = Callable()
) -> void:
	if host == null or door == null or not host.is_inside_tree():
		return
	var front_dir := Vector3.BACK
	if player and is_instance_valid(player):
		front_dir = player.global_position - door_center
		front_dir.y = 0.0
	if front_dir.length_squared() < 0.01:
		front_dir = door.global_transform.basis.z
		front_dir.y = 0.0
	if front_dir.length_squared() < 0.01:
		front_dir = Vector3.BACK
	front_dir = front_dir.normalized()

	var side_dir := Vector3(-front_dir.z, 0.0, front_dir.x)
	var look_target := door_center + Vector3(0.0, 0.15, 0.0)
	var cam_start := door_center + front_dir * 3.0 + side_dir * 0.75 + Vector3(0.0, 0.55, 0.0)
	var cam_end := door_center + front_dir * 2.35 - side_dir * 0.30 + Vector3(0.0, 0.42, 0.0)

	await Chapter2PuzzleManager.play_door_open_cutscene(
		host,
		door,
		cam_start,
		cam_end,
		look_target,
		0.12,
		open_dur,
		hold_after_open,
		Callable(),
		on_after_open
	)


## Shared procedural 16-bit WAV audio emitter (no external asset files required).
static func play_tone(host: Node, freq_a: float, freq_b: float, dur: float, decay: float, volume_db: float, noise_mix: float = 0.0, world_pos: Variant = null) -> void:
	if host == null or not host.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var sr := 22050
	var frames := maxi(int(sr * dur), 1)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(frames):
		var t := float(i) / float(sr)
		var env := exp(-t * decay)
		var tone := sin(TAU * freq_a * t) * 0.65 + sin(TAU * freq_b * t) * 0.35
		var sig := tone * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		var sample := int(clampf(sig * env * 0.45, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data

	if world_pos is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = wav
		p3.volume_db = volume_db
		p3.max_distance = 22.0
		host.add_child(p3)
		p3.global_position = world_pos as Vector3
		p3.finished.connect(func() -> void:
			if is_instance_valid(p3):
				p3.queue_free()
		)
		p3.play()
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = wav
		p2.volume_db = volume_db
		host.add_child(p2)
		p2.finished.connect(func() -> void:
			if is_instance_valid(p2):
				p2.queue_free()
		)
		p2.play()
