class_name Ch3FallingDoorsSequence
extends Area3D

## Drops the 7 Floor 3 doors sequentially from above ("jedem-jedem") with
## building-wide camera shake, impact dust, and bass thuds when entering L3.

@export var door_paths: Array[NodePath] = []
@export var drop_height_offset: float = 9.5
@export var drop_duration: float = 0.20
@export var interval_seconds: float = 0.26
@export var shake_duration: float = 0.28
@export var shake_intensity: float = 0.36

var has_triggered: bool = false

var _doors: Array[Node3D] = []
var _rest_positions: Array[Vector3] = []
var _door_colliders: Array[Array] = []
var _manager: Chapter3PuzzleManager = null
var _sequence_serial: int = 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		_manager = scene_root.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
	if _manager == null and get_tree():
		_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager:
		_manager.register_falling_sequence(self)

	_resolve_doors()
	_prepare_hidden_above()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _resolve_doors() -> void:
	_doors.clear()
	_rest_positions.clear()
	_door_colliders.clear()

	for np in door_paths:
		var d := get_node_or_null(np) as Node3D
		if d:
			_register_door_entry(d)

	if _doors.is_empty() and get_tree() and get_tree().current_scene:
		var l3 := get_tree().current_scene.find_child("lantai 3", true, false)
		if l3:
			for dname in ["door8", "door7", "door5", "door4", "door3", "door2", "door"]:
				var d := l3.get_node_or_null(dname) as Node3D
				if d:
					_register_door_entry(d)


func _register_door_entry(d: Node3D) -> void:
	_doors.append(d)
	_rest_positions.append(d.global_position)
	var rig := Chapter3PuzzleManager.setup_door_rig(d)
	var cols: Array = []
	var c := rig.get("collider") as CollisionShape3D
	if c:
		cols.append(c)
	for sub in d.find_children("*", "CollisionShape3D", true, false):
		if not cols.has(sub):
			cols.append(sub)
	_door_colliders.append(cols)


func _prepare_hidden_above() -> void:
	has_triggered = false
	set_deferred("monitoring", true)
	for i in range(_doors.size()):
		var d := _doors[i]
		if not is_instance_valid(d):
			continue
		d.visible = false
		d.global_position = _rest_positions[i] + Vector3(0.0, drop_height_offset, 0.0)
		for c in _door_colliders[i]:
			if is_instance_valid(c):
				(c as CollisionShape3D).set_deferred("disabled", true)


func _on_body_entered(body: Node3D) -> void:
	if has_triggered:
		return
	if body is CharacterBody3D and (body.name == "Player" or body.is_in_group("player")):
		trigger_sequence()


func trigger_sequence() -> void:
	if has_triggered:
		return
	has_triggered = true
	set_deferred("monitoring", false)
	_sequence_serial += 1
	var my_serial := _sequence_serial

	if _manager:
		_manager.mark_falling_doors_triggered()

	for i in range(_doors.size()):
		if not is_inside_tree() or my_serial != _sequence_serial:
			return
		var d := _doors[i]
		if is_instance_valid(d):
			_drop_single_door(i, d, _rest_positions[i])
		await get_tree().create_timer(interval_seconds).timeout


func _drop_single_door(idx: int, d: Node3D, rest_pos: Vector3) -> void:
	d.visible = true
	d.global_position = rest_pos + Vector3(0.0, drop_height_offset, 0.0)
	var tw := create_tween()
	tw.tween_property(d, "global_position", rest_pos, drop_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(d, "global_position", rest_pos + Vector3(0.0, 0.14, 0.0), 0.05).set_trans(Tween.TRANS_SINE)
	tw.tween_property(d, "global_position", rest_pos, 0.06).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if not is_inside_tree():
			return
		for c in _door_colliders[idx]:
			if is_instance_valid(c):
				(c as CollisionShape3D).set_deferred("disabled", false)
		_emit_impact_feedback(rest_pos)
	)


func _emit_impact_feedback(impact_pos: Vector3) -> void:
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_sfx_3d(am.SFX_DOOR_SLAM, impact_pos, 3.0, 35.0)
		am.play_sfx_3d(am.SFX_KAYU_HIT, impact_pos, 2.0, 30.0)
	else:
		Chapter3PuzzleManager.play_tone(self, 54.0, 38.0, 0.36, 9.5, -2.0, 0.45, impact_pos)
	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root == null:
		return
	var rig := scene_root.find_child("CameraRig", true, false)
	if rig and rig.has_method("trigger_dimension_shake"):
		rig.call("trigger_dimension_shake", shake_duration, shake_intensity)

	if DisplayServer.get_name() == "headless":
		return
	var dust := GPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 16
	dust.lifetime = 0.55
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.5, 0.0)
	pm.spread = 160.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.8
	pm.gravity = Vector3(0.0, -2.5, 0.0)
	dust.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.62, 0.58, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	dust.draw_pass_1 = sm
	scene_root.add_child(dust)
	dust.global_position = impact_pos + Vector3(0.0, -1.2, 0.0)
	dust.emitting = true
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_instance_valid(dust):
			dust.queue_free()
	)


func reset_sequence() -> void:
	_sequence_serial += 1
	_prepare_hidden_above()


func restore_fallen() -> void:
	_sequence_serial += 1
	has_triggered = true
	set_deferred("monitoring", false)
	for i in range(_doors.size()):
		var d := _doors[i]
		if is_instance_valid(d):
			d.visible = true
			d.global_position = _rest_positions[i]
			for c in _door_colliders[i]:
				if is_instance_valid(c):
					(c as CollisionShape3D).set_deferred("disabled", false)
