extends CharacterBody3D
class_name TrainingPlayer
var data: Dictionary
var team: int
var slot: int
var home: Vector3
var keeper:= false
var visual: Node3D
var animation: AnimationPlayer
var current_clip:= ""
var heading:= Vector3.FORWARD
var intent:= Vector3.ZERO
var pace:= 4.0
var action_remaining:= 0.0
var cooldown:= 0.0
var control_time:= 0.0
var label3d: Label3D
var ring: MeshInstance3D
var active:= false:
	set(value):
		active = value
		if is_instance_valid(ring):
			ring.visible = active
var tackle_duration:= 0.0
var tackle_sliding:= false
var tackle_braking:= false
var tackle_pace:= 0.0
var tackle_heading:= Vector3.ZERO
var shirt_color: Color
var keeper_motion:= Vector3.ZERO
var keeper_save_time:= 0.0
var keeper_recovery:= 0.0
var keeper_save_elapsed:=0.0
var keeper_save_origin:=Vector3.ZERO
var keeper_save_offset:=Vector3.ZERO
var keeper_save_duration:=0.0
var keeper_grip:=false
var keeper_rig:Skeleton3D
var keeper_pose:RefCounted
const KeeperPose=preload("res://team/keeper_pose.gd")
var idle_clock:= 0.0
var idle_sequence:= 0
var locomotion_tempo:= 1.0
var gait_speed:= 0.0
var dribble_foot:= 0
var model_stride_scale:= 1.0
var look_target:= Vector3.INF
var defensive_stance:= false
var run_intent:= false
const IndividualMotion = preload("res://team/individual_motion.gd")
var brain:= preload("res://team/player_brain.gd").new()
var motion: SkeletonModifier3D
var motion_clock:= 0.0
var gait_active:= false
var step_rate:= 0.0
var ball_focus:= Vector3.INF
var ball_wish:=Vector3.ZERO
var carry_speed:=0.0
var last_touch_gap:= 0.0
const Appearance = preload("res://team/appearance_modifier.gd")
func setup(profile: Dictionary, side: int, index: int, anchor: Vector3, is_keeper: bool) -> void:
	data = profile
	if not data.get("nom"):
		data = profile.duplicate()
		data ["nom"] = str(profile.get("name", "CHK"))
	brain.configure(data)
	team = side
	slot = index
	home = anchor
	keeper = is_keeper
	shirt_color = Color("#62e9dd") if team == 0 else Color("#ffad81")
func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	var col:= CollisionShape3D.new()
	var shape:= CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.7
	col.position.y = 0.85
	col.shape = shape
	add_child(col)
	visual = Node3D.new()
	add_child(visual)
	var packed:= load("res://team/players/" + str(data.file)) as PackedScene
	var model:= packed.instantiate() as Node3D
	visual.add_child(model)
	if data.has("kit"):
		var crest = load("res://career/assets/" + str(data.crest) + ".png") as Texture2D
		CHKClubKits.apply_palette(model, data.kit, str(data.nom), int(data.number), crest)
		model.scale *= float(data.get("variant_scale", 1.0))
		apply_generated_appearance(model)
	elif team == 0:
		CHKClubKits.apply(model, "CHK", "keeper" if keeper else "home", str(data.nom), int(data.number))
	else:
		CHKClubKits.apply(model, "EXEMPLE", "third", str(data.nom), int(data.number))
	model_stride_scale = clampf(float(data.get("height", 1.8)) / 1.8, 0.88, 1.12)
	var rigs:= model.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		motion = IndividualMotion.new()
		motion.profile = brain.traits
		rigs [0].add_child(motion)
	var aps:= model.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		animation = aps [0] as AnimationPlayer
		if motion: motion.animation_source = animation
		add_missing_clips(model)
		if keeper and not rigs.is_empty():
			keeper_rig=rigs[0] as Skeleton3D
			keeper_pose=KeeperPose.new()
			keeper_pose.install(keeper_rig,animation)
			animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for clip in ["Idle_Naturel", "Position_Gardien", "Position_Defensive", "Marquage_Adversaire", "Pressing", "Pas_Chasses_Gauche", "Pas_Chasses_Droite", "Reculer", "Marche", "Trot", "Course", "Sprint_Ailier", "Sprint", "Dribble_Controle", "Dribble_Pleine_Vitesse"]:
			if animation.has_animation(clip):
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	ring = MeshInstance3D.new()
	var mesh:= TorusMesh.new()
	mesh.inner_radius = 0.47
	mesh.outer_radius = 0.54
	mesh.rings = 36
	mesh.ring_segments = 6
	ring.mesh = mesh
	ring.scale.y = 0.39
	var mat:= StandardMaterial3D.new()
	mat.albedo_color = Color("#57ffed")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.position.y = 0.03
	ring.visible = active
	label3d = Label3D.new()
	label3d.text = "%s %s" % [int(data.number), data.nom]
	label3d.font_size = 42
	label3d.pixel_size = 0.0058
	label3d.modulate = shirt_color
	label3d.outline_size = 9
	label3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label3d.position.y = 2.15
	label3d.hide()
	add_child(label3d)
	reset_player()
