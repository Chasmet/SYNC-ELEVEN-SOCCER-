extends Node3D
class_name LabPitch

const LENGTH := 105.0
const WIDTH := 68.0
const HALF_LENGTH := 52.5
const HALF_WIDTH := 34.0
const GOAL_WIDTH := 7.32
const GOAL_HEIGHT := 2.44
var mat_line: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_net: StandardMaterial3D
var mat_stand: StandardMaterial3D
var mat_seat: StandardMaterial3D
var mat_walk: StandardMaterial3D
var ground: StaticBody3D

func material(c: Color, rough := 0.75, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func box(p: Vector3, s: Vector3, mat: Material, collision := false, name_hint := "") -> Node3D:
	var parent: Node3D
	if collision:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 6
		var sh := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s
		sh.shape = bs
		body.add_child(sh)
		parent = body
	else:
		parent = Node3D.new()
	if not name_hint.is_empty():
		parent.name = name_hint
	add_child(parent)
	parent.position = p
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	return parent

func tube(a: Vector3, b: Vector3, r: float, mat: Material, collision := false) -> Node3D:
	var d := b-a
	var base: Node3D
	if collision:
		var st := StaticBody3D.new()
		st.collision_layer = 1
		st.collision_mask = 6
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = d.length()
		var cs := CollisionShape3D.new()
		cs.shape = sh
		st.add_child(cs)
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.68
		pm.friction = 0.36
		st.physics_material_override = pm
		base = st
	else:
		base = Node3D.new()
	add_child(base)
	base.position = (a+b)*0.5
	base.quaternion = Quaternion(Vector3.UP,d.normalized())
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = d.length()
	cy.radial_segments = 12
	mi.mesh = cy
	mi.material_override = mat
	base.add_child(mi)
	return base

func line(a: Vector2, b: Vector2, width := 0.12) -> void:
	var d := b-a
	var n := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(width,0.005,d.length())
	n.mesh = m
	n.material_override = mat_line
	add_child(n)
	n.position = Vector3((a.x+b.x)*0.5,0.012,(a.y+b.y)*0.5)
	n.rotation.y = atan2(d.x,d.y)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func arc(center: Vector2, r: float, begin: float, end: float, count: int) -> void:
	for i in range(count):
		var a := lerpf(begin,end,float(i)/float(count))
		var b := lerpf(begin,end,float(i+1)/float(count))
		line(center+Vector2(cos(a),sin(a))*r,center+Vector2(cos(b),sin(b))*r)

func spot(p: Vector2, radius: float = 0.13) -> void:
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.008
	c.radial_segments = 24
	n.mesh = c
	n.material_override = mat_line
	add_child(n)
	n.position = Vector3(p.x,0.013,p.y)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready() -> void:
	mat_line = material(Color(0.89,0.93,0.85),0.90)
	mat_metal = material(Color(0.91,0.94,0.92),0.42,0.14)
	mat_net = material(Color(0.88,0.92,0.89),0.88)
	mat_stand = material(Color(0.16,0.20,0.21),0.89)
	mat_seat = material(Color(0.059,0.18,0.21),0.65)
	mat_walk = material(Color(0.19,0.215,0.22),0.95)
	var grass := ShaderMaterial.new()
	grass.shader = load("res://shaders/grass.gdshader")
	ground = box(Vector3(0,-0.15,0),Vector3(76,0.30,116),grass,true,"Terrain_105x68") as StaticBody3D
	var phys := PhysicsMaterial.new()
	phys.friction = 0.60
	phys.bounce = 0.04
	phys.rough = true
	ground.physics_material_override = phys
	# Full regulation pitch, penalty boxes, touchlines, center circle, arcs and corners.
	line(Vector2(-34,-52.5),Vector2(34,-52.5))
	line(Vector2(-34,52.5),Vector2(34,52.5))
	line(Vector2(-34,-52.5),Vector2(-34,52.5))
	line(Vector2(34,-52.5),Vector2(34,52.5))
	line(Vector2(-34,0),Vector2(34,0))
	arc(Vector2.ZERO,9.15,0,TAU,92)
	spot(Vector2.ZERO)
	for sg in [-1,1]:
		var z: float = sg*HALF_LENGTH
		for depth in [5.5,16.5]:
			var w: float = GOAL_WIDTH*0.5+depth
			var inside: float = z-sg*depth
			line(Vector2(-w,z),Vector2(-w,inside))
			line(Vector2(w,z),Vector2(w,inside))
			line(Vector2(-w,inside),Vector2(w,inside))
		var pz: float = z-sg*11.0
		spot(Vector2(0,pz))
		# Arc only outside penalty box. z internal toward midfield.
		if sg < 0:
			arc(Vector2(0,pz),9.15,asin(5.5/9.15),PI-asin(5.5/9.15),32)
		else:
			arc(Vector2(0,pz),9.15,PI+asin(5.5/9.15),TAU-asin(5.5/9.15),32)
		build_goal(sg)
	for c in [Vector2(-34,-52.5),Vector2(34,-52.5),Vector2(-34,52.5),Vector2(34,52.5)]:
		var angle := atan2(-c.y,-c.x)-PI*0.25
		arc(c,1,angle,angle+PI*0.5,12)
		var fc := Vector3(c.x,0,c.y)
		tube(fc,fc+Vector3.UP*1.5,0.022,mat_metal)
		box(fc+Vector3(0.13,1.34,0),Vector3(0.25,0.25,0.02),material(Color(0.94,0.66,0.07)))
	build_perimeter()
	build_lighting()

func net_segment(im: ImmediateMesh,a: Vector3,b: Vector3) -> void:
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)

