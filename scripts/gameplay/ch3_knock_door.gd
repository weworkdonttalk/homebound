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
var _is_trap_cutscene: bool = false
var _last_carried_key: String = ""

var _player_knock_times: Array[float] = []
var _listen_timeout: float = 0.0
var _pattern_serial: int = 0

var _hint_layer: CanvasLayer = null
var _hint_panel: PanelContainer = null
var _hint_title_lbl: Label = null
var _hint_sub_lbl: Label = null
var _hint_pips: Array[Panel] = []
var _feedback_msg: String = ""
var _feedback_timer: float = 0.0
var _door_orbs: Array[StandardMaterial3D] = []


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
	_build_3d_door_orbs()
	_build_rhythm_hud()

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


func _build_3d_door_orbs() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var offsets := [Vector3(0.32, 0.35, -0.35), Vector3(0.32, 0.35, 0.12), Vector3(0.32, 0.35, 0.36)]
	for i in range(3):
		var mi := MeshInstance3D.new()
		mi.name = "EchoOrb_%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.055
		sm.height = 0.11
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.32, 0.45, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.42, 0.80, 1.0)
		mat.emission_energy_multiplier = 0.25
		sm.material = mat
		mi.mesh = sm
		add_child(mi)
		mi.global_position = _center + offsets[i]
		_door_orbs.append(mat)


func _pulse_orb(idx: int, is_echo: bool) -> void:
	if idx < 0 or idx >= _door_orbs.size():
		return
	var mat := _door_orbs[idx]
	var col := Color(0.42, 0.85, 1.0) if is_echo else Color(1.0, 0.84, 0.35)
	mat.emission = col
	mat.emission_energy_multiplier = 5.5
	var tw := create_tween()
	tw.tween_property(mat, "emission_energy_multiplier", 0.25, 0.35)

	if idx < _hint_pips.size() and is_instance_valid(_hint_pips[idx]):
		var pip := _hint_pips[idx]
		var sb := pip.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.bg_color = col
			sb.border_color = Color.WHITE
		pip.scale = Vector2(1.26, 1.26)
		var ptw := create_tween()
		ptw.tween_property(pip, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK)


func _build_rhythm_hud() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var title_font := load("res://fonts/AmaticSC-Bold.ttf") as Font
	var body_font := load("res://fonts/SpecialElite-Regular.ttf") as Font

	_hint_layer = CanvasLayer.new()
	_hint_layer.name = "EchoKnockHintLayer"
	_hint_layer.layer = 28
	add_child(_hint_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 28.0
	center.offset_bottom = 240.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_layer.add_child(center)

	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.016, 0.028, 0.90)
	style.border_color = Color(0.631373, 0.172549, 0.172549, 0.78)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(2)
	style.content_margin_left = 38.0
	style.content_margin_top = 18.0
	style.content_margin_right = 38.0
	style.content_margin_bottom = 18.0
	_hint_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_hint_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	_hint_panel.add_child(vbox)

	_hint_title_lbl = Label.new()
	_hint_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_title_lbl.text = "TEKA-TEKI GEMA PINTU"
	if title_font:
		_hint_title_lbl.add_theme_font_override("font", title_font)
	_hint_title_lbl.add_theme_font_size_override("font_size", 42)
	_hint_title_lbl.add_theme_color_override("font_color", Color("e8e2d4"))
	vbox.add_child(_hint_title_lbl)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(56.0, 2.0)
	rule.color = Color(0.631373, 0.172549, 0.172549, 0.85)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(rule)
	vbox.add_child(rule_wrap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)

	for i in range(3):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(48, 48)
		pip.pivot_offset = Vector2(24, 24)
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color(0.08, 0.09, 0.12, 0.96)
		ps.border_color = Color(0.631373, 0.172549, 0.172549, 0.80)
		ps.set_border_width_all(2)
		ps.set_corner_radius_all(24)
		pip.add_theme_stylebox_override("panel", ps)
		var num := Label.new()
		num.text = str(i + 1)
		num.set_anchors_preset(Control.PRESET_FULL_RECT)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if body_font:
			num.add_theme_font_override("font", body_font)
		num.add_theme_font_size_override("font_size", 22)
		num.add_theme_color_override("font_color", Color("e8e2d4"))
		pip.add_child(num)
		row.add_child(pip)
		_hint_pips.append(pip)
		if i == 0:
			var gap_lbl := Label.new()
			gap_lbl.text = "  ··· (Jeda) ···  "
			if body_font:
				gap_lbl.add_theme_font_override("font", body_font)
			gap_lbl.add_theme_font_size_override("font_size", 20)
			gap_lbl.add_theme_color_override("font_color", Color("c4b9a3"))
			row.add_child(gap_lbl)
		elif i == 1:
			var quick_lbl := Label.new()
			quick_lbl.text = "→ (Cepat)"
			if body_font:
				quick_lbl.add_theme_font_override("font", body_font)
			quick_lbl.add_theme_font_size_override("font_size", 20)
			quick_lbl.add_theme_color_override("font_color", Color(0.92, 0.72, 0.38))
			row.add_child(quick_lbl)

	_hint_sub_lbl = Label.new()
	_hint_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if body_font:
		_hint_sub_lbl.add_theme_font_override("font", body_font)
	_hint_sub_lbl.add_theme_font_size_override("font_size", 20)
	_hint_sub_lbl.add_theme_color_override("font_color", Color("e8e2d4", 0.92))
	vbox.add_child(_hint_sub_lbl)


