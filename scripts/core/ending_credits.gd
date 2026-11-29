extends Control

## EndingCredits — Ash fade-in from Chapter 3 forest escape, displays the
## falling main-menu character descending from top to bottom while credits
## scroll smoothly upward, then returns to Main Menu.

const MAIN_MENU_SCENE_PATH := "res://main_menu.tscn"
const MAIN_MENU_PACKED: PackedScene = preload("res://main_menu.tscn")
const ZERO_GRAV_SCRIPT: Script = preload("res://zero_gravity_float.gd")

const TITLE_FONT: Font = preload("res://fonts/AmaticSC-Bold.ttf")
const SERIF_FONT: Font = preload("res://fonts/IMFellEnglishSC-Regular.ttf")
const BODY_FONT: Font = preload("res://fonts/SpecialElite-Regular.ttf")

const TITLE_COLOR := Color("e8e8e8")
const CRIMSON_COLOR := Color("a12c2c")
const ROLE_COLOR := Color("aeb1b5")
const NAME_COLOR := Color("f0f0f0")
const MUTED_COLOR := Color("888b90")

## Warna abu yang sama dengan grade jatuh di ending Chapter 3.
const INTRO_ASH_COLOR := Color(0.72, 0.70, 0.66)
const INTRO_ASH_FADE_SEC := 1.4

var _backdrop: Control = null
var _char_node: Node3D = null
var _env_node: Node3D = null
var _char_base_pos: Vector3 = Vector3.ZERO
var _char_base_rot: Vector3 = Vector3.ZERO
var _env_base_pos: Vector3 = Vector3.ZERO
var _env_base_rot: Vector3 = Vector3.ZERO

var _credits_clip: Control = null
var _credits_vbox: VBoxContainer = null
var _ash_overlay: ColorRect = null
var _skip_label: Label = null

var _elapsed: float = 0.0
var _scroll_duration: float = 25.0
var _scroll_start_y: float = 1080.0
var _scroll_end_y: float = -1200.0
var _credits_started: bool = false
var _returning: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_setup_falling_backdrop()
	_build_credits_overlay()
	_setup_ash_fade_in()
	_play_ending_music()

	resized.connect(_update_layout)
	call_deferred("_begin_sequence")


func _setup_falling_backdrop() -> void:
	_backdrop = MAIN_MENU_PACKED.instantiate() as Control
	if _backdrop == null:
		return
	var old_ui := _backdrop.get_node_or_null("MainMenuUI")
	if old_ui:
		_backdrop.remove_child(old_ui)
		old_ui.free()

	_backdrop.set_script(ZERO_GRAV_SCRIPT)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# Sync brightness setting with UIManager
	var b_val := 0.55
	if has_node("/root/UIManager"):
		b_val = float(get_node("/root/UIManager").get("brightness_value"))
	var adj := lerpf(0.65, 1.35, b_val)
	for env_path in ["MainEnvironment", "SubViewportContainer/SubViewport/WorldEnvironment"]:
		var we := _backdrop.get_node_or_null(env_path) as WorldEnvironment
		if we and we.environment:
			we.environment.adjustment_brightness = adj

	var cam := _backdrop.get_node_or_null("SubViewportContainer/Camera3D") as Camera3D
	if cam:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

	_backdrop.set("_is_dropping_out", true)
	_backdrop.set("streak_speed", 1550.0)
	_backdrop.set("streak_spawn_rate", 22.0)
	_backdrop.set("streak_area_width", 1920.0)
	_backdrop.set("streak_area_min_x", 20.0)

	_char_node = _backdrop.get_node_or_null("SubViewportContainer/Falling") as Node3D
	_env_node = _backdrop.get_node_or_null("SubViewportContainer/letter2") as Node3D
	if _char_node:
		_char_base_pos = _char_node.position
		_char_base_rot = _char_node.rotation_degrees
		_char_node.position = _char_base_pos + Vector3(0.0, 2.85, 0.0)
	if _env_node:
		_env_base_pos = _env_node.position
		_env_base_rot = _env_node.rotation_degrees
		_env_node.position = _env_base_pos + Vector3(0.0, 3.15, 0.0)


