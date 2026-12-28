extends CharacterBody3D
class_name LabPlayer

var visual: Node3D
var model: Node3D
var anim: AnimationPlayer
var ball: LabFootball
var direction := Vector3(0,0,-1)
var motion := Vector2.ZERO
var sprint := false
var dribble := true
var assist := true
var possession := false
var auto_chase := false
var control_direction := Vector3(0,0,-1)
var profile: Dictionary = {}
var clips: Dictionary = {}
var current_clip := ""
var action: Dictionary = {}
var touch_timer := 0.0
var skeleton: Skeleton3D
var toe_ids: Array[int] = [-1,-1]
var toes: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var toes_valid := false
var facing := Vector3(0,0,-1)
var last_touch_foot := -1
var last_touch_age := 10.0
var gait_speed := 0.0
var using_authored_rig := false
var preview_mode := false
# Team controller grants exactly one foot-contact authority at a time.
var roster_data: Dictionary = {}
var team_member := false
var contact_enabled := true
var reception_mode := false
var speed_multiplier := 1.0
var intended_facing := Vector3.ZERO
var nameplate: Label3D
signal received_ball(player: LabPlayer)
signal animation_changed(clip: String)
signal action_feedback(message: String)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3 if team_member else 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.77
	cs.shape = cap
	cs.position.y = 0.885
	add_child(cs)
	visual = Node3D.new()
	add_child(visual)
	visual.rotation.y = PI
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/CHK-Ailier-Gauche-Attributs.json"))
	if data is Dictionary:
		profile = data
		for a in data.get("animations",[]):
			clips[a.name] = a
	var path := "res://team/players/CHK-Nohan-Sorel-Kit-V1.1.glb"
	if not roster_data.is_empty():
		path = "res://team/players/" + str(roster_data.file)
		speed_multiplier = lerpf(0.82,1.10, float(roster_data.stats.vitesse)/100.0)
	var packed = load(path)
	if packed is PackedScene:
		set_model(packed.instantiate(),false)
	if team_member:
		var kits = preload("res://team/club_kits.gd")
		kits.apply(model,"CHK","keeper" if roster_data.role == "GK" else "home",str(roster_data.nom),int(roster_data.number))
		nameplate = Label3D.new()
		nameplate.text = "%02d  %s" % [int(roster_data.number),str(roster_data.nom)]
		nameplate.position.y = 2.12
		nameplate.font_size = 34
		nameplate.pixel_size = 0.008
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate.outline_size = 8
		nameplate.no_depth_test = false
		nameplate.modulate = Color("#dce8e7")
		add_child(nameplate)

func set_model(node: Node3D, normalize: bool) -> void:
	if is_instance_valid(model):
		visual.remove_child(model)
		model.queue_free()
	model = node
	visual.add_child(model)
	if normalize:
		var bounds := AABB()
		var first := true
		for m in model.find_children("*","MeshInstance3D",true,false):
			if m.mesh == null:
				continue
			var tr: Transform3D = visual.global_transform.affine_inverse() * m.global_transform
			var a: AABB = tr * m.get_aabb()
			bounds = a if first else bounds.merge(a)
			first = false
		if not first and bounds.size.y > 0.001:
			var scale_factor := 1.8/bounds.size.y
			model.scale *= scale_factor
			model.position -= Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_factor
	anim = null
	skeleton = null
	toes_valid = false
	toe_ids = [-1,-1]
	var skels := model.find_children("*","Skeleton3D",true,false)
	if not skels.is_empty():
		skeleton = skels[0] as Skeleton3D
		toe_ids = [skeleton.find_bone("toe.L"),skeleton.find_bone("toe.R")]
	using_authored_rig = not normalize and toe_ids[0] >= 0 and toe_ids[1] >= 0
	var players := model.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		anim = players[0] as AnimationPlayer
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for name_ in anim.get_animation_list():
			var clip := anim.get_animation(name_)
			if clips.has(name_) and clips[name_].get("loop",false) or String(name_).begins_with("Idle") or name_ in ["Position_Gardien","Sprint","Course","Marche","Trot","Reculer","Pas_Chasses_Gauche","Pas_Chasses_Droite"]:
				clip.loop_mode = Animation.LOOP_LINEAR
	current_clip = ""
	action.clear()
	preview_mode = false
	play_clip("Idle_Naturel")

func animation_names() -> PackedStringArray:
	return anim.get_animation_list() if is_instance_valid(anim) else PackedStringArray()

