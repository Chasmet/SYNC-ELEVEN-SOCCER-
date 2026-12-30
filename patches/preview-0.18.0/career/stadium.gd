extends LabPitch
class_name SoccerStadium
var variant = 0
var crowd_count = 0
var preview_geometry = false
var audience_materials: Array [ShaderMaterial] = []
var tint = Color("#1765b9")
var crowd_energy = 0.15
var rng = RandomNumberGenerator.new()
func audience_mesh(parts: Array) -> ArrayMesh:
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts: st.append_from(p [0], 0, p [1])
	return st.commit()
func capsule(radius: float, height: float) -> CapsuleMesh:
	var c = CapsuleMesh.new(); c.radius = radius; c.height = height; c.radial_segments = 6; c.rings = 2; return c
func sphere(radius: float) -> SphereMesh:
	var s = SphereMesh.new(); s.radius = radius; s.height = radius * 2; s.radial_segments = 7; s.rings = 3; return s
func part(m: Mesh, p: Vector3, rotation_z = 0.0, scale_v = Vector3.ONE) -> Array:
	return [m, Transform3D(Basis(Vector3(0, 0, 1), rotation_z).scaled(scale_v), p)]
var led_labels: Array [Label3D] = []
var goal_banner:= false
func _reactive(shader: Shader) -> ShaderMaterial:
	var mat:= ShaderMaterial.new()
	mat.shader = shader
	audience_materials.append(mat)
	return mat
func _spectator() -> ArrayMesh:
	var block:= BoxMesh.new()
	var jacket:= CylinderMesh.new()
	jacket.top_radius = 0.21
	jacket.bottom_radius = 0.18
	jacket.height = 0.56
	jacket.radial_segments = 8
	jacket.rings = 0
	var head:= sphere(0.135)
	head.rings = 2
	var pieces:= [
		[jacket, Vector3(0, 0.68, 0), Vector3(1, 1, 0.65), 0, 0],
		[head, Vector3(0, 1.1, 0.025), Vector3(0.96, 1.16, 0.94), 1, 0],
		[head, Vector3(0, 1.175, 0.005), Vector3(0.99, 0.74, 0.96), 3, 0],
		[block, Vector3(0, 0.936, 0.04), Vector3(0.32, 0.058, 0.195), 4, 0],
	]
	for arm in [-1, 1]:
		pieces.append([block, Vector3(0.215 * arm, 0.82, 0.02), Vector3(0.133, 0.24, 0.154), 0, arm])
		pieces.append([block, Vector3(0.228 * arm, 0.708, 0.02), Vector3(0.135, 0.047, 0.155), 4, arm])
		pieces.append([block, Vector3(0.23 * arm, 0.575, 0.04), Vector3(0.091, 0.24, 0.099), 1, arm])
		pieces.append([block, Vector3(0.106 * arm, 0.356, 0.108), Vector3(0.17, 0.18, 0.405), 2, 0])
		pieces.append([block, Vector3(0.106 * arm, 0.172, 0.252), Vector3(0.129, 0.312, 0.138), 2, 0])
	var st:= SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in pieces:
		var arrays: Array = piece [0].get_mesh_arrays()
		for idx in arrays [Mesh.ARRAY_INDEX]:
			st.set_uv2(Vector2(piece [3], piece [4]))
			st.set_normal(arrays [Mesh.ARRAY_NORMAL] [idx])
			st.add_vertex(piece [1] + arrays [Mesh.ARRAY_VERTEX] [idx] * piece [2])
	st.index()
	return st.commit()
func _batch(mesh: Mesh, transforms: Array, colors: Array, phases: Array, title: String, mat: Material) -> void:
	if preview_geometry:
		var groups:= { }
		for i in range(transforms.size()):
			var c: String = colors [i].to_html()
			if not groups.has(c): groups [c] = []
			groups [c].append(transforms [i])
		for c in groups:
			var st:= SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t in groups [c]: st.append_from(mesh, 0, t)
			var m:= MeshInstance3D.new()
			m.name = title + "_" + c
			m.mesh = st.commit()
			m.material_override = material(Color.html(c))
			add_child(m)
		return
	var sectors:= { }
	for i in range(transforms.size()):
		var p: Vector3 = transforms [i].origin
		var cell:= Vector2i(floori(p.x / 32.0), floori(p.z / 32.0)) if transforms.size() > 200 else Vector2i.ZERO
		if not sectors.has(cell): sectors [cell] = []
		sectors [cell].append(i)
	for ids in sectors.values():
		var mm:= MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.use_custom_data = not phases.is_empty()
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for j in range(ids.size()):
			var i: int = ids [j]
			mm.set_instance_transform(j, transforms [i])
			if mm.use_colors: mm.set_instance_color(j, colors [i])
			if mm.use_custom_data: mm.set_instance_custom_data(j, phases [i])
		var mi:= MultiMeshInstance3D.new()
		mi.name = title + "_" + str(get_child_count())
		mi.multimesh = mm
		mi.material_override = mat
		mi.extra_cull_margin = 1.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
