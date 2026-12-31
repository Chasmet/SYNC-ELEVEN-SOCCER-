extends CharacterBody3D
class_name TrainingPlayer

var data: Dictionary
var team: int
var slot: int
var home: Vector3
var keeper := false
var visual: Node3D
var animation: AnimationPlayer
var current_clip := ""
var heading := Vector3.FORWARD
var intent := Vector3.ZERO
var pace := 4.0
var action_remaining := 0.0
var cooldown := 0.0
var control_time := 0.0
var label3d: Label3D
var ring: MeshInstance3D
var active := false
var shirt_color: Color

func setup(profile: Dictionary, side: int, index: int, anchor: Vector3, is_keeper: bool) -> void:
	data=profile
	team=side
	slot=index
	home=anchor
	keeper=is_keeper
	shirt_color=Color("#62e9dd") if team==0 else Color("#ffad81")

func _ready() -> void:
	collision_layer=2
	collision_mask=3
	var col:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=0.28
	shape.height=1.70
	col.position.y=0.85
	col.shape=shape
	add_child(col)
	visual=Node3D.new()
	add_child(visual)
	var packed:=load("res://team/players/"+str(data.file)) as PackedScene
	var model:=packed.instantiate() as Node3D
	visual.add_child(model)
	# Team-specific kits; use the actual supplied player models.
	if team==0:
		CHKClubKits.apply(model,"CHK","keeper" if keeper else "home",str(data.nom),int(data.number))
	else:
		CHKClubKits.apply(model,"EXEMPLE","third",str(data.nom),int(data.number))
	var aps:=model.find_children("*","AnimationPlayer",true,false)
	if not aps.is_empty():
		animation=aps[0] as AnimationPlayer
		for clip in ["Idle_Naturel","Position_Gardien","Marche","Trot","Course","Sprint_Ailier","Sprint","Dribble_Controle","Dribble_Pleine_Vitesse"]:
			if animation.has_animation(clip):
				animation.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	ring=MeshInstance3D.new()
	var mesh:=TorusMesh.new()
	mesh.inner_radius=0.30
	mesh.outer_radius=0.44
	mesh.rings=18
	mesh.ring_segments=6
	ring.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=shirt_color
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override=mat
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.position.y=0.035
	label3d=Label3D.new()
	label3d.text="%s %s" % [data.number,data.nom]
	label3d.font_size=42
	label3d.pixel_size=0.0058
	label3d.modulate=shirt_color
	label3d.outline_size=9
	label3d.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label3d.position.y=2.15
	add_child(label3d)
	reset_player()

func reset_player() -> void:
	position=home
	velocity=Vector3.ZERO
	intent=Vector3.ZERO
	cooldown=0.0
	control_time=0.0
	action_remaining=0
	heading=Vector3.FORWARD if team==0 else Vector3.BACK
	visual.rotation.y=atan2(heading.x,heading.z)
	play("Idle_Naturel")

func play(clip: String) -> void:
	if not is_instance_valid(animation): return
	if not animation.has_animation(clip):
		if clip.begins_with("Sprint") and animation.has_animation("Sprint"): clip="Sprint"
		elif clip.begins_with("Dribble") or clip.begins_with("Sprint"): clip="Course"
		elif clip=="Trot": clip="Marche"
		elif clip!="Idle_Naturel": clip="Idle_Naturel"
	if animation.has_animation(clip) and current_clip!=clip:
		current_clip=clip
		animation.play(clip,0.12)

func action(clip: String, duration: float) -> void:
	action_remaining=duration
	play(clip)

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func steer(target: Vector3, speed: float, dt: float, carrying: bool) -> void:
	cooldown=maxf(0,cooldown-dt)
	action_remaining=maxf(0,action_remaining-dt)
	ring.scale=Vector3.ONE*(1.4 if active else 0.8)
	label3d.visible=active or carrying
	var wish:=flat(target).limit_length(1.0)
	intent=wish
	pace=speed
	if action_remaining>0.0: wish=Vector3.ZERO
	if wish.length()>0.07:
		heading=wish.normalized()
		visual.rotation.y=lerp_angle(visual.rotation.y,atan2(heading.x,heading.z),minf(1,dt*12.0))
	var desired:=wish*speed
	velocity.x=move_toward(velocity.x,desired.x,dt*16)
	velocity.z=move_toward(velocity.z,desired.z,dt*16)
	velocity.y=-0.5 if is_on_floor() else velocity.y-dt*9.81
	move_and_slide()
	position.x=clampf(position.x,-33.5,33.5)
	position.z=clampf(position.z,-51.8,51.8)
	if action_remaining>0: return
	var moving:=flat(velocity).length()
	if moving<0.25: play("Position_Gardien" if keeper and animation and animation.has_animation("Position_Gardien") else "Idle_Naturel")
	elif carrying: play("Dribble_Controle" if moving<3.6 else "Dribble_Pleine_Vitesse")
	elif moving<1.6: play("Marche")
	elif moving<3.3: play("Trot")
	elif moving<5.2: play("Course")
	else: play("Sprint_Ailier")
	if animation: animation.speed_scale=clampf(moving/4.0,0.75,1.3) if moving>0.25 else 1.0

