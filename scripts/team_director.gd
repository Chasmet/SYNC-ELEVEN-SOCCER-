extends Node
class_name TeamDirector

# Training module: all twelve original GLBs. One ball, one contact authority.
signal selected(player: LabPlayer)
signal feedback(message: String)
const FORMATION := [
	Vector3(0,0,-49.0), Vector3(15,0,-17), Vector3(-15,0,-17),
	Vector3(6,0,-11), Vector3(-6,0,-11), Vector3(0,0,-17),
	Vector3(13,0,-31), Vector3(3,0,-23), Vector3(0,0,-37),
	Vector3(-1,0,-29), Vector3(-13,0,-30), Vector3(-7,0,-23)]
var actors: Array[LabPlayer] = []
var homes: Array[Vector3] = []
var roster: Array = []
var ball: LabFootball
var world: Node3D
var active: LabPlayer
var receiver: LabPlayer
var pending_receiver: LabPlayer
var flight := false
var pending_age := 0.0
var flight_age := 0.0
var passes_attempted := 0
var passes_completed := 0
var last_target := ""
var auto_switch := true
var support_enabled := true
var last_wall_pass := ""
var ai_tick := 0.0
var selected_marker: MeshInstance3D
var target_marker: MeshInstance3D

func setup(parent: Node3D, football: LabFootball) -> void:
	world = parent
	ball = football
	roster = JSON.parse_string(FileAccess.get_file_as_string("res://team/roster.json"))
	for i in roster.size():
		var p := LabPlayer.new()
		p.name = "Team_" + str(roster[i].id).replace("-","_")
		p.roster_data = roster[i]
		p.team_member = true
		p.ball = ball
		p.contact_enabled = false
		p.position = FORMATION[i]
		homes.append(FORMATION[i])
		world.add_child(p)
		p.received_ball.connect(_on_receive)
		actors.append(p)
	ball.struck.connect(_on_strike)
	selected_marker = marker(Color("#ffcd68"),0.36,0.42)
	target_marker = marker(Color("#68e2df"),0.32,0.38)
	target_marker.hide()
	select_actor(actors.back())

func marker(color: Color, inner: float, outer: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 24
	torus.ring_segments = 8
	mesh.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mesh)
	return mesh

func select_actor(p: LabPlayer) -> void:
	if not is_instance_valid(p) or p == active: return
	if is_instance_valid(active):
		active.motion = Vector2.ZERO
		active.sprint = false
		active.auto_chase = false
		active.contact_enabled = false
	active = p
	p.motion = Vector2.ZERO
	p.contact_enabled = true
	p.intended_facing = Vector3.ZERO
	selected.emit(p)
	feedback.emit("Contrôle : %s" % p.roster_data.name)

func switch_nearest() -> void:
	if flight:
		feedback.emit("Passe en cours • réception automatique")
		return
	var nearest: LabPlayer
	var best := INF
	for p in actors:
		if p == active: continue
		var d := p.flat(ball.position-p.position).length()
		if d < best:
			best = d
			nearest = p
	if nearest:
		select_actor(nearest)

func target_for_pass(aim: Vector3) -> LabPlayer:
	var best := -INF
	var found: LabPlayer
	var direction := active.flat(aim).normalized()
	if direction.is_zero_approx(): direction = active.direction
	for p in actors:
		if p == active or p.preview_mode: continue
		var d := active.flat(p.position-ball.position)
		var length := d.length()
		if length < 1.8 or length > 32.0: continue
		var facing := direction.dot(d.normalized())
		# Strongly favor stick direction, with distance and role as tie-breakers.
		var score := 3.2*facing - 0.075*length
		if p.roster_data.role == "GK": score -= 0.25
		if score > best:
			best = score
			found = p
	return found

func request_pass(aim: Vector3, through := false, forced: LabPlayer = null) -> bool:
	if flight or pending_receiver != null or not active.action.is_empty():
		feedback.emit("Attends le contact de balle")
		return false
	if active.flat(ball.position-active.position).length() > 1.65 or ball.position.y > 0.45:
		feedback.emit("Rapproche-toi du ballon avant de passer")
		return false
	var p := forced if is_instance_valid(forced) else target_for_pass(aim)
	if not p or p == active: return false
	var lead := p.flat(p.velocity)*0.27
	if through: lead += active.flat(p.direction)*1.5
	var target := p.position+lead
	var path := active.flat(target-ball.position)
	var dist := path.length()
	if dist < 1.2: return false
	var skill := float(active.roster_data.stats.passe)/100.0
	# Energy-based rolling approximation; reserve a low receiving speed.
	var speed := clampf(sqrt(3.2*3.2+2.0*1.35*dist)+dist*0.22,5.5,17.0)
	speed *= lerpf(0.94,1.06,skill)
	var clip := "Passe_Courte_Gauche" if str(active.roster_data.foot).begins_with("Gauche") else "Passe_Courte_Droite"
	pending_receiver = p
	pending_age = 0.0
	last_target = p.roster_data.name
	active.queue_action(clip,speed,0.10,0.0,"Passe vers "+last_target,path.normalized())
	if active.action.is_empty():
		pending_receiver = null
		return false
	feedback.emit("Passe préparée → "+last_target)
	return true