func _merge_stand(first: int) -> void:
	var surfaces:= { }
	for n in get_children().slice(first):
		if n.get_class() != "Node3D" or n.get_child_count() != 1: continue
		var mi:= n.get_child(0) as MeshInstance3D
		if not mi: continue
		var mat:= mi.material_override
		if not surfaces.has(mat):
			var st:= SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces [mat] = st
		surfaces [mat].append_from(mi.mesh, 0, n.transform * mi.transform)
		n.free()
	for mat in surfaces:
		var merged:= MeshInstance3D.new()
		merged.mesh = surfaces [mat].commit()
		merged.material_override = mat
		add_child(merged)
func _visitors() -> Color:
	var state:= get_node_or_null("/root/Career")
	if state and not state.active_match.is_empty():
		var info: Dictionary = state.active_match
		var id: String = info.home if info.real_home == info.away else info.away
		if state.clubs.has(id):
			var kits: Dictionary = state.clubs [id].kits
			var other:= Color.html(kits.home [0])
			if absf(other.h - tint.h) < 0.085: other = Color.html(kits.away [0])
			return other
	return Color("#eb4947")
func crowd_cheer():
	crowd_energy = 1.0
func _process(dt):
	if crowd_energy <= 0.12: return
	crowd_energy = move_toward(crowd_energy, 0.12, dt * 0.11)
	for m in audience_materials: m.set_shader_parameter("energy", crowd_energy)
	if goal_banner != (crowd_energy > 0.56):
		goal_banner = not goal_banner
		for i in range(led_labels.size()):
			led_labels [i].text = "BUT !" if goal_banner else("SYNC ELEVEN" if i % 2 == 0 else "SOCCER")
func _corners(frame: Material, trim: Material, lamps: Material) -> void:
	var first:= get_child_count()
	var glazing:= material(Color("#152437"), 0.38, 0.26)
	var accent:= material(tint)
	var venue: String = ["STADE HORIZON", "ARENA BORÉALE", "PARC SOLARIS"] [variant]
	for ix in [-1, 1]:
		for iz in [-1, 1]:
			var yaw:= atan2(- float(ix), - float(iz))
			var basis:= Basis(Vector3.UP, yaw)
			var corner:= Transform3D(basis, Vector3(ix * 44, 0, iz * 62))
			for i in range(-4, 5):
				var h:= 4.5 + fmod(absf(1.7 * i * i - 1.6 * ix * i + 0.9 * iz), 7.4)
				box(corner * Vector3(8 * i, h * 0.5, -25), Vector3(7.5, h, 7.0), frame).rotation.y = yaw
			var height: float = [6.8, 10.4, 4.35] [variant]
			var building:= [
				[Vector3(0, height * 0.5, 0), Vector3(22, height, 3.8), frame],
				[Vector3(0, height - 0.92, 2.0), Vector3(21.8, 1.56, 0.28), glazing],
				[Vector3(0, height + 0.06, 2.07), Vector3(22, 0.24, 1.8), trim],
				[Vector3(0, height - 1.86, 2.03), Vector3(21.9, 0.27, 0.54), accent],
				[Vector3(0, height - 2.04, 2.32), Vector3(17, 0.11, 0.08), lamps],
				[Vector3(0, 1.1, 2.04), Vector3(4.5, 2.2, 0.36), glazing],
			]
			for i in range(-3, 4):
				var bar:= Vector3(i * 2.7, 0.5 * (height - 1.95), 2.02)
				if i != 0: building.append([bar, Vector3(0.18, height - 1.95, 0.42), trim])
			for piece in building:
				box(corner * piece [0], piece [1], piece [2]).rotation.y = yaw
			var nameplate:= Label3D.new()
			nameplate.text = venue
			nameplate.pixel_size = 0.029
			nameplate.font_size = 45
			nameplate.modulate = Color("#d5faff")
			nameplate.outline_size = 0
			nameplate.transform = Transform3D(basis, corner * Vector3(0, height - 0.92, 2.2))
			nameplate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(nameplate)
	_merge_stand(first)
