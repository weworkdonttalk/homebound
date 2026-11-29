class_name FloatingKey
extends Node3D

## Chapter 3 floating key: orbits player's shoulder at small Genshin-like scale,
## max 1 carried key with 0.35s swap tween.

enum KeyState { HIDDEN_LOCKED, AT_HOME, SWAPPING_HOME, CARRIED, CUTSCENE, CONSUMED }

@export var key_id: String = ""
@export var key_label: String = "Kunci"
@export var key_purpose: String = ""
@export_enum("Always", "Remembered", "Forgotten") var home_dimension: String = "Always"
@export var interact_range: float = 2.6
@export var float_scale_multiplier: float = 0.55
@export var glow_color: Color = Color(0.95, 0.80, 0.44)
@export var base_light_energy: float = 0.85
@export var follow_lerp_speed: float = 11.0
@export var start_hidden_until_revealed: bool = false

var state: KeyState = KeyState.AT_HOME
var _home_transform: Transform3D = Transform3D.IDENTITY
var _home_scale: Vector3 = Vector3.ONE
var _player: CharacterBody3D = null
var _manager: Chapter3PuzzleManager = null
var _world_manager: Node = null
var _is_in_memory: bool = true
var _glow_light: OmniLight3D = null
var _pickup_zone: Area3D = null
var _player_in_zone: bool = false
var _hint_active: bool = false
var _shift_hint_active: bool = false
var _time_acc: float = 0.0
var _swap_tween: Tween = null


func _ready() -> void:
	_home_transform = global_transform
	_home_scale = scale
	_strip_physics_colliders(self)
	_setup_nodes()

	_resolve_world_manager()
	_player = Chapter2PuzzleManager.find_player(self)

	if _manager == null and get_tree():
		if get_tree().current_scene:
			_manager = get_tree().current_scene.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
		if _manager == null:
			_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager:
		_manager.register_key(key_id, self)

	if start_hidden_until_revealed:
		_set_hidden_locked()
	else:
		_apply_dimension_visibility()


func _resolve_world_manager() -> void:
	var cur := get_parent()
	while cur:
		if cur.has_signal("dimension_shifted"):
			_world_manager = cur
			break
		cur = cur.get_parent()
	if _world_manager == null and get_tree() and get_tree().current_scene:
		var root := get_tree().current_scene
		if root.has_signal("dimension_shifted"):
			_world_manager = root
	if _world_manager:
		if not _world_manager.is_connected("dimension_shifted", _on_dimension_shifted):
			_world_manager.connect("dimension_shifted", _on_dimension_shifted)
		if "in_memory" in _world_manager:
			_is_in_memory = bool(_world_manager.get("in_memory"))


func _on_dimension_shifted(in_mem: bool) -> void:
	_is_in_memory = in_mem
	_apply_dimension_visibility()


func _is_active_in_dimension() -> bool:
	match home_dimension:
		"Remembered":
			return _is_in_memory
		"Forgotten":
			return not _is_in_memory
		_:
			return true


func _apply_dimension_visibility() -> void:
	if state == KeyState.HIDDEN_LOCKED or state == KeyState.CONSUMED:
		visible = false
		if _glow_light:
			_glow_light.light_energy = 0.0
		return
	if state == KeyState.CARRIED or state == KeyState.CUTSCENE:
		return
	var dim_ok := _is_active_in_dimension()
	visible = dim_ok
	if _glow_light:
		_glow_light.light_energy = base_light_energy if dim_ok else 0.0
	if not dim_ok:
		_set_hint(false)


func _strip_physics_colliders(node: Node) -> void:
	for child in node.get_children():
		if child is StaticBody3D or child is RigidBody3D or child is CollisionShape3D:
			if child.get_parent() != _pickup_zone:
				child.queue_free()
				continue
		_strip_physics_colliders(child)


