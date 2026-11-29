@tool
extends RigidBody3D
class_name PushableToyBlock

## PushableToyBlock / ToyBoxItem — Balok Mainan Puzzle ABCD (Chapter 1)
## Menggunakan sistem CarrySystem yang identik dengan Teddy Bear (pickup & carrying),
## mendukung Shifting Memory Hint ([T]), dan auto-snapping ke 3 slot tujuan puzzle.

@export var block_id: String = "A":
	set(val):
		block_id = val.to_upper()
		if is_inside_tree():
			_setup_block_badge()
var is_locked_in_slot: bool = false
var hint_mesh: MeshInstance3D = null
var _badge_label: Label3D = null
var _visual_scale: Vector3 = Vector3.ONE
var _scale_normalized: bool = false


func _enter_tree() -> void:
	# Jolt only accepts uniform body scale. Move a non-uniform instance scale
	# onto the visual children and bake it into the collision shape.
	if Engine.is_editor_hint() or _scale_normalized:
		return
	_normalize_physics_scale()


func _ready() -> void:
	# Samakan 100% dengan grup dan konfigurasi fisik TeddyBearPickup
	add_to_group("pickup")
	add_to_group("carryable")
	add_to_group("puzzle_block")

	# Pastikan grup tarik/pushable lama dilepas
	if is_in_group("tarik"):
		remove_from_group("tarik")
	if is_in_group("pushable"):
		remove_from_group("pushable")

	# Physics Layer 3 (Item = 4), Mask 1 (Environment = 1), Bobot ringan 1.0kg
	collision_layer = 4
	collision_mask = 1
	mass = 1.0
	freeze = false

	_setup_visual()
	_setup_hint_mesh()
	_setup_block_badge()
	_connect_world_dimension()


func _normalize_physics_scale() -> void:
	var scale := transform.basis.get_scale()
	if scale.is_equal_approx(Vector3.ONE):
		_visual_scale = Vector3.ONE
		_scale_normalized = true
		return

	_visual_scale = scale
	var rot := transform.basis.orthonormalized()
	var sm := Basis.from_scale(scale)

	# Keep the visual size: apply the old body scale to every visual child.
	for child in get_children():
		if child is CollisionShape3D:
			continue
		var visual := child as Node3D
		if visual:
			visual.transform = Transform3D(sm * visual.transform.basis, sm * visual.transform.origin)

	# The body itself becomes rotation-only so Jolt accepts it.
	transform.basis = rot

	# Bake the scale into the collision shapes, using the same uniform
	# average Jolt applies when it encounters a non-uniform body scale.
	var u := (scale.x + scale.y + scale.z) / 3.0
	for child in get_children():
		if child is CollisionShape3D:
			var col := child as CollisionShape3D
			col.transform.origin = col.transform.origin * u
			if col.shape:
				col.shape = _scaled_shape(col.shape, u)

	_scale_normalized = true


func _scaled_shape(shape: Shape3D, u: float) -> Shape3D:
	var dup := shape.duplicate() as Shape3D
	if dup is BoxShape3D:
		var box := dup as BoxShape3D
		box.size *= u
	elif dup is SphereShape3D:
		var sphere := dup as SphereShape3D
		sphere.radius *= u
	elif dup is CylinderShape3D:
		var cylinder := dup as CylinderShape3D
		cylinder.radius *= u
		cylinder.height *= u
	elif dup is CapsuleShape3D:
		var capsule := dup as CapsuleShape3D
		capsule.radius *= u
		capsule.height *= u
	elif dup is ConvexPolygonShape3D:
		var convex := dup as ConvexPolygonShape3D
		var points := convex.points
		for i in points.size():
			points[i] *= u
		convex.points = points
	return dup


