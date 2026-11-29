extends CanvasLayer
class_name TutorialHintHUD

## HUD tutorial di bagian bawah tengah layar memakai style PanelContainer MainMenu._create_debug_hud().

const FONT_MAIN: Font = preload("res://fonts/SpecialElite-Regular.ttf")

var _panel: PanelContainer = null
var _label: Label = null
var _tween: Tween = null
var _dismiss_actions: PackedStringArray = PackedStringArray()
var _active: bool = false
var _timer: float = 0.0


func _ready() -> void:
	add_to_group("tutorial_hint_hud")
	layer = 28

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var center := CenterContainer.new()
	center.anchor_left = 0.0
	center.anchor_right = 1.0
	center.anchor_top = 0.835
	center.anchor_bottom = 0.915
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "TutorialHintPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.016, 0.028, 0.88)
	style.border_color = Color(0.631373, 0.172549, 0.172549, 0.68)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(2)
	style.content_margin_left = 28.0
	style.content_margin_top = 12.0
	style.content_margin_right = 28.0
	style.content_margin_bottom = 12.0
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	_label = Label.new()
	_label.name = "TutorialHintLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", FONT_MAIN)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color("e8e2d4", 0.95))
	_panel.add_child(_label)


func show_hint(text: String, dismiss_action: String = "", duration: float = 5.0) -> void:
	if _panel == null or _label == null or text.is_empty():
		return
	_label.text = text
	_dismiss_actions = dismiss_action.split(",", false) if not dismiss_action.is_empty() else PackedStringArray()
	_timer = duration
	_active = true

	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.35)


func _process(delta: float) -> void:
	if not _active:
		return
	for act in _dismiss_actions:
		if Input.is_action_just_pressed(act.strip_edges()):
			_hide_hint()
			return
	_timer -= delta
	if _timer <= 0.0:
		_hide_hint()


func _hide_hint() -> void:
	_active = false
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.45)
