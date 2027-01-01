extends RefCounted
# Склеивает неподвижные меши с одним материалом: в разы меньше вызовов отрисовки.

static func merge(root: Node3D, skip: Array = []) -> void:
	var groups := {}
	var used: Array[MeshInstance3D] = []
	var inverse := root.global_transform.affine_inverse()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.material_overlay != null or _inside(mi, skip):
			continue
		var at := inverse * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var material: Material = mi.get_active_material(s)
			var arrays := mi.mesh.surface_get_arrays(s)
			# Формат вершин должен совпадать внутри группы.
			var format := ""
			for i in Mesh.ARRAY_MAX:
				format += "0" if arrays[i] == null else "1"
			# Четыре сектора поля: то, что за спиной камеры, не рисуется.
			var sector := str(at.origin.x > 0.0) + str(at.origin.z > 0.0)
			var key := str(material.get_instance_id() if material else 0) + format + sector
			if not groups.has(key):
				var st := SurfaceTool.new()
				groups[key] = [st, material]
			groups[key][0].append_from(mi.mesh, s, at)
		used.append(mi)
	for entry in groups.values():
		var merged := MeshInstance3D.new()
		merged.mesh = entry[0].commit()
		merged.material_override = entry[1]
		root.add_child(merged)
	for mi in used:
		# Узел с детьми только освобождаем от меша.
		if mi.get_child_count() > 0:
			mi.mesh = null
		else:
			mi.get_parent().remove_child(mi)
			mi.queue_free()

static func _inside(node: Node, skip: Array) -> bool:
	for s in skip:
		if node == s or s.is_ancestor_of(node):
			return true
	return false
