@tool
extends Node

## Helper SEMENTARA untuk setup scene Chapter 3 lewat Godot MCP (editor-time).
## Dipasang pada node "_Ch3Helper" lalu dipanggil via node_call_method.
## Aman dihapus setelah setup selesai (tidak dipakai saat gameplay).

func _root() -> Node:
	return get_tree().edited_scene_root


func _n(path: String) -> Node:
	return _root().get_node_or_null(path)


func add_to_group_persistent(paths: Array, group_name: String) -> Dictionary:
	var ok: Array = []
	var missing: Array = []
	for p in paths:
		var n := _n(String(p))
		if n == null:
			missing.append(p)
			continue
		n.add_to_group(StringName(group_name), true)
		ok.append(p)
	return {"added": ok.size(), "missing": missing}


func instance_scene(scene_path: String, parent_path: String, node_name: String, x: float, y: float, z: float, rx: float, ry: float, rz: float, s: float) -> Dictionary:
	var parent := _n(parent_path)
	if parent == null:
		return {"error": "parent tidak ditemukan: " + parent_path}
	var ps := load(scene_path) as PackedScene
	if ps == null:
		return {"error": "scene gagal di-load: " + scene_path}
	var inst := ps.instantiate() as Node3D
	inst.name = node_name
	parent.add_child(inst)
	inst.owner = _root()
	inst.position = Vector3(x, y, z)
	inst.rotation_degrees = Vector3(rx, ry, rz)
	inst.scale = Vector3(s, s, s)
	return {"path": str(_root().get_path_to(inst)), "name": str(inst.name)}


func duplicate_instance(src_path: String, parent_path: String, new_name: String, x: float, y: float, z: float, ry: float) -> Dictionary:
	var src := _n(src_path) as Node3D
	var parent := _n(parent_path)
	if src == null or parent == null:
		return {"error": "src/parent tidak ditemukan"}
	var inst: Node3D = null
	if src.scene_file_path != "":
		var ps := load(src.scene_file_path) as PackedScene
		if ps:
			inst = ps.instantiate() as Node3D
	if inst == null:
		inst = src.duplicate() as Node3D
	inst.name = new_name
	parent.add_child(inst)
	inst.owner = _root()
	inst.scale = src.scale
	inst.rotation_degrees = Vector3(0.0, ry, 0.0)
	inst.position = Vector3(x, y, z)
	return {"path": str(_root().get_path_to(inst)), "scene": src.scene_file_path}


func reparent_keep(node_path: String, new_parent_path: String, new_name: String) -> Dictionary:
	var n := _n(node_path)
	var p := _n(new_parent_path)
	if n == null or p == null:
		return {"error": "node/parent tidak ditemukan"}
	n.reparent(p, true)
	if new_name != "":
		n.name = new_name
	return {"path": str(_root().get_path_to(n)), "owner_ok": n.owner == _root()}


func measure(node_path: String) -> Dictionary:
	var n := _n(node_path)
	if n == null:
		return {"error": "node tidak ditemukan"}
	var have := false
	var mn := Vector3.ZERO
	var mx := Vector3.ZERO
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var aabb := mi.mesh.get_aabb()
		for xi in [0.0, 1.0]:
			for yi in [0.0, 1.0]:
				for zi in [0.0, 1.0]:
					var wp := mi.global_transform * (aabb.position + aabb.size * Vector3(xi, yi, zi))
					if not have:
						mn = wp
						mx = wp
						have = true
					else:
						mn = mn.min(wp)
						mx = mx.max(wp)
	return {"min": [mn.x, mn.y, mn.z], "max": [mx.x, mx.y, mx.z], "size": [mx.x - mn.x, mx.y - mn.y, mx.z - mn.z]}


func bake_navigation(region_path: String, save_path: String) -> Dictionary:
	var region := _n(region_path) as NavigationRegion3D
	if region == null or region.navigation_mesh == null:
		return {"error": "region/navigation_mesh tidak ada"}
	region.bake_navigation_mesh(false)
	var nm := region.navigation_mesh
	var info := {"polygons": nm.get_polygon_count(), "vertices": nm.get_vertices().size()}
	if save_path != "" and nm.get_polygon_count() > 0:
		var err := ResourceSaver.save(nm, save_path)
		info["save_err"] = err
		if err == OK:
			var loaded := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_REPLACE) as NavigationMesh
			if loaded:
				region.navigation_mesh = loaded
				info["linked_external"] = true
	return info


## Analisis konektivitas navmesh (flood-fill poligon via sisi bersama) + island tiap titik uji.
## points = [x,y,z, x,y,z, ...]
func nav_probe(region_path: String, points: Array) -> Dictionary:
	var region := _n(region_path) as NavigationRegion3D
	if region == null or region.navigation_mesh == null:
		return {"error": "region/navigation_mesh tidak ada"}
	var nm := region.navigation_mesh
	var verts := nm.get_vertices()
	var poly_count := nm.get_polygon_count()
	var xf := region.global_transform
	var edge_map := {}
	var polys: Array = []
	var centroids: Array = []
	for i in poly_count:
		var idx := nm.get_polygon(i)
		polys.append(idx)
		var c := Vector3.ZERO
		for k in idx.size():
			c += verts[idx[k]]
			var a: int = idx[k]
			var b: int = idx[(k + 1) % idx.size()]
			var key := (mini(a, b) * 1000003) + maxi(a, b)
			if not edge_map.has(key):
				edge_map[key] = []
			(edge_map[key] as Array).append(i)
		centroids.append(xf * (c / float(maxi(idx.size(), 1))))
	var island := PackedInt32Array()
	island.resize(poly_count)
	island.fill(-1)
	var island_sizes: Array = []
	var cur := 0
	for s in poly_count:
		if island[s] != -1:
			continue
		var stack: Array = [s]
		island[s] = cur
		var cnt := 0
		while not stack.is_empty():
			var p: int = stack.pop_back()
			cnt += 1
			var idx2: PackedInt32Array = polys[p]
			for k in idx2.size():
				var a2: int = idx2[k]
				var b2: int = idx2[(k + 1) % idx2.size()]
				var key2 := (mini(a2, b2) * 1000003) + maxi(a2, b2)
				for q in (edge_map[key2] as Array):
					if island[q] == -1:
						island[q] = cur
						stack.append(q)
		island_sizes.append(cnt)
		cur += 1
	var probes: Array = []
	var pi := 0
	while pi + 2 < points.size():
		var pt := Vector3(float(points[pi]), float(points[pi + 1]), float(points[pi + 2]))
		var best := -1
		var best_d := INF
		for i in poly_count:
			var d: float = (centroids[i] as Vector3).distance_to(pt)
			if d < best_d:
				best_d = d
				best = i
		probes.append({"point": [pt.x, pt.y, pt.z], "island": island[best] if best >= 0 else -1, "dist": snappedf(best_d, 0.01)})
		pi += 3
	var top_islands: Array = []
	for i in island_sizes.size():
		if island_sizes[i] >= 20:
			top_islands.append([i, island_sizes[i]])
	return {"polygons": poly_count, "islands_total": island_sizes.size(), "big_islands": top_islands, "probes": probes}