func _setup_block_badge() -> void:
	_badge_label = get_node_or_null("BlockBadgeLabel") as Label3D
	if _badge_label == null:
		_badge_label = Label3D.new()
		_badge_label.name = "BlockBadgeLabel"
		add_child(_badge_label)

	_badge_label.position = Vector3(0.0, 0.95, 0.0) * _visual_scale
	_badge_label.scale = _visual_scale
	_badge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge_label.text = "[ %s ]" % block_id
	var font_res := load("res://fonts/AmaticSC-Bold.ttf") as Font
	if font_res:
		_badge_label.font = font_res
	_badge_label.font_size = 70
	_badge_label.outline_size = 12
	_badge_label.outline_modulate = Color(0.012, 0.016, 0.028, 0.96)
	_badge_label.no_depth_test = false

	match block_id:
		"A":
			_badge_label.modulate = Color("ddb27a")
		"B":
			_badge_label.modulate = Color("e8e2d4")
		"C":
			_badge_label.modulate = Color("d8746a")
		_:
			_badge_label.modulate = Color("e8e2d4")


func _setup_visual() -> void:
	if has_node("abc_toy_model"):
		return

	var glb_res = load("res://assets/environment/props/toys/abc_toy_1_biji.glb")
	if glb_res:
		var model = glb_res.instantiate()
		model.name = "abc_toy_model"
		var model_xform := Transform3D(
			Vector3(0.1, 0.0, 0.0),
			Vector3(0.0, 0.09, 0.0),
			Vector3(0.0, 0.0, 0.13),
			Vector3(1.02874, 0.00269, -0.31422)
		)
		if _visual_scale != Vector3.ONE:
			var sm := Basis.from_scale(_visual_scale)
			model_xform = Transform3D(sm * model_xform.basis, sm * model_xform.origin)
		model.transform = model_xform
		add_child(model)

		for mi in model.find_children("*", "MeshInstance3D", true):
			var mesh_inst: MeshInstance3D = mi as MeshInstance3D
			if mesh_inst and mesh_inst.mesh:
				for s in range(mesh_inst.mesh.get_surface_count()):
					var mat = mesh_inst.mesh.surface_get_material(s)
					if mat is StandardMaterial3D:
						var sm: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
						sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
						sm.emission_enabled = false
						sm.roughness = maxf(sm.roughness, 0.85)
						sm.metallic = 0.0
						var c: Color = sm.albedo_color
						if (c.r + c.g + c.b) > 2.0:
							sm.albedo_color = Color(c.r * 0.75, c.g * 0.75, c.b * 0.75, c.a)
						mesh_inst.set_surface_override_material(s, sm)


func _setup_hint_mesh() -> void:
	hint_mesh = get_node_or_null("BlockHiddenHint") as MeshInstance3D
	if hint_mesh == null:
		hint_mesh = MeshInstance3D.new()
		hint_mesh.name = "BlockHiddenHint"
		hint_mesh.position = Vector3(0.00234, 0.3344, 0.03454) * _visual_scale
		hint_mesh.scale = _visual_scale
		add_child(hint_mesh)

	var bm := BoxMesh.new()
	bm.size = Vector3(0.76, 0.67, 0.94)
	hint_mesh.mesh = bm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.6, 0.9)
	mat.emission_energy_multiplier = 1.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hint_mesh.material_override = mat
	hint_mesh.visible = false


func _connect_world_dimension() -> void:
	if Engine.is_editor_hint():
		return

	var wm = get_tree().root.find_child("WorldManager", true, false)
	if wm == null:
		wm = get_tree().root.find_child("main", true, false)
	if wm and wm.has_signal("dimension_shifted"):
		if not wm.is_connected("dimension_shifted", Callable(self, "_on_dimension_shifted")):
			wm.connect("dimension_shifted", Callable(self, "_on_dimension_shifted"))
		if "in_memory" in wm:
			_on_dimension_shifted(wm.in_memory)


func _on_dimension_shifted(is_in_memory: bool) -> void:
	if hint_mesh == null:
		return
	if is_locked_in_slot:
		hint_mesh.visible = false
		return
	# Sesuai aturan: Dunia Terlupakan (in_memory == false) menampilkan ghost silhouette hint
	hint_mesh.visible = not is_in_memory


func lock_into_slot(target_pos: Vector3) -> void:
	is_locked_in_slot = true
	if hint_mesh:
		hint_mesh.visible = false

	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1

	var tw := create_tween()
	tw.tween_property(self, "global_position", target_pos, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