func _on_strike(_speed: float) -> void:
	if not is_instance_valid(pending_receiver) or not ball.last_hit_kind.begins_with("Passe vers "): return
	receiver = pending_receiver
	pending_receiver = null
	flight = true
	flight_age = 0.0
	passes_attempted += 1
	# A brief contact lock prevents the passer from immediately kicking twice.
	ball.free_timer = 0.23
	active.contact_enabled = false
	receiver.reception_mode = true
	receiver.contact_enabled = true
	feedback.emit("Vers "+str(receiver.roster_data.name))

func _on_receive(p: LabPlayer) -> void:
	if not flight or p != receiver: return
	passes_completed += 1
	flight = false
	receiver = null
	p.reception_mode = false
	p.motion = Vector2.ZERO
	if auto_switch: select_actor(p)
	feedback.emit("Contrôle réussi • %s" % p.roster_data.name)

func reset() -> void:
	flight = false
	pending_receiver = null
	receiver = null
	passes_completed = 0
	passes_attempted = 0
	for i in actors.size():
		actors[i].reception_mode = false
		actors[i].contact_enabled = false
		actors[i].motion = Vector2.ZERO
		actors[i].reset_at(homes[i])
	select_actor(actors.back())
	active.contact_enabled = true
	ball.reset_to(active.position+Vector3(0.13,0.12,-0.52))

func update_team(dt: float, human_input: Vector2, paused: bool) -> void:
	if not is_instance_valid(active): return
	selected_marker.position = active.position+Vector3(0,0.025,0)
	var target := receiver if flight else pending_receiver
	target_marker.visible = is_instance_valid(target)
	if target_marker.visible: target_marker.position = target.position+Vector3(0,0.025,0)
	if paused:
		for p in actors:
			p.motion = Vector2.ZERO
		return
	if is_instance_valid(pending_receiver):
		pending_age += dt
		if pending_age > 2.7 or active.action.is_empty():
			pending_receiver = null
			feedback.emit("Passe non frappée • rapproche-toi")
	if flight:
		flight_age += dt
		if flight_age > 9.0 or flight_age > 1.3 and ball.linear_velocity.length() < 0.25 and receiver.position.distance_to(ball.position) > 1.3:
			receiver.reception_mode = false
			receiver.contact_enabled = false
			receiver = null
			flight = false
			active.contact_enabled = true
			feedback.emit("Passe perdue • récupère le ballon")
	for p in actors:
		p.contact_enabled = (p == receiver if flight else p == active)
		if p == active:
			# Manual motion remains active during a pass. Contact authority does not.
			continue
		p.sprint = false
		p.assist = true
		p.auto_chase = false
		var desired := homes[actors.find(p)]
		if p == receiver and flight:
			# Intercept a real rolling ball using measured velocity, never parenting it.
			var dist := p.flat(ball.position-p.position).length()
			var lead := p.flat(ball.linear_velocity)*clampf(dist/9.0,0.05,0.48)
			desired = ball.position+lead
			if dist < 1.10: desired = ball.position
			p.sprint = dist > 5.0
		elif support_enabled:
			var shift := active.flat(ball.position-homes[11])
			shift.x = clampf(shift.x*0.22,-4.5,4.5)
			shift.z = clampf(shift.z*0.17,-4.0,4.0)
			desired += shift
			if p.roster_data.role == "GK":
				desired = Vector3(clampf(ball.position.x*0.10,-2.5,2.5),0,-49.0)
		var offset := p.flat(desired-p.position)
		# Separation limits crowding without forcibly moving teammates.
		var separation := Vector3.ZERO
		for other in actors:
			if p == other: continue
			var away := p.flat(p.position-other.position)
			var d := away.length()
			if d > 0.01 and d < 1.25: separation += away.normalized()*(1.25-d)
		var wish := offset+separation*0.9
		p.motion = Vector2(wish.x,wish.z).limit_length(1.0) if offset.length() > 0.55 else Vector2.ZERO
		p.intended_facing = p.flat(ball.position-p.position).normalized()
	# Do not assume possession while a pass is in flight.
	if flight: ball.controlled = false