func reset_player() -> void:
	position = home
	velocity = Vector3.ZERO
	intent = Vector3.ZERO
	cooldown = 0.0
	control_time = 0.0
	action_remaining = 0
	tackle_duration = 0.0
	tackle_braking = false
	keeper_motion = Vector3.ZERO
	keeper_save_time = 0
	keeper_recovery = 0
	keeper_save_elapsed=0.0
	keeper_save_duration=0.0
	keeper_grip=false
	idle_clock = 0.0
	gait_speed = 0.0
	gait_active = false
	step_rate = 0.0
	dribble_foot = slot % 2
	idle_sequence = int(brain.traits.seed) % 3
	brain.reset_possession()
	motion_clock = float(brain.traits.phase) * 6.0
	if motion:
		motion.reset_layers()
		motion.weight_idle = 1.0
	visual.rotation.x = 0.0
	visual.rotation.z = 0.0
	look_target = Vector3.INF
	ring.visible = active
	if animation: animation.speed_scale = 1.0
	heading = Vector3.FORWARD if team == 0 else Vector3.BACK
	visual.rotation.y = atan2(heading.x, heading.z)
	play("Position_Gardien" if keeper else "Idle_Naturel")
func apply_generated_appearance(model: Node3D) -> void:
	var a: Dictionary = data.get("appearance", { })
	if a.is_empty() or data.get("personal_reference", false): return
	var body: Array = a.body
	model.scale *= Vector3(float(body [0]), float(body [1]), float(body [2]))
	locomotion_tempo = float(a.tempo)
	model_stride_scale = clampf(model.scale.y, 0.86, 1.14)
	var rigs:= model.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		var modifier = Appearance.new()
		modifier.name = "UniqueAppearance"
		var h: Array = a.head
		modifier.head_scale = Vector3(float(h [0]), float(h [1]), float(h [2]))
		rigs [0].add_child(modifier)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		for i in mesh.mesh.get_surface_count():
			var material = mesh.get_surface_override_material(i)
			if material is ShaderMaterial: material.set_shader_parameter("identity_tone", [0.83, 0.89, 0.95, 1.0, 1.05, 1.1, 1.15] [int(a.tone)])
