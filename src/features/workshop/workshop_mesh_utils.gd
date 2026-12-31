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