func _build_credits_overlay() -> void:
	# Subtle right-side gradient scrim for crisp credit readability without hiding the void
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.color = Color(0.03, 0.035, 0.045, 0.22)
	add_child(scrim)

	_credits_clip = Control.new()
	_credits_clip.name = "CreditsScrollClip"
	_credits_clip.clip_contents = true
	_credits_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_credits_clip)

	_credits_vbox = VBoxContainer.new()
	_credits_vbox.name = "CreditsVBox"
	_credits_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_credits_vbox.add_theme_constant_override("separation", 34)
	_credits_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_clip.add_child(_credits_vbox)

	# Game Header
	var header_box := VBoxContainer.new()
	header_box.alignment = BoxContainer.ALIGNMENT_CENTER
	header_box.add_theme_constant_override("separation", 6)
	_credits_vbox.add_child(header_box)

	var game_title := Label.new()
	game_title.text = "HOMEBOUND"
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.add_theme_font_override("font", TITLE_FONT)
	game_title.add_theme_font_size_override("font_size", 108)
	game_title.add_theme_color_override("font_color", TITLE_COLOR)
	header_box.add_child(game_title)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(90, 3)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sep.color = CRIMSON_COLOR
	header_box.add_child(sep)

	var subtitle := Label.new()
	subtitle.text = "CHAPTER III — RUMAH SERIBU PINTU"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font", SERIF_FONT)
	subtitle.add_theme_font_size_override("font_size", 24)
	subtitle.add_theme_color_override("font_color", ROLE_COLOR)
	header_box.add_child(subtitle)

	var credits_entries := [
		{"role": "UI DESIGN", "names": ["I Nyoman Aditya Dharmaputra"]},
		{"role": "3D ASSET", "names": ["I Ketut Sutha Negara"]},
		{"role": "GAME DESIGN", "names": ["Alif Javas Kayana"]},
		{"role": "PROGRAMMER", "names": ["Putu Semara Dananjaya", "Rangga Pradita"]},
	]
	for entry in credits_entries:
		var section := VBoxContainer.new()
		section.alignment = BoxContainer.ALIGNMENT_CENTER
		section.add_theme_constant_override("separation", 6)
		_credits_vbox.add_child(section)

		var role_lbl := Label.new()
		role_lbl.text = entry["role"]
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.add_theme_font_override("font", TITLE_FONT)
		role_lbl.add_theme_font_size_override("font_size", 42)
		role_lbl.add_theme_color_override("font_color", CRIMSON_COLOR.lightened(0.28))
		section.add_child(role_lbl)

		for person in entry["names"]:
			var name_lbl := Label.new()
			name_lbl.text = person
			name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_lbl.add_theme_font_override("font", BODY_FONT)
			name_lbl.add_theme_font_size_override("font_size", 28)
			name_lbl.add_theme_color_override("font_color", NAME_COLOR)
			section.add_child(name_lbl)

	# Outro closing message
	var finale_box := VBoxContainer.new()
	finale_box.alignment = BoxContainer.ALIGNMENT_CENTER
	finale_box.add_theme_constant_override("separation", 10)
	_credits_vbox.add_child(finale_box)

	var finale_sep := ColorRect.new()
	finale_sep.custom_minimum_size = Vector2(64, 2)
	finale_sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	finale_sep.color = CRIMSON_COLOR
	finale_box.add_child(finale_sep)

	var thanks_lbl := Label.new()
	thanks_lbl.text = "TERIMA KASIH SUDAH BERMAIN"
	thanks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thanks_lbl.add_theme_font_override("font", TITLE_FONT)
	thanks_lbl.add_theme_font_size_override("font_size", 58)
	thanks_lbl.add_theme_color_override("font_color", TITLE_COLOR)
	finale_box.add_child(thanks_lbl)

	var built_lbl := Label.new()
	built_lbl.text = "GODOT ENGINE 4"
	built_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	built_lbl.add_theme_font_override("font", BODY_FONT)
	built_lbl.add_theme_font_size_override("font_size", 18)
	built_lbl.add_theme_color_override("font_color", MUTED_COLOR)
	finale_box.add_child(built_lbl)

	# Bottom-right skip/return hint
	_skip_label = Label.new()
	_skip_label.text = "[ESC] / [SPASI] KEMBALI KE MENU"
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.add_theme_font_override("font", BODY_FONT)
	_skip_label.add_theme_font_size_override("font_size", 18)
	_skip_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88, 0.72))
	_skip_label.modulate.a = 0.0
	add_child(_skip_label)

	_update_layout()


func _setup_ash_fade_in() -> void:
	# Abu-abu, bukan putih: melanjutkan grade ash dari fase jatuh Chapter 3.
	_ash_overlay = ColorRect.new()
	_ash_overlay.name = "AshFadeOverlay"
	_ash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ash_overlay.color = INTRO_ASH_COLOR
	_ash_overlay.modulate.a = 1.0
	add_child(_ash_overlay)