func add_missing_clips(model: Node3D) -> void:
	var missing: Array [String] = []
	for clip in ["Tacle_Debout_Droite", "Tacle_Debout_Gauche", "Tacle_Glisse_Droite",
			"Tacle_Glisse_Gauche", "Passe_Courte_Droite", "Tir_Droit"]:
		if not animation.has_animation(clip):
			missing.append(clip)
	if keeper:
		for clip in ["Position_Gardien", "Plongeon_Gauche", "Plongeon_Droite", "Sortie_Aerienne", "Arret_Haut", "Arret_Bas", "Captation_Poitrine", "Relance_Main", "Degagement_Pied"]:
			if not animation.has_animation(clip): missing.append(clip)
	if missing.is_empty():
		return
	var rigs:= model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	var rig:= rigs [0] as Skeleton3D
	var rig_path:= str(animation.get_node(animation.root_node).get_path_to(rig))
	var source: Node = load("res://team/players/E2-Diego-Morante-Kit-Anime-V1.0.glb" if keeper else "res://team/players/CHK-Malik-Darsen-Kit-V1.1.glb").instantiate()
	var donor:= source.find_children("*", "AnimationPlayer", true, false) [0] as AnimationPlayer
	var extras:= AnimationLibrary.new()
	for clip in missing:
		if not donor.has_animation(clip):
			continue
		var copy:= donor.get_animation(clip).duplicate() as Animation
		for i in range(copy.get_track_count() - 1, -1, -1):
			var track:= copy.track_get_path(i)
			var bone:= str(track.get_concatenated_subnames())
			if bone.is_empty() or rig.find_bone(bone) < 0:
				copy.remove_track(i)
			else:
				copy.track_set_path(i, NodePath(rig_path + ":" + bone))
		if copy.get_track_count() > 0:
			extras.add_animation(clip, copy)
	source.free()
	animation.add_animation_library("complement", extras)
func play(clip: String, blend:= 0.1) -> void:
	if not is_instance_valid(animation): return
	if keeper and animation.has_animation("gardien/"+clip):
		clip="gardien/"+clip
	elif animation.has_animation("complement/" + clip):
		clip = "complement/" + clip
	if not animation.has_animation(clip):
		if clip.begins_with("Sprint") and animation.has_animation("Sprint"): clip = "Sprint"
		elif clip.begins_with("Dribble") or clip.begins_with("Sprint"): clip = "Course"
		elif clip == "Trot": clip = "Marche"
		elif clip != "Idle_Naturel": clip = "Idle_Naturel"
	if animation.has_animation(clip) and current_clip != clip:
		var phase:= -1.0
		if gait_nominal(current_clip) > 0.0 and gait_nominal(clip) > 0.0 and animation.current_animation_length > 0.0:
			phase = fposmod(animation.current_animation_position / animation.current_animation_length, 1.0)
		if phase < 0 and gait_nominal(clip) > 0.0:
			phase = float(brain.traits.phase)
		current_clip = clip
		animation.play(clip, blend)
		if phase >= 0.0:
			animation.seek(phase * animation.get_animation(clip).length, false)
		if keeper: animation.advance(0.0)
func gait_nominal(clip: String) -> float:
	match clip:
		"Marche": return 1.35
		"Trot": return 2.65
		"Course": return 4.65
		"Sprint", "Sprint_Ailier": return 6.65
		"Dribble_Controle": return 2.65
		"Dribble_Pleine_Vitesse": return 5.55
		"Reculer", "Pas_Chasses_Droite", "Pas_Chasses_Gauche": return 2.6
	return 0.0
func gait_clip(speed: float, carrying: bool) -> String:
	if carrying and speed<1.35:return "Marche"
	if carrying:
		return "Dribble_Pleine_Vitesse" if speed > (3.35 if current_clip == "Dribble_Pleine_Vitesse" else 3.85) else "Dribble_Controle"
	if speed < (1.9 if current_clip == "Marche" else 1.55): return "Marche"
	if speed < (3.55 if current_clip == "Trot" else 3.15): return "Trot"
	if speed < (5.8 if current_clip == "Course" else 5.25): return "Course"
	return "Sprint_Ailier"
func steps_per_second(speed: float, carrying: bool) -> float:
	var travel:= speed / model_stride_scale
	var rate:= 1.0 + minf(travel, 1.65) * 0.64 + maxf(0.0, travel - 1.65) * 0.33
	if carrying: rate += 0.14 * smoothstep(0.35, 2.4, travel)
	rate *= float(brain.traits.cadence) * locomotion_tempo
	return clampf(rate, 1.0, 4.35)