func build_perimeter():
	rng.seed = 500 + variant
	var concrete = material(Color("#263548") if variant == 1 else Color("#3d4852"), 0.89)
	var structure = material(Color("#253642"), 0.7, 0.35)
	var roof = material(Color("#d0dbe0") if variant == 1 else Color("#a6bac0"), 0.65, 0.22)
	var rails = material(Color("#d6dde0"), 0.6, 0.45)
	var seat = material(tint.darkened(0.27))
	var caution:= material(Color("#dba447"))
	var sidemat:= _reactive(preload("res://career/visuals/bandeau.gdshader"))
	sidemat.set_shader_parameter("club", tint)
	var visitors:= _visitors()
	var flags:= []
	var flag_colors:= []
	var flag_phases:= []
	var lamps:= ShaderMaterial.new()
	lamps.shader = preload("res://career/visuals/projecteurs.gdshader")
	lamps.set_shader_parameter("lamps", [0.0, 1.0, 0.62] [variant])
	box(Vector3(0, -0.23, 0), Vector3(178, 0.4, 204), mat_walk)
	var transforms = []; var shirts = []; var skins = []; var pants = []; var phases = []; var seats = []
	var rows = 11 if variant == 0 else(16 if variant == 1 else 14)
	var step = 1.16; var rise = 0.62
	for side_i in range(4):
		var first:= get_child_count()
		var club: Color = visitors if side_i == 3 else tint
		var is_side = side_i < 2
		var dir = 1 if side_i % 2 == 0 else -1
		var facing = - dir * PI / 2.0 if is_side else(PI if dir == 1 else 0.0)
		var length = 108.0 if is_side else 72.0
		var start = 40.0 if is_side else 58.0
		for row in range(rows):
			var dist = start + row * step
			var y = 0.42 + row * rise
			var p = Vector3(dir * dist, y / 2, 0) if is_side else Vector3(0, y / 2, dir * dist)
			var size = Vector3(step, y, length) if is_side else Vector3(length, y, step)
			box(p, size, concrete)
			var n = int(length / 1.18)
			for k in range(0, n - 1, 18):
				var aisle: float = (k + 0.5 - (n - 1) / 2.0) * 1.18
				var edge:= Vector3(dir * (dist - 0.5), y + 0.008, aisle) if is_side else Vector3(aisle, y + 0.008, dir * (dist - 0.5))
				box(edge, Vector3(0.12, 0.026, 1.9) if is_side else Vector3(1.9, 0.026, 0.12), caution)
				if row % 4 == 0:
					tube(edge, edge + Vector3.UP * 0.86, 0.037, rails)
				if row == 0:
					var rail:= Vector3(dir * step, rise, 0) if is_side else Vector3(0, rise, dir * step)
					tube(edge + Vector3.UP * 0.86, edge + Vector3.UP * 0.86 + rail * (rows - 1), 0.048, rails)
			for k in range(n):
				if k % 18 == 0 or k % 18 == 1: continue
				var along = (k - (n - 1) / 2.0) * 1.18
				var pos = Vector3(dir * dist, y, along) if is_side else Vector3(along, y, dir * dist)
				var basis = Basis(Vector3.UP, facing)
				seats.append(Transform3D(basis, pos + Vector3.UP * 0.3))
				if rng.randf() < 0.13: continue
				var scale_v = rng.randf_range(0.85, 1.08)
				var pose:= basis.rotated(Vector3.UP, (scale_v - 0.96) * 1.45)
				var tr = Transform3D(pose.scaled_local(Vector3(1.13, 1.08, 1.0) * scale_v), pos + Vector3(0, 0.06, 0))
				transforms.append(tr)
				var col = [club, Color("#dce4e5"), Color("#243847"), club.darkened(0.13), club.lightened(0.17), Color("#c1ab60")] [rng.randi_range(0, 5)]
				shirts.append(col); skins.append([Color("#d1a888"), Color("#a67150"), Color("#78472f"), Color("#e2ba9e"), Color("#563826")] [rng.randi_range(0, 4)])
				pants.append([Color("#263648"), Color("#3b3f44"), Color("#384f5c"), Color("#6b665a")] [rng.randi_range(0, 3)])
				phases.append(Color(rng.randf(), rng.randf(), rng.randf(), scale_v * 0.87))
			if row == 0 or row == int(rows / 2) or row == rows - 1:
				var rp = Vector3(dir * (dist - 0.55), y + 0.25, 0) if is_side else Vector3(0, y + 0.25, dir * (dist - 0.55))
				box(rp, Vector3(0.09, 0.15, length) if is_side else Vector3(length, 0.15, 0.09), rails)
		var back = start + rows * step
		var height = rows * rise + 2.6
		var bpos = Vector3(dir * back, height / 2, 0) if is_side else Vector3(0, height / 2, dir * back)
		box(bpos, Vector3(0.8, height, length + 3) if is_side else Vector3(length + 3, height, 0.8), structure)
		var width = 7.6 if variant == 0 else(16.5 if variant == 1 else 11.6)
		var segments = 9 if is_side else 6
		for k in range(segments):
			var along = ((k + 0.5) / segments - 0.5) * length
			var y = height + 1.6 + (1.4 if variant == 2 and k % 2 == 0 else 0.0)
			var pos = Vector3(dir * (back - width / 2), y, along) if is_side else Vector3(along, y, dir * (back - width / 2))
			var roof_panel = box(pos, Vector3(width, 0.36, length / segments - 0.12) if is_side else Vector3(length / segments - 0.12, 0.36, width), roof)
			if variant == 2:
				if is_side: roof_panel.rotation.z = dir * 0.13
				else: roof_panel.rotation.x = - dir * 0.13
			var pole = Vector3(dir * (back + 0.35), height * 0.52, along) if is_side else Vector3(along, height * 0.52, dir * (back + 0.35))
			box(pole, Vector3(0.5, height + 2.5, 0.5), structure)
			var tip = pos; tip.y -= 0.4
			var lip:= Vector3(dir * (back - width + 0.16), y - 0.23, along) if is_side else Vector3(along, y - 0.23, dir * (back - width + 0.16))
			if variant == 2: lip.y -= width * 0.064
			box(lip, Vector3(0.36, 0.47, 11.9) if is_side else Vector3(11.9, 0.47, 0.36), structure)
			box(lip + Vector3.DOWN * 0.33, Vector3(0.3, 0.18, 7.8) if is_side else Vector3(7.8, 0.18, 0.3), lamps)
			var row: int = 3 + (k * 7 + side_i * 3) % (rows - 5)
			var dist: float = start + step * row
			var height_at_seat: float = 0.42 + rise * row
			var foot:= Vector3(dir * dist, height_at_seat, along) if is_side else Vector3(along, height_at_seat, dir * dist)
			var basis:= Basis(Vector3.UP, facing)
			tube(foot, foot + Vector3.UP * 3.1, 0.035, rails)
			flags.append(Transform3D(basis, foot + basis * Vector3(1.3, 2.38, 0)))
			flag_colors.append(club)
			flag_phases.append(Color(fmod(float(k * 7 + side_i) * 0.334, 1.0), float((k + side_i) % 3) * 0.44, 0, 1))
			tube(pole + Vector3.UP * (height * 0.49), tip, 0.1, structure)
		var banner_pos = Vector3(dir * (start - 0.75), 0.7, 0) if is_side else Vector3(0, 0.7, dir * (start - 0.75))
		box(banner_pos, Vector3(0.18, 1.4, length) if is_side else Vector3(length, 1.4, 0.18), sidemat)
		for k in range(segments):
			var label_node = Label3D.new(); label_node.text = "SYNC ELEVEN" if led_labels.size() % 2 == 0 else "SOCCER"; label_node.font_size = 42; label_node.pixel_size = 0.027; label_node.modulate = Color("#d8e6e5"); label_node.outline_size = 0
			label_node.position = banner_pos + Vector3(- dir * 0.11, 0, (k + 0.5) * length / segments - length / 2) if is_side else banner_pos + Vector3((k + 0.5) * length / segments - length / 2, 0, - dir * 0.11)
			label_node.rotation.y = facing
			label_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(label_node)
			led_labels.append(label_node)
		_merge_stand(first)
	_corners(structure, roof, lamps)
	var banner:= QuadMesh.new()
	banner.size = Vector2(2.6, 1.5)
	banner.subdivide_width = 12
	banner.subdivide_depth = 4
	_batch(banner, flags, flag_colors, flag_phases, "Drapeaux", _reactive(preload("res://career/visuals/drapeaux.gdshader")))
	if preview_geometry:
		var torso = capsule(0.19, 0.62); var arm = capsule(0.075, 0.4); var thigh = capsule(0.091, 0.39); var calf = capsule(0.074, 0.36)
		var body = audience_mesh([part(torso, Vector3(0, 0.67, 0)), part(arm, Vector3(- 0.23, 0.62, 0.045), - 0.23), part(arm, Vector3(0.23, 0.62, 0.045), 0.23)])
		var head = audience_mesh([part(sphere(0.135), Vector3(0, 1.11, 0), 0, Vector3(0.94, 1.15, 0.9)), part(sphere(0.066), Vector3(- 0.25, 0.43, 0.09)), part(sphere(0.066), Vector3(0.25, 0.43, 0.09))])
		var leg_basis = Basis(Vector3.RIGHT, PI * 0.45)
		var lower = audience_mesh([[thigh, Transform3D(leg_basis, Vector3(- 0.12, 0.36, 0.15))], [thigh, Transform3D(leg_basis, Vector3(0.12, 0.36, 0.15))], part(calf, Vector3(- 0.12, 0.18, 0.29)), part(calf, Vector3(0.12, 0.18, 0.29))])
		_batch(body, transforms, shirts, phases, "Spectateurs_maillots", null); _batch(head, transforms, skins, phases, "Spectateurs_visages", null); _batch(lower, transforms, pants, phases, "Spectateurs_jambes", null)
	else:
		_batch(_spectator(), transforms, shirts, phases, "Spectateurs", _reactive(preload("res://career/visuals/tribunes.gdshader")))
	var cushion:= BoxMesh.new()
	cushion.size = Vector3(0.66, 0.13, 0.47)
	var backrest:= BoxMesh.new()
	backrest.size = Vector3(0.655, 0.57, 0.1)
	var chair:= audience_mesh([part(cushion, Vector3.ZERO), part(backrest, Vector3(0, 0.27, - 0.21))])
	_batch(chair, seats, seats.map(func(_t): return tint.darkened(0.38)) if preview_geometry else [], [], "Sieges", seat)
	crowd_count = transforms.size()
	var first_lamp:= get_child_count()
	for x in [-47, 47]:
		for z in [-65, 65]:
			tube(Vector3(x, 0, z), Vector3(x, 24, z), 0.25, structure)
			box(Vector3(x, 23.5, z), Vector3(5, 1.2, 0.65), structure)
			box(Vector3(x, 23.5, z + (- 0.37 if z > 0 else 0.37)), Vector3(4.82, 1.06, 0.12), lamps)
	_merge_stand(first_lamp)