func build_goal(sg: int) -> void:
	var z := float(sg)*HALF_LENGTH
	var back := z+float(sg)*2.12
	var w := GOAL_WIDTH*0.5
	for x in [-w,w]:
		tube(Vector3(x,0,z),Vector3(x,GOAL_HEIGHT,z),0.060,mat_metal,true)
		tube(Vector3(x,0,back),Vector3(x,GOAL_HEIGHT,back),0.036,mat_metal,true)
		tube(Vector3(x,GOAL_HEIGHT,z),Vector3(x,GOAL_HEIGHT,back),0.036,mat_metal,true)
		tube(Vector3(x,0.04,z),Vector3(x,0.04,back),0.034,mat_metal,true)
	tube(Vector3(-w,GOAL_HEIGHT,z),Vector3(w,GOAL_HEIGHT,z),0.060,mat_metal,true)
	tube(Vector3(-w,GOAL_HEIGHT,back),Vector3(w,GOAL_HEIGHT,back),0.036,mat_metal,true)
	# Physical net barriers, no front collider; ball can enter the goal and rebounds softly.
	var net_mat := PhysicsMaterial.new()
	net_mat.friction = 0.8
	net_mat.bounce = 0.12
	for p in [Vector3(0,GOAL_HEIGHT*0.5,back),Vector3(-w,GOAL_HEIGHT*0.5,(z+back)*0.5),Vector3(w,GOAL_HEIGHT*0.5,(z+back)*0.5),Vector3(0,GOAL_HEIGHT,(z+back)*0.5)]:
		var net := StaticBody3D.new()
		net.collision_layer = 1
		net.collision_mask = 4
		net.physics_material_override = net_mat
		var sh := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		if absf(p.z-back) < 0.05:
			bs.size = Vector3(GOAL_WIDTH,GOAL_HEIGHT,0.065)
		elif absf(p.x) > 1:
			bs.size = Vector3(0.065,GOAL_HEIGHT,absf(back-z))
		else:
			bs.size = Vector3(GOAL_WIDTH,0.065,absf(back-z))
		sh.shape = bs
		net.add_child(sh)
		add_child(net)
		net.position = p
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES,mat_net)
	for i in range(31):
		var x := lerpf(-w,w,float(i)/30.0)
		net_segment(im,Vector3(x,0,back),Vector3(x,GOAL_HEIGHT,back))
		net_segment(im,Vector3(x,GOAL_HEIGHT,z),Vector3(x,GOAL_HEIGHT,back))
	for j in range(11):
		var y := GOAL_HEIGHT*float(j)/10.0
		net_segment(im,Vector3(-w,y,back),Vector3(w,y,back))
		for x in [-w,w]:
			net_segment(im,Vector3(x,y,z),Vector3(x,y,back))
	for j in range(10):
		var zz := lerpf(z,back,float(j)/9.0)
		net_segment(im,Vector3(-w,GOAL_HEIGHT,zz),Vector3(w,GOAL_HEIGHT,zz))
		for x in [-w,w]:
			net_segment(im,Vector3(x,0,zz),Vector3(x,GOAL_HEIGHT,zz))
	im.surface_end()
	var mn := MeshInstance3D.new()
	mn.mesh = im
	mn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mn)

func build_perimeter() -> void:
	# Compact professional training stadium, distant stands and surrounding track.
	for s in [-1,1]:
		box(Vector3(s*39,-0.10,0),Vector3(5,0.20,122),mat_walk,true)
		box(Vector3(0,-0.10,s*61),Vector3(86,0.20,6),mat_walk,true)
		for row in range(5):
			var x: float = s*(42.0+row*1.2)
			box(Vector3(x,0.36+row*0.47,0),Vector3(1.2,0.70+row*0.94,96),mat_stand)
			box(Vector3(x,0.73+row*0.94,0),Vector3(0.64,0.16,95),mat_seat)
		box(Vector3(s*39.5,0.62,0),Vector3(0.10,1.24,109),mat_stand,true)
		for z in range(-48,49,12):
			box(Vector3(s*35.6,0.32,z),Vector3(0.14,0.64,10.8),mat_seat)
		for z in [-45.0,45.0]:
			tube(Vector3(s*45,0,z),Vector3(s*45,15,z),0.20,mat_stand)
			box(Vector3(s*45,15,z),Vector3(3.0,0.9,0.35),mat_metal)
	# A few practice cones, physically collidable: left channel and shooting lane.
	var orange := material(Color(0.96,0.30,0.055),0.64)
	for p in [Vector2(-8,-28),Vector2(-12,-34),Vector2(-9,-40)]:
		var base := StaticBody3D.new()
		base.collision_layer = 1
		base.collision_mask = 6
		var sh := CollisionShape3D.new()
		var cone_shape := CylinderShape3D.new()
		cone_shape.radius = 0.15
		cone_shape.height = 0.37
		sh.shape = cone_shape
		base.add_child(sh)
		var mi := MeshInstance3D.new()
		var co := CylinderMesh.new()
		co.top_radius = 0.025
		co.bottom_radius = 0.16
		co.height = 0.37
		mi.mesh = co
		mi.material_override = orange
		base.add_child(mi)
		add_child(base)
		base.position = Vector3(p.x,0.185,p.y)

func build_lighting() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16,0.36,0.61)
	sm.sky_horizon_color = Color(0.70,0.79,0.85)
	sm.ground_bottom_color = Color(0.16,0.20,0.14)
	sm.ground_horizon_color = Color(0.59,0.65,0.60)
	sm.sun_angle_max = 20
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.64
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.light_color = Color(1.0,0.94,0.85)
	sun.light_energy = 1.22
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90
	add_child(sun)