func _reset_hud_pips() -> void:
	for pip in _hint_pips:
		if is_instance_valid(pip):
			var sb := pip.get_theme_stylebox("panel") as StyleBoxFlat
			if sb:
				sb.bg_color = Color(0.08, 0.09, 0.12, 0.96)
				sb.border_color = Color(0.631373, 0.172549, 0.172549, 0.80)
			pip.scale = Vector2.ONE


func _on_dimension_shifted(in_memory: bool) -> void:
	_in_memory = in_memory
	_refresh_hint_text()


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			_feedback_msg = ""
			_refresh_hint_text()
	if is_open or _is_trap_cutscene or state == KnockState.UNLOCKED:
		_set_hint(false)
		return
	var cur_key: String = _manager.active_carried_key if _manager else ""
	if cur_key != _last_carried_key:
		_last_carried_key = cur_key
		if _hint_active:
			_refresh_hint_text()
	if state == KnockState.LISTENING:
		_listen_timeout -= delta
		if _listen_timeout <= 0.0 and not _player_knock_times.is_empty():
			_player_knock_times.clear()
			_reset_hud_pips()
			state = KnockState.IDLE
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
	if _hint_panel:
		_hint_panel.visible = _hint_active and not is_open and state != KnockState.UNLOCKED
	if _hint_sub_lbl:
		if not _feedback_msg.is_empty():
			_hint_sub_lbl.text = _feedback_msg
			_hint_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42))
		else:
			_hint_sub_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
			match state:
				KnockState.IDLE:
					_hint_sub_lbl.text = "Tekan [E] untuk mendengar contoh ketukan gema (Gunakan [T] agar gema lebih jelas)" if _in_memory else "Tekan [E] untuk mendengar gema -> Tirukan: [1] ... jeda ... [2]-[3] cepat"
				KnockState.PLAYING_PATTERN:
					_hint_sub_lbl.text = "Perhatikan lampu ketukan:  [1]  ...  jeda  ...  [2] [3]!"
				KnockState.LISTENING:
					match _player_knock_times.size():
						0:
							_hint_sub_lbl.text = "Giliranmu! Tekan [E] untuk Ketukan ke-1 sekarang"
						1:
							_hint_sub_lbl.text = "Bagus! Tunggu JEDA ~0.7 detik, lalu tekan [E] 2x cepat"
						2:
							_hint_sub_lbl.text = "Tekan [E] ke-3 SEKARANG (cepat)!"
	if _player == null or not is_instance_valid(_player) or not _player.has_method("set_custom_interact_hint"):
		return
	if not _hint_active or is_open:
		_player.call("set_custom_interact_hint", self, "")
		return
	var has_any_key: bool = _manager != null and not _manager.active_carried_key.is_empty()
	var msg := ""
	match state:
		KnockState.IDLE:
			msg = "[E] Dengarkan Gema Pintu" if not _in_memory else "[E] Dengarkan Gema Pintu (atau [T] Perjelas)"
			if has_any_key:
				msg += "   |   [F] Buka Pakai Kunci"
		KnockState.PLAYING_PATTERN:
			msg = "Dengarkan & lihat irama: [1] ... [2]-[3]"
		KnockState.LISTENING:
			msg = "[E] Balas Ketukan (%d/3) — [1] ... Jeda ... [2]-[3]" % _player_knock_times.size()
			if has_any_key:
				msg += "   |   [F] Buka Pakai Kunci"
	_player.call("set_custom_interact_hint", self, msg)