func action(clip: String, duration: float) -> void:
	action_remaining = duration
	gait_active = false
	step_rate = 0.0
	if motion:
		motion.reset_layers()
	current_clip = ""
	play(clip, 0.045)
	if animation and animation.has_animation(current_clip):
		var length_sec:= animation.get_animation(current_clip).length
		var preparation:= 0.25 if clip.begins_with("Tir") or clip.begins_with("Passe") else 0.0
		animation.seek(length_sec * preparation, false)
		animation.speed_scale = length_sec * (1.0 - preparation) / maxf(0.01, duration)
func begin_tackle(direction: Vector3, slide: bool, left_foot: bool) -> void:
	tackle_heading = direction
	tackle_sliding = slide
	tackle_braking = false
	tackle_duration = 0.81 if slide else 0.355
	tackle_pace = clampf(5.5 + maxf(0.0, velocity.dot(direction)) * 0.32, 5.5, 7.6) if slide else 2.45
	cooldown = 1.1 if slide else 0.53
	var clip:= ("Tacle_Glisse_" if slide else "Tacle_Debout_") + ("Gauche" if left_foot else "Droite")
	action(clip, tackle_duration)
func finish_tackle() -> void:
	tackle_braking = true
	cooldown = minf(cooldown, 0.37 if tackle_sliding else 0.095)
	if action_remaining > cooldown:
		if animation:
			animation.speed_scale *= action_remaining / cooldown
		action_remaining = cooldown
func tackle_motion() -> Vector3:
	heading = tackle_heading
	if tackle_braking:
		return Vector3.ZERO
	var t:= 1.0 - action_remaining / tackle_duration
	var decel:= smoothstep(0.08, 0.76, t) if tackle_sliding else smoothstep(0.12, 0.77, t)
	return heading * tackle_pace * (1.0 - decel)
func begin_keeper_save(point: Vector3, height: float, urgent:= true) -> void:
	if not keeper or keeper_recovery > 0.0 or action_remaining > 0 or keeper_grip: return
	var delta:=flat(point-position)
	var visual_face:=Vector3(sin(visual.rotation.y),0,cos(visual.rotation.y))
	heading=visual_face
	var lateral:=delta.dot(heading.cross(Vector3.UP))
	var clip:="Captation_Poitrine"
	var diving:=absf(lateral)>.65
	if diving:
		clip=("Plongeon_Gauche" if lateral<0 else "Plongeon_Droite")+("_Haut" if height>1.0 else "_Bas")
	elif height>1.70:clip="Sortie_Aerienne"
	elif height>1.3:clip="Arret_Haut"
	elif height<.85:clip="Arret_Bas"
	elif not urgent:clip="Sortie_Aerienne"
	keeper_save_origin=position
	keeper_save_elapsed=0
	keeper_save_duration=.58 if diving else .28
	# The authored dive is in-place; only this physical displacement moves the keeper.
	if diving:
		# The hands extend beyond the pelvis; take a shorter physical step so
		# the gloves finish at the intended interception, not beyond it.
		var side_dir:=heading.cross(Vector3.UP)
		keeper_save_offset=(side_dir*signf(lateral)*maxf(.16,absf(lateral)-.56)+heading*delta.dot(heading)*.32).limit_length(1.48)
	else:keeper_save_offset=delta.limit_length(.43)
	keeper_motion=Vector3.ZERO
	keeper_save_time=keeper_save_duration
	var duration:=1.38 if diving else (.86 if clip=="Arret_Bas" else 1.02)
	keeper_recovery=duration+.08
	action(clip,duration)

func keeper_catch(height: float) -> void:
	keeper_grip=true
	if action_remaining>.0 and keeper_recovery>.0:return
	keeper_save_time=0
	keeper_save_duration=0
	keeper_motion=Vector3.ZERO
	var clip:="Arret_Bas" if height<.45 else ("Arret_Haut" if height>1.3 else "Captation_Poitrine")
	var duration:=.86 if clip=="Arret_Bas" else 1.02
	keeper_recovery=duration
	action(clip,duration)