func play_clip(clip: String, force := false) -> void:
	if not is_instance_valid(anim):
		current_clip = "Statique"
		return
	var actual := clip
	if not anim.has_animation(actual):
		var aliases := ["idle"] if clip.begins_with("Idle") else (["walk"] if clip == "Marche" else (["run","sprint","jog"] if clips.get(clip,{}).get("loop",false) else ["kick","shoot","pass"]))
		actual = ""
		for n in anim.get_animation_list():
			for alias in aliases:
				if String(n).to_lower().contains(alias):
					actual = n
					break
			if actual != "": break
		if actual == "" and clip in ["Passe_Courte_Droite","Passe_Courte_Gauche","Tir_Droit","Frappe_Puissante"] and anim.has_animation("Degagement_Pied"):
			actual = "Degagement_Pied"
		if actual == "": return
	if current_clip == actual and not force and anim.is_playing():
		return
	var phase := 0.0
	var old_gait: bool = clips.get(current_clip,{}).has("speed")
	if old_gait and clips.get(clip,{}).has("speed") and anim.current_animation_length > 0.0:
		phase = anim.current_animation_position / anim.current_animation_length
	anim.speed_scale = 1.0
	anim.play(actual,0.10 if force else 0.17,1.0)
	anim.advance(0.0)
	if phase > 0.0:
		anim.seek(phase*anim.current_animation_length,true)
	current_clip = actual
	animation_changed.emit(actual)

func preview(clip: String) -> void:
	action.clear()
	preview_mode = true
	play_clip(clip,true)

func stop_preview() -> void:
	preview_mode = false
	action.clear()
	play_clip("Idle_Naturel",true)

func reset_at(p: Vector3) -> void:
	position = p
	velocity = Vector3.ZERO
	direction = Vector3(0,0,-1)
	facing = direction
	control_direction = direction
	possession = false
	auto_chase = false
	visual.rotation.y = PI
	toes_valid = false
	touch_timer = 0
	stop_preview()

func queue_action(clip: String, speed: float, lift: float, spin: float, kind: String, aim := Vector3.ZERO) -> void:
	if not action.is_empty() or (team_member and not contact_enabled and speed > 0): return
	preview_mode = false
	var e: Dictionary = clips.get(clip,{})
	var kick_dir := aim.normalized() if aim.length_squared() > 0.1 else direction
	var foot := 0 if clip.ends_with("Gauche") else 1
	var range_: float = e.get("contact_forward",0.60 if speed > 12 else 0.45)
	var lateral: float = e.get("contact_side",-0.15 if foot == 0 else 0.15)
	# Align the roots to boot/ball contact position, not to an arbitrary radius.
	action = {"clip":clip,"phase":"approach" if speed > 0 else "strike","elapsed":0.0,"approach_time":0.0,"duration":e.get("duration",0.75),"speed":speed,"lift":lift,"spin":spin,"kind":kind,"hit":false,"aim":kick_dir,"foot":foot,"range":range_,"lateral":lateral}
	if speed > 0:
		if not is_instance_valid(ball) or flat(ball.global_position-global_position).length() > (1.65 if assist else 1.15) or ball.global_position.y-global_position.y > 0.45:
			action.clear()
			action_feedback.emit("Ballon trop loin • RÉCUPÉRER")
			return
	else:
		begin_strike()
	auto_chase = false
	action_feedback.emit("Préparation • "+kind if speed > 0 else kind)

func begin_strike() -> void:
	action.phase = "strike"
	action.elapsed = 0.0
	play_clip(action.clip,true)
	if is_instance_valid(anim) and anim.has_animation(current_clip):
		action.duration = anim.get_animation(current_clip).length
	toes_valid = false

func request_recovery() -> void:
	if not is_instance_valid(ball): return
	preview_mode = false
	action.clear()
	auto_chase = true
	action_feedback.emit("Récupération • course vers le ballon")

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func right_of(d: Vector3) -> Vector3:
	return Vector3(-d.z,0,d.x)

func sample_toes() -> Array[Vector3]:
	var result: Array[Vector3] = [global_position,global_position]
	if using_authored_rig:
		skeleton.force_update_all_bone_transforms()
		for i in range(2):
			result[i] = skeleton.global_transform * skeleton.get_bone_global_pose(toe_ids[i]).origin
	return result

func play_locomotion(actual: float, near_ball: bool) -> void:
	var clip := "Idle_Naturel"
	if actual > 0.18:
		if near_ball:
			clip = "Dribble_Controle" if actual < 2.9 else "Dribble_Pleine_Vitesse"
		elif actual < 1.9: clip = "Marche"
		elif actual < 3.3: clip = "Trot"
		elif actual < 5.2: clip = "Course"
		else: clip = "Sprint_Ailier"
	play_clip(clip)
	if is_instance_valid(anim):
		var nominal: float = clips.get(clip,{}).get("speed",0.0)
		anim.speed_scale = clampf(actual/nominal,0.32,1.45) if nominal > 0 else 1.0