func try_priority_interact() -> bool:
	if is_open or _is_trap_cutscene or not _hint_active:
		return false
	_handle_interact()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if is_open or _is_trap_cutscene or not _hint_active or state == KnockState.UNLOCKED:
		return
	var key_open_pressed := event.is_action_pressed("tarik")
	if not key_open_pressed and event is InputEventKey and event.pressed and not event.echo:
		key_open_pressed = (event as InputEventKey).physical_keycode == KEY_F
	if key_open_pressed and _manager != null and not _manager.active_carried_key.is_empty():
		_trigger_key_trap_sequence()
		get_viewport().set_input_as_handled()
		return
	if Chapter2PuzzleManager.is_interact_pressed(event):
		_handle_interact()
		get_viewport().set_input_as_handled()


func _trigger_key_trap_sequence() -> void:
	if is_open or _is_trap_cutscene or _manager == null:
		return
	_is_trap_cutscene = true
	_pattern_serial += 1
	_set_hint(false)
	_manager.consume_active_key()

	if _player:
		Chapter2PuzzleManager.set_player_cutscene_lock(_player, true)
	var scene_root := get_tree().current_scene if get_tree() else null
	var rig := scene_root.find_child("CameraRig", true, false) as Node3D if scene_root else null
	if rig and "_is_focusing" in rig:
		rig.set("_is_focusing", true)
	if rig and "is_cutscene_override" in rig:
		rig.set("is_cutscene_override", true)

	var preview_cam: Camera3D = null
	if DisplayServer.get_name() != "headless":
		var front_dir := (_player.global_position - _center) if _player else global_transform.basis.z
		front_dir.y = 0.0
		front_dir = front_dir.normalized() if front_dir.length_squared() > 0.01 else Vector3.BACK
		preview_cam = Camera3D.new()
		preview_cam.name = "KnockDoorTrapPreviewCam"
		preview_cam.fov = 46.0
		add_child(preview_cam)
		preview_cam.global_position = _center + front_dir * 2.6 + Vector3(0.0, 0.35, 0.0)
		preview_cam.look_at(_center + Vector3(0.0, 0.15, 0.0), Vector3.UP)
		preview_cam.current = true

	unlock_and_open()
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_sfx_3d(am.SFX_DOOR_CREAK_OPEN, _center, 1.0, 20.0)

	await get_tree().create_timer(0.55).timeout
	if is_instance_valid(preview_cam):
		preview_cam.queue_free()

	if is_inside_tree() and _manager:
		await _manager.trigger_trap_door_jumpscare_and_reset(self, name)
	_is_trap_cutscene = false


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
	_feedback_msg = ""
	_reset_hud_pips()
	_pattern_serial += 1
	var my_serial := _pattern_serial
	_refresh_hint_text()

	# Pattern: Tok (0.0s) ... Tok (0.70s) - Tok (1.02s)
	_emit_door_knock(true, 0)
	await get_tree().create_timer(0.70).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return
	_emit_door_knock(true, 1)
	await get_tree().create_timer(0.32).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return
	_emit_door_knock(true, 2)
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree() or my_serial != _pattern_serial or state != KnockState.PLAYING_PATTERN:
		return

	_reset_hud_pips()
	state = KnockState.LISTENING
	_listen_timeout = 5.5
	_refresh_hint_text()


