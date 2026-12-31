class_name WorkshopMeshUtils
extends RefCounted

static func set_layers_recursive(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	for child in node.get_children():
		set_layers_recursive(child, layer_mask)

static func find_mesh_by_name(root: Node, target_name: String) -> MeshInstance3D:
	if root is MeshInstance3D and (root.name == target_name or root.name.begins_with(target_name)):
		return root as MeshInstance3D
	for child in root.get_children():
		var found := find_mesh_by_name(child, target_name)
		if found:
			return found
	return null

static func find_body_mesh(root: Node) -> MeshInstance3D:
	if root is MeshInstance3D and (root.name == "CarBody" or root.name.ends_with("_Body") or root.name == "body"):
		return root as MeshInstance3D
	for child in root.get_children():
		var found := find_body_mesh(child)
		if found:
			return found
	return null

static func is_exterior_trim_mesh(mesh_name: String) -> bool:
	return (
		mesh_name.contains("_Flare_")
		or mesh_name.begins_with("FrontBumper")
		or mesh_name.begins_with("RearBumper")
		or mesh_name.begins_with("SideSkirt")
	)

static func collect_exterior_trim_meshes(root: Node, out_list: Array) -> void:
	if root is MeshInstance3D and is_exterior_trim_mesh(root.name):
		out_list.append(root as MeshInstance3D)
	for child in root.get_children():
		collect_exterior_trim_meshes(child, out_list)

static func get_transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func extract_surface_triangles(mi: MeshInstance3D, surface_idx: int, xform: Transform3D, min_ny: float = -2.0) -> Dictionary:
	var tris: Array = []
	var faces := PackedVector3Array()
	var aabb := AABB()
	var has_aabb := false
	if not mi or not mi.mesh or surface_idx >= mi.mesh.get_surface_count():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}
	var arrays := mi.mesh.surface_get_arrays(surface_idx)
	if arrays.is_empty():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if verts.is_empty():
		return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": false}

	var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3
	for t in range(tri_count):
		var i0 := indices[t * 3] if not indices.is_empty() else t * 3
		var i1 := indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
		var i2 := indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
		var a := xform * verts[i0]
		var b := xform * verts[i1]
		var c := xform * verts[i2]
		faces.append(a)
		faces.append(b)
		faces.append(c)

		if not has_aabb:
			aabb = AABB(a, Vector3.ZERO)
			has_aabb = true
		else:
			aabb = aabb.expand(a)
		aabb = aabb.expand(b)
		aabb = aabb.expand(c)

		var n := (c - a).cross(b - a)
		var nlen := n.length()
		if nlen < 1e-6:
			continue
		n /= nlen
		if n.y >= min_ny:
			tris.append({"a": a, "b": b, "c": c, "n": n})

	return {"tris": tris, "faces": faces, "aabb": aabb, "has_aabb": has_aabb}


static func raycast_triangles(tris: Array, origin: Vector3, dir: Vector3, min_normal_dot: float) -> Dictionary:
	var best_t := INF
	var best_pos := Vector3.ZERO
	var best_n := Vector3.UP
	var found := false
	var neg_dir := -dir

	for tri in tris:
		var a: Vector3 = tri["a"]
		var b: Vector3 = tri["b"]
		var c: Vector3 = tri["c"]
		var n: Vector3 = tri["n"]
		if n.dot(neg_dir) < min_normal_dot:
			continue

		var e1 := b - a
		var e2 := c - a
		var h := dir.cross(e2)
		var det := e1.dot(h)
		if absf(det) < 1e-6:
			continue
		var inv_det := 1.0 / det
		var s := origin - a
		var u := inv_det * s.dot(h)
		if u < -0.001 or u > 1.001:
			continue
		var q := s.cross(e1)
		var v := inv_det * dir.dot(q)
		if v < -0.001 or u + v > 1.001:
			continue
		var t := inv_det * e2.dot(q)
		if t > 0.001 and t < best_t:
			best_t = t
			best_pos = origin + dir * t
			best_n = n
			found = true

	if not found:
		return {}
	return {"pos": best_pos, "normal": best_n.normalized()}

static func apply_paint_recursive(node: Node, paint_color: Color, polish: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D and (mat.resource_name == "CarPaint" or mat.resource_name == "mat_0004_body"):
					var dup := mat.duplicate() as StandardMaterial3D
					dup.albedo_color = paint_color
					dup.roughness = lerpf(0.38, 0.10, polish)
					dup.metallic = lerpf(0.38, 0.68, polish)
					dup.clearcoat_enabled = true
					dup.clearcoat = lerpf(0.45, 1.0, polish)
					dup.clearcoat_roughness = lerpf(0.24, 0.03, polish)
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		apply_paint_recursive(child, paint_color, polish)

static func apply_wheel_style_recursive(node: Node, cfg: Dictionary) -> void:
	if node is Node3D:
		var n := node.name
		if (n.begins_with("Wheel_FL") or n.begins_with("Wheel_FR") or n.begins_with("Wheel_RL") or n.begins_with("Wheel_RR")) and not n.contains("_"):
			var sc := float(cfg["scale"])
			(node as Node3D).scale = Vector3(sc, sc, sc)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					if mat.resource_name == "AlloyRim":
						var dup := mat.duplicate() as StandardMaterial3D
						dup.albedo_color = cfg["rim_color"]
						dup.metallic = float(cfg["rim_metallic"])
						dup.roughness = float(cfg["rim_roughness"])
						mi.set_surface_override_material(s, dup)
					elif mat.resource_name == "BrakeCaliper":
						var dup := mat.duplicate() as StandardMaterial3D
						dup.albedo_color = cfg["caliper_color"]
						dup.roughness = 0.25
						dup.metallic = 0.35
						mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		apply_wheel_style_recursive(child, cfg)

static func build_aligned_basis(normal: Vector3, preferred_forward: Vector3) -> Basis:
	var up := normal.normalized()
	var x_axis := preferred_forward - up * preferred_forward.dot(up)
	if x_axis.length_squared() < 1e-5:
		x_axis = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	if x_axis.length_squared() < 1e-5:
		x_axis = Vector3.FORWARD - up * Vector3.FORWARD.dot(up)
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis).orthonormalized()