func _physics_process(dt: float) -> void:
	var manual := motion.length() > 0.10
	if manual:
		preview_mode = false
		# The joystick overrides automatic recovery only when it gives a direction.
		auto_chase = false
	var wish := Vector3(motion.x,0,motion.y).limit_length(1.0)
	var dribble_intent := wish
	touch_timer = maxf(0,touch_timer-dt)
	last_touch_age += dt
	var offset := Vector3.ZERO
	var distance := 999.0
	var low := false
	if is_instance_valid(ball):
		offset = ball.global_position-global_position
		distance = flat(offset).length()
		low = offset.y < 0.33 and offset.y > -0.2
	var speed := (6.6 if sprint else 4.35)*speed_multiplier
	var close_ball := contact_enabled and low and ball.free_timer <= 0.0 and distance < 1.45
	possession = close_ball and (last_touch_age < 0.85 or distance < 0.65) and action.is_empty() and assist
	if auto_chase:
		var lead := flat(ball.linear_velocity)*clampf(distance/12.0,0.0,0.4)
		var chase := flat(offset)+lead
		wish = chase.normalized()
		speed = minf(6.7,maxf(0.0,(distance-0.44)*4.0))
		if low and distance < 0.62 and flat(ball.linear_velocity).length() < 1.0:
			auto_chase = false
			wish = Vector3.ZERO
			action_feedback.emit("Ballon à portée • dribble ou frappe")
	if reception_mode and contact_enabled and distance < 1.6:
		# Approach the rolling ball, then open the receiving foot toward its trajectory.
		if flat(offset).length() > 0.02:
			direction = flat(offset).normalized()
		if distance < 0.68:
			wish = Vector3.ZERO
			speed = 0.0
	elif not action.is_empty():
		if action.phase == "approach":
			action.approach_time += dt
			direction = action.aim
			var target_root: Vector3 = ball.global_position-direction*float(action.range)-right_of(direction)*float(action.lateral)
			var delta := flat(target_root-global_position)
			wish = delta.normalized()
			speed = minf(3.3,delta.length()*7.0)
			if delta.length() < 0.065 and flat(velocity).length() < 0.5 and facing.dot(direction) > 0.99:
				wish = Vector3.ZERO
				speed = 0.0
				begin_strike()
			elif action.approach_time > 0.85 or distance > 2.1 or not low:
				action.clear()
				action_feedback.emit("Appui manqué • rapproche-toi")
		else:
			speed = 0.0
			wish = Vector3.ZERO
	elif not manual and not preview_mode and assist and close_ball and last_touch_age < 0.95 and flat(ball.linear_velocity).length() > 0.45 and distance > 0.35:
		# Follow one last step to cushion a rolling ball when releasing the stick.
		direction = flat(offset).normalized()
		wish = direction
		speed = minf(3.4,maxf(0.35,flat(ball.linear_velocity).length()+(distance-0.4)*4.5))
	elif wish.length() > 0.1:
		direction = wish.normalized()
		if close_ball and assist:
			var forward := flat(offset).dot(direction)
			if distance < 1.15 and forward < distance*0.42 and distance > 0.30:
				# Step toward the loose ball before changing direction. The next
				# foot contact sends it along the stick direction.
				direction = flat(offset).normalized()
				wish = direction * minf(1.0,dribble_intent.length())
				speed = minf(2.0,maxf(0.3,(distance-0.3)*5.0))
			elif forward > -0.08:
				speed = minf(speed,4.4 if sprint else 2.8)
				# Slow only the running player until the next boot contact, never
				# draw the ball toward a target or attach it to the player.
				var bv := flat(ball.linear_velocity).dot(direction)
				if forward < 0.40:
					speed = minf(speed,maxf(0.10,bv-0.65))
				elif forward < 0.65:
					speed = minf(speed,maxf(0.55,bv+0.18))
				else:
					speed = minf(speed,maxf(1.0,bv+(forward-0.55)*5.0))
	if preview_mode: speed = 0.0
	if not intended_facing.is_zero_approx() and action.is_empty() and not manual and not reception_mode:
		direction = intended_facing.normalized()
	var target_angle := atan2(direction.x,direction.z)
	visual.rotation.y = lerp_angle(visual.rotation.y,target_angle,minf(1,dt*12.0))
	facing = Vector3(sin(visual.rotation.y),0,cos(visual.rotation.y))
	var target := wish*speed
	var accel := 17.0 if target.length() > flat(velocity).length() else 24.0
	velocity.x = move_toward(velocity.x,target.x,dt*accel)
	velocity.z = move_toward(velocity.z,target.z,dt*accel)
	velocity.y = -0.5 if is_on_floor() else velocity.y-9.81*dt
	move_and_slide()
	position.x = clampf(position.x,-33.5,33.5)
	position.z = clampf(position.z,-52.2,52.2)
	gait_speed = flat(velocity).length()
	if not preview_mode and (action.is_empty() or action.phase == "approach"):
		play_locomotion(maxf(gait_speed,0.65) if close_ball and manual and assist else gait_speed,close_ball and assist)
	if is_instance_valid(anim):
		anim.advance(dt)
	var now_toes := sample_toes()
	if reception_mode and contact_enabled and low and ball.free_timer <= 0 and distance < 0.85:
		var near := 999.0
		var point := global_position
		for i in range(2):
			var t: Vector3 = now_toes[i] if using_authored_rig else global_position+facing*0.22+right_of(facing)*(-0.15 if i == 0 else 0.15)+Vector3.UP*0.08
			if toes_valid and using_authored_rig:
				t = Geometry3D.get_closest_point_to_segment(ball.global_position,toes[i],t)
			if t.distance_to(ball.global_position) < near:
				near = t.distance_to(ball.global_position)
				point = t
		# The assisted control envelope is still a finite boot-volume near the player.
		if near < 0.29 or (assist and distance < 0.51 and offset.y < 0.26):
			var relative_speed := flat(ball.linear_velocity).length()
			if relative_speed < 13.0:
				ball.tap(flat(offset).normalized(),0.0,point,true)
				last_touch_age = 0.0
				touch_timer = 0.25
				possession = true
				reception_mode = false
				play_clip("Controle_Ballon_Droit",true)
				received_ball.emit(self)

	if not action.is_empty() and action.phase == "strike":
		action.elapsed += dt
		var progress: float = action.elapsed/maxf(0.01,action.duration)
		if action.speed > 0 and not action.hit and progress >= 0.48 and progress <= 0.74:
			var i: int = action.foot
			var contact: Vector3 = global_position+facing*(float(action.range)-0.09)+right_of(facing)*float(action.lateral)+Vector3.UP*0.09
			if using_authored_rig:
				contact = now_toes[i]
				if toes_valid:
					contact = Geometry3D.get_closest_point_to_segment(ball.global_position,toes[i],now_toes[i])
			var measured_contact := ball.global_position.distance_to(contact) <= (0.205 if assist else 0.165)
			# Shared rigs differ in boot geometry. A small swept foot envelope is
			# permitted only during the actual strike window and near the plant foot.
			if team_member and assist and not measured_contact:
				var boot := global_position+facing*(float(action.range)-0.07)+right_of(facing)*float(action.lateral)+Vector3.UP*0.10
				if ball.global_position.distance_to(boot) < 0.28:
					contact = boot
					measured_contact = true
			if measured_contact:
				action.hit = true
				possession = false
				last_touch_age = 10.0
				ball.last_contact_position = contact
				ball.launch(action.aim,action.speed,action.lift,action.spin,action.kind)
				action_feedback.emit("%s • %.0f km/h" % [action.kind,ball.last_hit_speed*3.6])
		if progress >= 1.0:
			if action.speed > 0 and not action.hit:
				action_feedback.emit("Frappe manquée • aucun contact")
			action.clear()
	elif action.is_empty() and not preview_mode and close_ball and touch_timer <= 0:
		var moving := manual and dribble_intent.length() > 0.1 and gait_speed > 0.075
		var toward := dribble_intent.normalized() if moving else flat(offset).normalized()
		var best := 999.0
		var foot := -1
		var contact := Vector3.ZERO
		for i in range(2):
			var t: Vector3 = now_toes[i] if using_authored_rig else global_position+facing*0.35+right_of(facing)*(-0.14 if i == 0 else 0.14)+Vector3.UP*0.08
			if using_authored_rig and toes_valid:
				t = Geometry3D.get_closest_point_to_segment(ball.global_position,toes[i],now_toes[i])
			var d := t.distance_to(ball.global_position)
			if d < best and (i != last_touch_foot or last_touch_age > 0.38):
				best = d
				foot = i
				contact = t
		var radius := 0.255 if assist else 0.17
		if foot >= 0 and best < radius and (moving and flat(offset).dot(facing) > -0.06 or not moving and flat(ball.linear_velocity).length() > 0.5):
			var target_speed := (4.65 if sprint else 3.05) * clampf(dribble_intent.length(),0.55,1.0) if moving else 0.0
			if moving and toward.dot(facing) < 0.42:
				target_speed *= 0.68
			ball.tap(toward,target_speed,contact,not moving)
			last_touch_foot = foot
			last_touch_age = 0
			touch_timer = 0.17 if sprint else 0.23
			possession = true
			if auto_chase:
				auto_chase = false
	if is_instance_valid(ball) and contact_enabled:
		ball.controlled = possession
	toes = now_toes
	toes_valid = true