func _play_ending_music() -> void:
	var am: AudioManagerClass = get_node_or_null("/root/AudioManager") as AudioManagerClass
	if am:
		am.stop_ambience(0.8)
		am.play_bgm(am.BGM_REMEMBERED, 2.2, -10.5)


func _update_layout() -> void:
	var vp_size := get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var width := vp_size.x
	var height := vp_size.y

	if _credits_clip:
		var panel_x := width * 0.44
		var panel_w := width * 0.50
		_credits_clip.position = Vector2(panel_x, 0.0)
		_credits_clip.size = Vector2(panel_w, height)
		if _credits_vbox:
			_credits_vbox.custom_minimum_size.x = panel_w
			_credits_vbox.size.x = panel_w

	if _skip_label:
		_skip_label.position = Vector2(width - 420.0, height - 48.0)
		_skip_label.size = Vector2(380.0, 32.0)


func _begin_sequence() -> void:
	_update_layout()
	await get_tree().process_frame
	if not is_inside_tree():
		return

	var height := get_viewport_rect().size.y
	if height <= 10.0:
		height = 1080.0
	var list_h := _credits_vbox.get_combined_minimum_size().y if _credits_vbox else 900.0
	_scroll_start_y = height + 40.0
	_scroll_end_y = -list_h - 60.0
	if _credits_vbox:
		_credits_vbox.position.y = _scroll_start_y

	# 1. White fade-in + falling character descending from top of screen
	var intro_tw := create_tween().set_parallel(true)
	if _ash_overlay:
		intro_tw.tween_property(_ash_overlay, "modulate:a", 0.0, INTRO_ASH_FADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _skip_label:
		intro_tw.tween_property(_skip_label, "modulate:a", 1.0, 0.9).set_delay(2.0)

	_credits_started = true


func _process(delta: float) -> void:
	if not _credits_started or _returning:
		return

	_elapsed += delta
	var t_norm := clampf(_elapsed / _scroll_duration, 0.0, 1.0)

	# Smoothly scroll credits from bottom to top
	if _credits_vbox:
		_credits_vbox.position.y = lerpf(_scroll_start_y, _scroll_end_y, t_norm)

	# Animate Main Menu character & envelope falling from above top down through frame
	# Phase 0..0.14: falls briskly in from top; Phase 0.14..0.88: graceful zero-gravity descent; Phase 0.88..1.0: drops out bottom
	var y_offset: float
	if t_norm < 0.14:
		var k := ease(t_norm / 0.14, 0.35)
		y_offset = lerpf(2.85, 0.28, k)
	elif t_norm < 0.88:
		var k := (t_norm - 0.14) / 0.74
		y_offset = lerpf(0.28, -0.45, k) + sin(_elapsed * 0.9) * 0.05
	else:
		var k := ease((t_norm - 0.88) / 0.12, 2.2)
		y_offset = lerpf(-0.45, -3.25, k)

	if _char_node:
		_char_node.position = _char_base_pos + Vector3(sin(_elapsed * 0.55) * 0.04, y_offset, 0.0)
		_char_node.rotation_degrees = _char_base_rot + Vector3(
			sin(_elapsed * 0.85) * 3.5,
			cos(_elapsed * 0.45) * 4.5,
			sin(_elapsed * 0.65) * 3.0
		)
	if _env_node:
		_env_node.position = _env_base_pos + Vector3(cos(_elapsed * 0.6) * 0.06, y_offset * 0.92 + 0.12, 0.0)
		_env_node.rotation_degrees = _env_base_rot + Vector3(
			cos(_elapsed * 1.1) * 7.0,
			sin(_elapsed * 0.7) * 9.0,
			sin(_elapsed * 1.3) * 6.0
		)

	if t_norm >= 1.0:
		_return_to_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _returning or _elapsed < 2.0:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		_return_to_main_menu()
		get_viewport().set_input_as_handled()


func _return_to_main_menu() -> void:
	if _returning:
		return
	_returning = true
	if has_node("/root/UIManager"):
		var ui_mgr := get_node("/root/UIManager")
		var fade_tw: Tween = ui_mgr.call("fade_to_black", 0.9)
		if fade_tw and fade_tw.is_valid():
			await fade_tw.finished
		ui_mgr.call("transition_to_scene", MAIN_MENU_SCENE_PATH)
	else:
		get_tree().call_deferred("change_scene_to_file", MAIN_MENU_SCENE_PATH)