func _setup_nodes() -> void:
	_pickup_zone = get_node_or_null("KeyPickupZone") as Area3D
	if _pickup_zone == null:
		_pickup_zone = Area3D.new()
		_pickup_zone.name = "KeyPickupZone"
		add_child(_pickup_zone)
	_pickup_zone.collision_layer = 0
	_pickup_zone.collision_mask = 2
	_pickup_zone.monitoring = true
	_pickup_zone.monitorable = false

	var col := _pickup_zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var sphere := SphereShape3D.new()
		var ws := global_transform.basis.get_scale()
		var avg := maxf((absf(ws.x) + absf(ws.y) + absf(ws.z)) / 3.0, 0.0005)
		sphere.radius = interact_range / avg
		col.shape = sphere
		_pickup_zone.add_child(col)

	if not _pickup_zone.body_entered.is_connected(_on_body_entered):
		_pickup_zone.body_entered.connect(_on_body_entered)
	if not _pickup_zone.body_exited.is_connected(_on_body_exited):
		_pickup_zone.body_exited.connect(_on_body_exited)

	_glow_light = get_node_or_null("KeyGlowLight") as OmniLight3D
	if _glow_light == null:
		_glow_light = OmniLight3D.new()
		_glow_light.name = "KeyGlowLight"
		_glow_light.light_color = glow_color
		_glow_light.omni_range = 3.2
		_glow_light.shadow_enabled = false
		_glow_light.position = Vector3(0.0, 0.2, 0.0)
		add_child(_glow_light)
	_glow_light.light_energy = base_light_energy


func _set_hidden_locked() -> void:
	state = KeyState.HIDDEN_LOCKED
	visible = false
	_player_in_zone = false
	_set_hint(false)
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", false)
	if _glow_light:
		_glow_light.light_energy = 0.0


func reveal_key(world_pos: Variant = null) -> void:
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	if world_pos is Vector3:
		_home_transform.origin = world_pos as Vector3
	global_transform = _home_transform
	scale = _home_scale * 0.1
	visible = true
	state = KeyState.AT_HOME
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", true)
	if _glow_light:
		_glow_light.light_energy = base_light_energy * 1.35
	var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "scale", _home_scale, 0.45)


func _on_body_entered(body: Node) -> void:
	if body == _player or body.name == "Player":
		_player_in_zone = true


func _on_body_exited(body: Node) -> void:
	if body == _player or body.name == "Player":
		_player_in_zone = false
		_set_hint(false)


func _process(delta: float) -> void:
	_time_acc += delta
	if _player == null or not is_instance_valid(_player):
		_player = Chapter2PuzzleManager.find_player(self)

	match state:
		KeyState.HIDDEN_LOCKED:
			visible = false
		KeyState.AT_HOME:
			if _is_active_in_dimension():
				visible = true
				rotate_y(1.1 * delta)
				global_position = _home_transform.origin + Vector3(0.0, sin(_time_acc * 2.3) * 0.07, 0.0)
			else:
				visible = false
			_update_prompt_state()
		KeyState.CARRIED:
			_process_carried(delta)
		KeyState.CONSUMED:
			visible = false


func _update_prompt_state() -> void:
	if _player == null or Chapter2PuzzleManager.is_player_busy(_player):
		_set_hint(false)
		_set_shift_hint(false)
		return
	var in_wardrobe := "is_in_wardrobe" in _player and bool(_player.get("is_in_wardrobe"))
	if in_wardrobe:
		_set_hint(false)
		_set_shift_hint(false)
		return
	var flat_dist := Vector2(_player.global_position.x - _home_transform.origin.x, _player.global_position.z - _home_transform.origin.z).length()
	var vert_ok := absf(_player.global_position.y - _home_transform.origin.y) < 3.0
	if not _is_active_in_dimension():
		_set_hint(false)
		_set_shift_hint(false)
		return
	_set_shift_hint(false)
	_set_hint(_player_in_zone or (vert_ok and flat_dist <= interact_range))


func _set_shift_hint(active: bool) -> void:
	if _shift_hint_active == active:
		return
	_shift_hint_active = active
	if _player and _player.has_method("set_custom_interact_hint"):
		_player.call("set_custom_interact_hint", self, "")


func _set_hint(active: bool) -> void:
	if _hint_active == active:
		return
	_hint_active = active
	if active:
		_shift_hint_active = false
		if not is_in_group("ch3_priority_interact"):
			add_to_group("ch3_priority_interact")
	else:
		if is_in_group("ch3_priority_interact"):
			remove_from_group("ch3_priority_interact")
	if _player and _player.has_method("set_custom_interact_hint"):
		var purpose_suffix := (" — " + key_purpose) if not key_purpose.is_empty() else ""
		var label := ("[E] Ambil %s%s" % [key_label, purpose_suffix]) if active else ""
		_player.call("set_custom_interact_hint", self, label)