func build_lighting() -> void:
	super.build_lighting()
	var sun: DirectionalLight3D = get_children().filter(func(n): return n is DirectionalLight3D) [0]
	var world: WorldEnvironment = get_children().filter(func(n): return n is WorldEnvironment) [0]
	var env:= world.environment
	var sky:= env.sky.sky_material as ProceduralSkyMaterial
	turf_material.set_shader_parameter("crosscut", [0.0, 1.0, 0.4] [variant])
	if variant == 0: return
	var night: bool = variant == 1
	sky.sky_top_color = Color("#071330") if night else Color("#64639e")
	sky.sky_horizon_color = Color("#344878") if night else Color("#ffb167")
	sky.ground_horizon_color = sky.sky_horizon_color.darkened(0.12)
	sky.sun_angle_max = 1.0 if night else 17.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a5c1f5") if night else Color("#bac4dd")
	env.ambient_light_energy = 0.36 if night else 0.48
	sun.rotation_degrees = Vector3(-57, -60, 0) if night else Vector3(-25, -50, 0)
	sun.light_color = Color("#e0edff") if night else Color("#ffce93")
	sun.light_energy = 0.82 if night else 1.08
	if night: sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	var fill:= DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-43, 126, 0)
	fill.light_color = Color("#c2dfff") if night else Color("#ffebcf")
	fill.light_energy = 0.32 if night else 0.27
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	turf_material.set_shader_parameter("lamps", 1.0 if night else 0.34)
	turf_material.set_shader_parameter("turf_light", Color("#396436") if night else Color("#507237"))
	turf_material.set_shader_parameter("turf_deep", Color("#2b5230") if night else Color("#42622d"))