func _emit_door_knock(is_echo: bool, orb_idx: int = -1) -> void:
	if orb_idx >= 0:
		_pulse_orb(orb_idx, is_echo)
	var vol := -4.0 if (not is_echo or not _in_memory) else -11.0
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		var p: AudioStreamPlayer3D = am.play_sfx_3d(am.SFX_DOOR_KNOCK, _center, vol, 25.0, 0.05)
		if p and is_echo:
			p.pitch_scale = 0.88 if _in_memory else 0.76
	else:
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
	var idx := _player_knock_times.size()
	_player_knock_times.append(now)
	_listen_timeout = 4.5
	_emit_door_knock(false, idx)
	_refresh_hint_text()

	if _player_knock_times.size() < 3:
		return

	var gap1 := _player_knock_times[1] - _player_knock_times[0]
	var gap2 := _player_knock_times[2] - _player_knock_times[1]
	# Valid rhythm: first pause clearly longer than quick second knock (generous window)
	if gap1 >= 0.38 and gap1 <= 1.85 and gap2 >= 0.08 and gap2 <= 0.75 and gap1 > gap2 * 1.15:
		_feedback_msg = ""
		_solve_puzzle()
	else:
		if gap1 < 0.38:
			_feedback_msg = "Terlalu cepat! Beri JEDA sejenak setelah ketukan ke-1."
		elif gap2 > 0.75 or gap1 <= gap2 * 1.15:
			_feedback_msg = "Ketukan 2 & 3 kurang cepat! Pola: [1] ... jeda ... [2]-[3] cepat."
		else:
			_feedback_msg = "Terlalu lama! Coba tekan [E] untuk dengarkan ulang."
		_feedback_timer = 2.6
		_player_knock_times.clear()
		_reset_hud_pips()
		var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
		if am:
			am.play_sfx(am.SFX_SHIFT_FAIL, -4.0)
		else:
			Chapter3PuzzleManager.play_tone(self, 92.0, 64.0, 0.32, 9.0, -4.0, 0.45, _center)
		state = KnockState.IDLE
		_refresh_hint_text()


func _solve_puzzle() -> void:
	state = KnockState.UNLOCKED
	_set_hint(false)
	if _manager:
		_manager.mark_knock_puzzle_completed()
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_sfx(am.SFX_UI_UNLOCK, -2.0)
	Chapter3PuzzleManager.play_ch3_door_cutscene(self, self, _center, _player, 0.85, 0.85)


func unlock_and_open() -> void:
	if is_open:
		return
	is_open = true
	state = KnockState.UNLOCKED
	_set_hint(false)
	if _col:
		_col.set_deferred("disabled", true)
	if not unlocks_nav_link_path.is_empty():
		var link := get_node_or_null(unlocks_nav_link_path) as NavigationLink3D
		if link:
			link.enabled = true

	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.play_door_open(_center)
	else:
		Chapter3PuzzleManager.play_tone(self, 440.0, 290.0, 0.38, 7.5, -5.0, 0.15, _center)
	if _hinge:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_hinge, "rotation_degrees:y", _base_y + open_angle_degrees, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func reset_door() -> void:
	_pattern_serial += 1
	_is_trap_cutscene = false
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