func keeper_hand(name_:String)->Vector3:
	if not is_instance_valid(keeper_rig):return global_position+heading*.5+Vector3.UP*1.1
	var id:=keeper_rig.find_bone(name_)
	if id<0:return global_position+heading*.5+Vector3.UP*1.1
	keeper_rig.force_update_all_bone_transforms()
	return keeper_rig.to_global(keeper_rig.get_bone_global_pose(id).origin)

func keeper_ball_anchor()->Vector3:
	var left:=keeper_hand("hand.L")
	var right:=keeper_hand("hand.R")
	var center:=(left+right)*.5
	if current_clip.contains("Plongeon") and action_remaining>.40:
		var lead:=left if current_clip.contains("Gauche") else right
		center=lead.lerp(center,(1.0-smoothstep(.42,.98,action_remaining))*.65)
	elif current_clip.ends_with("Relance_Main"):
		center=right
	center.y=maxf(.15,center.y)
	return center

func keeper_reach_ball(point:Vector3)->void:
	if not keeper_pose or not keeper_rig or keeper_grip or keeper_recovery<=0 or action_remaining<=0:return
	# During the reach window, orient the articulated arms towards the actual
	# moving ball. This changes joint angles only: the ball and body stay physical.
	if current_clip.contains("Plongeon") and keeper_save_elapsed>.72:return
	if keeper_save_elapsed>.82:return
	var local:=keeper_rig.to_local(point)
	local.y=maxf(.15,local.y)
	var right_shoulder:=keeper_pose.bone_position("upper_arm.R") as Vector3
	var left_shoulder:=keeper_pose.bone_position("upper_arm.L") as Vector3
	var near:=minf(right_shoulder.distance_to(local),left_shoulder.distance_to(local))
	if near>1.12:return
	var amount:=(1.0-smoothstep(.85,1.20,near))*smoothstep(0.0,.085,keeper_save_elapsed)
	if current_clip.contains("Plongeon"):
		var leading:=".L" if current_clip.contains("Gauche") else ".R"
		keeper_pose.arm_to(leading,local,amount)
		var other:=".R" if leading==".L" else ".L"
		keeper_pose.arm_to(other,local+Vector3(0,.12,-.08),amount*.44)
	else:
		keeper_pose.align_hands(local,amount)

func keeper_update_grip_pose()->void:
	if not keeper_grip or not keeper_pose or not keeper_rig:return
	if current_clip.ends_with("Relance_Main") or current_clip.ends_with("Degagement_Pied"):return
	if current_clip.contains("Plongeon") and action_remaining>.40:
		var leading:=".L" if current_clip.contains("Gauche") else ".R"
		var other:=".R" if leading==".L" else ".L"
		var anchor:Vector3=keeper_pose.bone_position("hand"+leading)
		keeper_pose.arm_to(other,anchor+Vector3(0,.12,-.08),.8)
	else:
		var center:Vector3=(keeper_pose.bone_position("hand.L")+keeper_pose.bone_position("hand.R"))*.5
		keeper_pose.align_hands(center,1.0)
	keeper_pose.floor_correct()

func keeper_can_touch(point:Vector3)->bool:
	if keeper_grip:return false
	if keeper_recovery>0 and action_remaining<=0:return false
	if keeper_recovery>0 and current_clip.contains("Plongeon") and keeper_save_elapsed>.72:return false
	var left:=keeper_hand("hand.L")
	var right:=keeper_hand("hand.R")
	var middle:=(left+right)*.5
	if minf(left.distance_to(point),minf(right.distance_to(point),middle.distance_to(point)))<=.43:return true
	# The low scoop is a short reach ahead of the boots, never behind the keeper.
	return current_clip.ends_with("Arret_Bas") and point.y<.40 and flat(point-position).length()<.70 and heading.dot(flat(point-position))>-.04 and keeper_save_elapsed>.08

func clear_keeper_action()->void:
	keeper_motion=Vector3.ZERO
	keeper_save_time=0
	keeper_recovery=0
	keeper_save_duration=0
	keeper_save_elapsed=0
	keeper_grip=false
