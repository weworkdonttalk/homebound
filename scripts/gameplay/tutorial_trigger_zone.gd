extends Area3D
class_name TutorialTriggerZone

## Trigger area satu kali untuk memunculkan hint tutorial di TutorialHintHUD.

@export var hint_text: String = ""
@export var dismiss_action: String = ""
@export var duration: float = 5.0
@export var one_shot: bool = true

var _triggered: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # Layer Player
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	_check_initial_overlap()


func _check_initial_overlap() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _triggered or not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if _is_player(body):
			_trigger()
			return


func _on_body_entered(body: Node3D) -> void:
	if _triggered and one_shot:
		return
	if _is_player(body):
		_trigger()


func _trigger() -> void:
	if one_shot:
		_triggered = true
	var hud := get_tree().get_first_node_in_group("tutorial_hint_hud")
	if hud and hud.has_method("show_hint"):
		hud.call("show_hint", hint_text, dismiss_action, duration)


func _is_player(node: Node) -> bool:
	return node != null and (node.name == "Player" or node.is_in_group("player"))
