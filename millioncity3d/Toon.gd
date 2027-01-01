extends RefCounted
# Мультяшные материалы и сглаженные примитивы.

static var _mats := {}
static var _meshes := {}
static var _outline: StandardMaterial3D
static var _converted := {}

static func outline() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = Color("#33254a")
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.035
	return _outline

static func mat(color: Color, lined := false) -> StandardMaterial3D:
	var key := color.to_html() + str(lined)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.roughness = 0.75
		if lined:
			m.next_pass = outline()
		_mats[key] = m
	return _mats[key]

static func add(parent: Node, mesh: Mesh, pos: Vector3, color: Color, lined := false) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.position = pos
	o.material_override = mat(color, lined)
	parent.add_child(o)
	return o

static func rounded_mesh(size: Vector3, radius := -1.0) -> ArrayMesh:
	if radius < 0.0:
		radius = minf(0.22, minf(size.x, minf(size.y, size.z)) * 0.42)
	var key := "r%s_%s" % [size, radius]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	var inner := half - Vector3.ONE * radius
	var faces := [
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu: float = (u.abs() * half).length()
		var hv: float = (v.abs() * half).length()
		var hn: float = (n.abs() * half).length()
		var us := [-hu, -hu + radius * 0.3, -hu + radius, hu - radius, hu - radius * 0.3, hu]
		var vs := [-hv, -hv + radius * 0.3, -hv + radius, hv - radius, hv - radius * 0.3, hv]
		for a in 5:
			for b in 5:
				var quad := [Vector2i(a, b), Vector2i(a + 1, b + 1), Vector2i(a + 1, b),
					Vector2i(a, b), Vector2i(a, b + 1), Vector2i(a + 1, b + 1)]
				for q in quad:
					var p: Vector3 = n * hn + u * us[q.x] + v * vs[q.y]
					var c := p.clamp(-inner, inner)
					var nn := (p - c).normalized()
					st.set_normal(nn)
					st.add_vertex(c + nn * radius)
	st.index()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh

static func box(parent: Node, pos: Vector3, size: Vector3, color: Color, lined := false) -> MeshInstance3D:
	return add(parent, rounded_mesh(size), pos, color, lined)

static func ball(parent: Node, pos: Vector3, r: float, color: Color, lined := false) -> MeshInstance3D:
	var key := "s%s" % r
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 18 if r > 0.3 else 10
		s.rings = 10 if r > 0.3 else 6
		_meshes[key] = s
	return add(parent, _meshes[key], pos, color, lined)

static func cyl(parent: Node, pos: Vector3, top: float, bottom: float, height: float, color: Color, lined := false) -> MeshInstance3D:
	var key := "c%s_%s_%s" % [top, bottom, height]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = height
		c.radial_segments = 24
		c.rings = 1
		_meshes[key] = c
	return add(parent, _meshes[key], pos, color, lined)

static var _blob_material: StandardMaterial3D

# Мягкая круглая тень под персонажем и фишкой.
static func blob(parent: Node, radius: float, height: float) -> MeshInstance3D:
	if _blob_material == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.35, 1.0])
		gradient.colors = PackedColorArray([Color(0.1, 0.12, 0.25, 0.45), Color(0.1, 0.12, 0.25, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_blob_material = StandardMaterial3D.new()
		_blob_material.albedo_texture = texture
		_blob_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var o := MeshInstance3D.new()
	o.mesh = plane
	o.material_override = _blob_material
	o.position.y = height
	parent.add_child(o)
	return o

# Переводит материалы импортированной модели в мультяшный вид.
static func toonify(node: Node, lined := false) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src = mi.mesh.surface_get_material(i)
			if not src is BaseMaterial3D:
				continue
			var key := str(src.get_instance_id()) + str(lined)
			if not _converted.has(key):
				var m: BaseMaterial3D = src.duplicate()
				m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				m.metallic = 0.0
				m.roughness = 0.8
				if lined:
					var o := outline().duplicate()
					o.grow_amount = 0.022
					m.next_pass = o
				_converted[key] = m
			mi.set_surface_override_material(i, _converted[key])