func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
func steer(target: Vector3, speed: float, dt: float, carrying: bool) -> void:
	cooldown = maxf(0, cooldown - dt)
	keeper_recovery = maxf(0, keeper_recovery - dt)
	keeper_save_time = maxf(0, keeper_save_time - dt)
	action_remaining = maxf(0, action_remaining - dt)
	var wish:= flat(target).limit_length(1.0)
	intent = wish
	pace = speed
	if action_remaining <= 0.0:
		tackle_duration = 0.0
	var desired:= wish * speed * brain.speed_factor()
	if keeper and action_remaining>0 and keeper_recovery>0:
		keeper_save_elapsed+=dt
		if keeper_save_duration>0 and keeper_save_elapsed<=keeper_save_duration+dt:
			var t:=smoothstep(0.0,keeper_save_duration,keeper_save_elapsed)
			var point:=keeper_save_origin+keeper_save_offset*t
			desired=flat(point-position)/maxf(dt,.001)
		else:desired=Vector3.ZERO
		velocity.x=desired.x
		velocity.z=desired.z
	elif tackle_duration > 0.0:
		desired = tackle_motion()
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(heading.x, heading.z), 1.0 - exp(-32.0 * dt))
		velocity.x = desired.x
		velocity.z = desired.z
	else:
		if action_remaining > 0.0:
			desired *= 0.18
		elif wish.length() > 0.07 or(look_target.is_finite() and(keeper or defensive_stance)):
			var facing_ball:= look_target.is_finite() and(keeper or(defensive_stance and wish.length() < 0.8))
			var face:= flat(look_target - position).normalized() if facing_ball else wish.normalized()
			if face.length_squared() > 0.01: heading = face
			var drift:= flat(velocity)
			var body_heading:= heading
			if not facing_ball and drift.length_squared() > 4.0:
				var previous:= drift.normalized()
				var blend:= smoothstep(2.0, 5.0, drift.length()) * 0.7
				body_heading = heading.lerp(previous, blend)
				if body_heading.length_squared() < 0.04: body_heading = heading
			var turn:= lerpf(15.0, 8.0, clampf(drift.length() / 7.0, 0.0, 1.0)) if active else 10.0
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(body_heading.x, body_heading.z), 1.0 - exp(- dt * turn * float(brain.traits.turn)))
		var planar:= flat(velocity)
		var braking:= desired.length_squared() < 0.02 or planar.dot(desired) < 0.0
		var acceleration:= ((25.0 if braking else 18.5) if active else(19.0 if braking else 13.0)) * float(brain.traits.accel)
		if carrying and ball_wish.length()<.10 and wish.length()<.1:acceleration*=1.5
		var agility:= lerpf(0.88, 1.12, clampf(float(data.get("stats", { }).get("dribble", 70)) * 0.01, 0.0, 1.0))
		if planar.length() > 2.0 and desired.length() > 0.3 and planar.normalized().dot(desired.normalized()) < 0.55:
			acceleration *= agility
			desired *= lerpf(0.7, 0.9, clampf((planar.normalized().dot(desired.normalized()) + 1.0) * 0.5, 0.0, 1.0))
		planar = planar.move_toward(desired, dt * acceleration)
		velocity.x = planar.x
		velocity.z = planar.z
	velocity.y = -0.5 if is_on_floor() else velocity.y - dt * 9.81
	var before:= position
	move_and_slide()
	position.x = clampf(position.x, -33.5, 33.5)
	position.z = clampf(position.z, -51.8, 51.8)
	brain.exert(flat(velocity).length(), dt)
	if action_remaining > 0:
		gait_speed = flat(velocity).length()
		if keeper and animation:
			animation.advance(dt)
			keeper_update_grip_pose()
		return
	var actual_speed:= flat(position - before).length() / maxf(dt, 0.001)
	gait_speed = lerpf(gait_speed, actual_speed, 1.0 - exp(- dt * 18.0))
	var moving:= gait_speed
	var face_dir:= Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y))
	var planar_velocity:= flat(velocity)
	var sideways:= face_dir.cross(Vector3.UP).dot(planar_velocity)
	gait_active = moving > (0.2 if gait_active else 0.42)
	if not gait_active:
		idle_clock += dt
		if keeper: play("Maintien_Ballon" if keeper_grip else "Position_Gardien", .14)
		elif defensive_stance: play("Position_Defensive")
		else:
			if idle_clock > float(brain.traits.idle):
				idle_clock = 0.0
				idle_sequence += 1
			var idle:= "Idle_Naturel"
			if idle_sequence % 3 == 1:
				for c in animation.get_animation_list() if animation else []:
					if c.begins_with("Idle_Observation"): idle = c; break
			elif idle_sequence % 3 == 2:
				for c in animation.get_animation_list() if animation else []:
					if c.begins_with("Idle_Concentration"): idle = c; break
			play(idle, 0.22)
	else:
		idle_clock = 0.0
		var forward:= heading.dot(planar_velocity.normalized())
		var marking:= not carrying and look_target.is_finite() and(keeper or(defensive_stance and moving < 4.2))
		var shuffle:= current_clip.begins_with("Pas_Chasses")
		var lateral:= heading.cross(Vector3.UP).dot(planar_velocity.normalized())
		if marking and absf(lateral) > (0.46 if shuffle and keeper else (0.58 if keeper else (0.66 if shuffle else 0.79))):
			play("Pas_Chasses_Droite" if lateral > 0 else "Pas_Chasses_Gauche", 0.12)
		elif marking and forward < (- 0.37 if current_clip == "Reculer" else - 0.54):
			play("Reculer", 0.12)
		else:
			play(gait_clip(moving, carrying), 0.13)
	var cycling:= gait_active and gait_nominal(current_clip) > 0.0
	if animation:
		if cycling:
			var target_rate:= steps_per_second(moving, carrying)
			step_rate = lerpf(step_rate, target_rate, 1.0 - exp(- dt * 22.0)) if step_rate > 0 else target_rate
			animation.speed_scale = clampf(0.5 * step_rate * animation.current_animation_length, 0.44, 1.68)
		else:
			step_rate = 0.0
			animation.speed_scale = 1.0
	if motion:
		motion_clock += dt
		motion.clock = motion_clock
		var response:= 1.0 - exp(- dt * 12.0)
		motion.weight_move = lerpf(float(motion.weight_move), clampf(moving / 3.5, 0, 1), response)
		motion.weight_idle = (1.0 - float(motion.weight_move)) * (0.0 if keeper or defensive_stance else 1.0)
		motion.phase = fposmod(animation.current_animation_position / maxf(0.05, animation.current_animation_length), 1.0) if animation else 0.0
		var gaze:= clampf(heading.cross(flat(look_target - position).normalized()).y, -1, 1) if look_target.is_finite() else 0.0
		motion.glance = lerpf(float(motion.glance), gaze, response)
		var forward_speed:= maxf(0.0, face_dir.dot(planar_velocity))
		var drive:= clampf((actual_speed - moving) * 0.08, - 0.035, 0.058)
		motion.lean = lerpf(float(motion.lean), clampf(forward_speed * 0.021 + drive + (.035 if carrying and moving>.7 else 0.0), -0.035, 0.19) * float(brain.traits.lean), response)
		motion.bank = lerpf(float(motion.bank), clampf(sideways * 0.017 * float(brain.traits.sway), - 0.095, 0.095), response)
		motion.stride_angle = 0.0
		motion.foot_ik = cycling and not keeper and not current_clip.begins_with("Pas_Chasses") and current_clip!="Reculer"
		motion.travel = flat(position-before)/maxf(dt,.001)
		motion.step_rate = step_rate
		motion.ground_y = global_position.y
		motion.carrying = carrying
		motion.contact_ball = ball_focus if carrying else Vector3.INF
	if keeper and animation:
		animation.advance(dt)
		keeper_update_grip_pose()

func dribble_contact(point:Vector3,reach:float)->Dictionary:
	if not motion:return {}
	return motion.boot_contact(point,reach,0 if brain.traits.left else 1)