func try_priority_interact() -> bool:
	if state != KeyState.AT_HOME or not _hint_active or not _is_active_in_dimension():
		return false
	return try_collect()


func _unhandled_input(event: InputEvent) -> void:
	if state != KeyState.AT_HOME or not _hint_active or not _is_active_in_dimension():
		return
	if Chapter2PuzzleManager.is_interact_pressed(event):
		if try_collect():
			get_viewport().set_input_as_handled()


func try_collect() -> bool:
	if state != KeyState.AT_HOME or not _is_active_in_dimension():
		return false
	if _manager == null and get_tree():
		if get_tree().current_scene:
			_manager = get_tree().current_scene.find_child("Chapter3PuzzleManager", true, false) as Chapter3PuzzleManager
		if _manager == null:
			_manager = get_tree().get_first_node_in_group("chapter3_manager") as Chapter3PuzzleManager
	if _manager and not _manager.try_pickup_key(key_id, self):
		return false

	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	state = KeyState.CARRIED
	_set_hint(false)
	_set_shift_hint(false)
	scale = _home_scale * float_scale_multiplier
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_key_pickup()
	else:
		Chapter3PuzzleManager.play_tone(self, 740.0, 1110.0, 0.22, 11.0, -7.0)
	return true


func _process_carried(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var in_wardrobe := "is_in_wardrobe" in _player and bool(_player.get("is_in_wardrobe"))
	if in_wardrobe:
		visible = false
		if _glow_light:
			_glow_light.light_energy = 0.0
		return
	visible = true
	if _glow_light:
		_glow_light.light_energy = lerpf(_glow_light.light_energy, base_light_energy * 0.65, clampf(8.0 * delta, 0.0, 1.0))

	var anchor := _player.get_node_or_null("RelicFloatAnchor") as Marker3D
	var target_pos := anchor.global_position if anchor else (_player.global_position + Vector3(0.32, 0.72, -0.30))
	if "sedang_jongkok" in _player and bool(_player.get("sedang_jongkok")):
		target_pos.y -= 0.20
	target_pos.y += sin(_time_acc * 3.1) * 0.045

	if global_position.distance_squared_to(target_pos) > 100.0:
		global_position = target_pos
	else:
		global_position = global_position.lerp(target_pos, clampf(follow_lerp_speed * delta, 0.0, 1.0))
	rotate_y(2.1 * delta)


func return_to_home(immediate: bool = false) -> void:
	if state == KeyState.CONSUMED or state == KeyState.HIDDEN_LOCKED:
		return
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	visible = true
	_player_in_zone = false
	_set_hint(false)
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", true)

	if immediate:
		global_transform = _home_transform
		scale = _home_scale
		state = KeyState.AT_HOME
		_apply_dimension_visibility()
		return

	state = KeyState.SWAPPING_HOME
	_swap_tween = create_tween().set_parallel(true)
	_swap_tween.tween_property(self, "global_transform", _home_transform, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_property(self, "scale", _home_scale, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swap_tween.chain().tween_callback(func() -> void:
		state = KeyState.AT_HOME
		_apply_dimension_visibility()
	)


func reset_to_home_full() -> void:
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	_player_in_zone = false
	_set_hint(false)
	_set_shift_hint(false)
	global_transform = _home_transform
	scale = _home_scale
	if start_hidden_until_revealed:
		_set_hidden_locked()
	else:
		state = KeyState.AT_HOME
		_apply_dimension_visibility()
		if _pickup_zone:
			_pickup_zone.set_deferred("monitoring", true)


func detach_for_cutscene() -> void:
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	state = KeyState.CUTSCENE
	visible = true
	_set_hint(false)
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", false)
	if _glow_light:
		_glow_light.light_energy = 0.0


func consume_key() -> void:
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	state = KeyState.CONSUMED
	visible = false
	_set_hint(false)
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", false)
	if _glow_light:
		_glow_light.light_energy = 0.0


func restore_consumed() -> void:
	consume_key()


func restore_carried() -> void:
	if _swap_tween and _swap_tween.is_valid():
		_swap_tween.kill()
	state = KeyState.CARRIED
	visible = true
	scale = _home_scale * float_scale_multiplier
	if _pickup_zone:
		_pickup_zone.set_deferred("monitoring", false)
