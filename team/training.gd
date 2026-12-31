extends Control
class_name TeamTraining

const ROSTER_PATH = "res://team/roster.json"
const BP=preload("res://scripts/touch_button.gd")
const FORMATION = [Vector3(0,0,47),Vector3(-12,0,24),Vector3(12,0,24),Vector3(0,0,13),Vector3(-12,0,3),Vector3(12,0,3)]
# Real roster, two balanced groups; an outfield player acts as second training goalkeeper.
const TEAMS = [[0,2,4,7,11,8],[1,3,5,9,10,6]]
var players: Array[TrainingPlayer]=[]
var selected: TrainingPlayer
var owner_player: TrainingPlayer
var receiver: TrainingPlayer
var last_kicker: TrainingPlayer
var pending: Dictionary={}
var ball: LabFootball
var world: Node3D
var camera: Camera3D
var joystick: LabJoystick
var status: Label
var scoreboard: Label
var possession: Label
var sprint: Button
var controls: VBoxContainer
var score: Array[int]=[0,0]
var passes: Array[int]=[0,0]
var interceptions: Array[int]=[0,0]
var match_time:=0.0
var restart_timer:=0.0
var restart_side:=0
var release_lock:=0.0
var hold_timer:=0.0
var assisted_switch:=true
var pressure:=false
var opposition_pressing:=true
var camera_mode:=0
var match_over:=false
var paused:=false
var keys: Dictionary={}
var chosen_pass: TrainingPlayer

func style(color: Color, radius:=13) -> StyleBoxFlat:
	var p:=StyleBoxFlat.new()
	p.bg_color=color
	p.set_corner_radius_all(radius)
	p.content_margin_left=12
	p.content_margin_right=12
	p.content_margin_top=5
	p.content_margin_bottom=5
	return p

func label(text_: String, font:=22, color:=Color("#eaf5ed")) -> Label:
	var l:=Label.new()
	l.text=text_
	l.add_theme_font_size_override("font_size",font)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return l

func button(text_: String, cb: Callable, accent:=false) -> Button:
	var b:Button=BP.new()
	b.text=text_
	b.custom_minimum_size=Vector2(100,62)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",20)
	b.add_theme_stylebox_override("normal",style(Color("#24776f") if accent else Color("#243946")))
	b.add_theme_stylebox_override("pressed",style(Color("#38958c")))
	b.add_theme_stylebox_override("hover",style(Color("#325664")))
	b.pressed.connect(cb)
	return b

func _ready() -> void:
	var bg:=ColorRect.new()
	bg.color=Color("#101e29")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var stack:=VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation",0)
	add_child(stack)
	var view:=SubViewportContainer.new()
	view.stretch=true
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(view)
	var vp:=SubViewport.new()
	vp.own_world_3d=true
	vp.size=Vector2i(720,1000)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_DISABLED
	view.add_child(vp)
	world=Node3D.new()
	vp.add_child(world)
	var pitch:=LabPitch.new()
	world.add_child(pitch)
	ball=LabFootball.new()
	world.add_child(ball)
	var roster: Array=JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	for t in range(2):
		for slot in range(6):
			var profile:Dictionary=roster[TEAMS[t][slot]]
			var p:=TrainingPlayer.new()
			var anchor:Vector3=FORMATION[slot] * (-1 if t==1 else 1)
			p.setup(profile,t,slot,anchor,slot==0)
			world.add_child(p)
			players.append(p)
	camera=Camera3D.new()
	camera.fov=52
	camera.far=190
	camera.current=true
	world.add_child(camera)
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",style(Color("#101e29"),0))
	stack.add_child(panel)
	controls=VBoxContainer.new()
	controls.add_theme_constant_override("separation",6)
	panel.add_child(controls)
	scoreboard=label("CHK  0 — 0  ROUGE",28)
	controls.add_child(scoreboard)
	possession=label("",20,Color("#8dded1"))
	controls.add_child(possession)
	status=label("Entraînement collectif • joue vers le haut",18,Color("#bccbd1"))
	status.clip_text=true
	controls.add_child(status)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	controls.add_child(row)
	joystick=LabJoystick.new()
	joystick.custom_minimum_size=Vector2(282,250)
	row.add_child(joystick)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	row.add_child(grid)
	for item in [["PASSE",user_pass],["TIR",user_shoot],["PROFONDEUR",user_through],["PRESSER",user_press],["CHANGER",switch_player]]:
		var b:=button(item[0],item[1],item[0]=="PASSE" or item[0]=="TIR")
		b.custom_minimum_size.y=77
		grid.add_child(b)
	sprint=button("SPRINT",func(): pass)
	sprint.toggle_mode=true
	grid.add_child(sprint)
	var tools:=HBoxContainer.new()
	controls.add_child(tools)
	tools.add_child(button("ACCUEIL",func(): get_tree().change_scene_to_file("res://Main.tscn")))
	tools.add_child(button("CAMÉRA",func(): camera_mode=(camera_mode+1)%2))
	tools.add_child(button("REJOUER",reset_match))
	var mode:=button("IA : ACTIVE",func(): pass)
	mode.toggle_mode=true
	mode.button_pressed=true
	mode.toggled.connect(func(on):
		opposition_pressing=on
		mode.text="IA : ACTIVE" if on else "IA : CALME"
		status.text="Pressing adverse" if on else "Exercice de conservation • pressing réduit")
	tools.add_child(mode)
	reset_match()

func flat(v: Vector3) -> Vector3: return Vector3(v.x,0,v.z)
func side(team: int) -> float: return -1.0 if team==0 else 1.0

func set_selected(p: TrainingPlayer) -> void:
	if not is_instance_valid(p) or p.team!=0: return
	if is_instance_valid(selected): selected.active=false
	selected=p
	selected.active=true

func kickoff(t: int) -> void:
	for p in players: p.reset_player()
	var p:=players[t*6+4]
	p.position=Vector3(0,0,0.55 if t==0 else -0.55)
	owner_player=p
	receiver=null
	last_kicker=null
	pending.clear()
	release_lock=0.0
	hold_timer=0.0
	ball.reset_to(Vector3(0,0.12,0))
	ball.free_timer=0
	if t==0: set_selected(p)
	else: set_selected(players[4])
	camera.position=selected.position+Vector3(0,18,16)
	camera.look_at(selected.position+Vector3(0,0,-4))
	status.text="Coup d'envoi • "+("CHK" if t==0 else "ROUGE")

func reset_match() -> void:
	score=[0,0]
	passes=[0,0]
	interceptions=[0,0]
	match_time=0
	restart_timer=0
	match_over=false
	kickoff(0)

func closest(t: int, point: Vector3, include_keeper:=false, omit: TrainingPlayer=null) -> TrainingPlayer:
	var best: TrainingPlayer
	var dist:=INF
	for p in players:
		if p.team!=t or p==omit or (p.keeper and not include_keeper): continue
		var d:=flat(p.position-point).length_squared()
		if d<dist:
			dist=d
			best=p
	return best

func pass_target(p: TrainingPlayer, through:=false) -> TrainingPlayer:
	var best: TrainingPlayer
	var best_value:=-INF
	var aimed:=p.heading
	if p==selected and joystick.value.length()>0.2: aimed=Vector3(joystick.value.x,0,joystick.value.y).normalized()
	for other in players:
		if other.team!=p.team or other==p: continue
		var delta:=flat(other.position-p.position)
		var d:=delta.length()
		if d<1.8: continue
		var rival:=closest(1-p.team,other.position,true)
		var space:=flat(rival.position-other.position).length() if rival else 7.0
		var value:=aimed.dot(delta.normalized())*5.0 - absf(d-12.0)*0.12 + minf(space,7.0)*0.55
		value+=delta.z*side(p.team)*0.07
		if through: value+=delta.z*side(p.team)*0.25
		if other.keeper: value-=3
		# Penalize blocked passing lanes.
		for e in players:
			if e.team!=p.team:
				var lane:=Geometry3D.get_closest_point_to_segment(e.position,p.position,other.position)
				if flat(e.position-lane).length()<1.25: value-=2.2
		if value>best_value:
			best_value=value
			best=other
	return best

func queue_kick(p: TrainingPlayer, target: Vector3, strength: float, lift: float, typ: String, rec: TrainingPlayer=null) -> bool:
	if owner_player!=p or not pending.is_empty() or p.cooldown>0: return false
	var direction:=flat(target-ball.position).normalized()
	if direction.length()<0.1: return false
	p.heading=direction
	p.visual.rotation.y=atan2(direction.x,direction.z)
	p.action("Tir_Droit" if typ=="Tir" else ("Degagement_Pied" if p.keeper else "Passe_Courte_Droite"),0.36)
	pending={"p":p,"timer":0.16,"dir":direction,"speed":strength,"lift":lift,"kind":typ,"rec":rec}
	status.text=typ+" • "+str(p.data.nom)
	return true

func do_pass(p: TrainingPlayer, through:=false) -> void:
	var target:=pass_target(p,through)
	if not target: return
	var lead:=flat(target.velocity)*0.5
	if through: lead+=Vector3(0,0,side(p.team)*3.2)
	var point:=target.position+lead
	var d:=flat(point-ball.position).length()
	queue_kick(p,point,clampf(4.5+d*0.52,7,19),0.11 if not through else 0.34,"Profondeur" if through else "Passe",target)

func user_pass() -> void:
	if selected==owner_player: do_pass(selected)
	else: status.text="Sans ballon • PRESSE ou CHANGE"
func user_through() -> void:
	if selected==owner_player: do_pass(selected,true)
	else: status.text="Prends le ballon avant de lancer"
func user_shoot() -> void:
	if selected==owner_player:
		var goal:=Vector3(clampf(selected.position.x*0.10,-2.5,2.5),0,-52.7)
		var d:=flat(goal-ball.position).length()
		queue_kick(selected,goal,clampf(15+d*0.22,17,28),clampf(d*0.065,0.5,3.8),"Tir")
	else: user_press()
func user_press() -> void:
	pressure=true
	if selected!=owner_player: status.text="Pressing • approche et intercepte"
func switch_player() -> void:
	var p:=closest(0,ball.position,true,selected)
	if owner_player and owner_player.team==0: p=owner_player
	elif receiver and receiver.team==0: p=receiver
	set_selected(p)
	pressure=false

func handle_kick(dt: float) -> void:
	if pending.is_empty(): return
	pending.timer-=dt
	if pending.timer>0: return
	var p:TrainingPlayer=pending.p
	if owner_player==p and flat(p.position-ball.position).length()<1.15 and ball.position.y<0.65:
		ball.launch(pending.dir,pending.speed,pending.lift,0.0,pending.kind)
		receiver=pending.rec
		last_kicker=p
		p.cooldown=0.7
		owner_player=null
		release_lock=0.24
		hold_timer=0.0
		# On a pass the user takes over the intended receiver.
		if receiver and receiver.team==0 and p==selected: set_selected(receiver)
	else: status.text="Contact manqué"
	pending.clear()

func choose_owner(dt: float) -> void:
	release_lock=maxf(0,release_lock-dt)
	if ball.reset_requested: return
	if owner_player:
		if not ball.can_control(owner_player.global_position):
			owner_player=null
			ball.controlled=false
			hold_timer=0.0
		else:
			hold_timer+=dt
			return
	if release_lock>0 or ball.reset_requested or ball.position.y>LabFootball.CONTROL_HEIGHT: return
	var winner:TrainingPlayer
	var best:=0.76
	for p in players:
		if p.cooldown>0: continue
		var d:=flat(p.position-ball.position).length()
		if d<best and flat(ball.linear_velocity-p.velocity).length()<13.0:
			best=d
			winner=p
	if winner:
		if last_kicker and winner!=last_kicker:
			if last_kicker.team==winner.team: passes[winner.team]+=1
			else: interceptions[winner.team]+=1
		owner_player=winner
		receiver=null
		last_kicker=null
		hold_timer=0
		ball.tap(winner.heading,0.0,ball.position,true)
		ball.free_timer=0
		if winner.team==0 and assisted_switch: set_selected(winner)
		status.text="Contrôle • "+str(winner.data.nom)

func dribble(dt: float) -> void:
	if not owner_player:
		ball.controlled=false
		return
	var p:=owner_player
	if not pending.is_empty():
		ball.cushion(p.global_position,dt)
		return
	var body_heading := Vector3(sin(p.visual.rotation.y),0,cos(p.visual.rotation.y))
	if not ball.guide(p.global_position,body_heading,p.velocity,dt):
		# A reset is pending immediately after kick-off, not a loss of possession.
		if not ball.reset_requested:
			owner_player=null
			ball.controlled=false
			hold_timer=0.0
		return
	# Physical interception only at close range. No teleportation of the ball.
	if hold_timer>0.38 and (opposition_pressing or p.team==1):
		var opp:=closest(1-p.team,ball.position,true)
		if opp and flat(opp.position-ball.position).length()<0.55 and opp.cooldown<=0:
			interceptions[opp.team]+=1
			p.cooldown=0.68
			owner_player=opp
			hold_timer=0
			ball.tap(opp.heading,0,ball.position,true)
			if opp.team==0: set_selected(opp)
			status.text="Interception • "+str(opp.data.nom)

func ai_target(p: TrainingPlayer, attacker: TrainingPlayer) -> Vector3:
	var bp:=ball.position
	if p.keeper:
		var z:=side(1-p.team)*47.0
		if absf(bp.z-z)<9.0 and absf(bp.x)<11.0 and not owner_player: return bp
		return Vector3(clampf(bp.x*0.17,-3.0,3.0),0,z)
	if p==receiver or (not owner_player and attacker==p): return bp+flat(ball.linear_velocity)*0.25
	if owner_player==p:
		return Vector3(clampf(p.position.x*0.86,-20,20),0,side(p.team)*48)
	if owner_player and owner_player.team!=p.team and attacker==p and (opposition_pressing or p.team==0): return bp
	var offset:=clampf(bp.z*0.55,-21,21)
	var follow_x:=clampf(bp.x*0.22,-7,7)
	var target:=p.home+Vector3(follow_x,0,offset)
	if owner_player and owner_player.team==p.team:
		target.z+=side(p.team)*5
		if p.slot>=4: target.z=clampf(bp.z+side(p.team)*10,-45,45)
	# Avoid teammates and open lanes rather than everyone chasing the ball.
	for other in players:
		if other==p: continue
		var delta:=flat(p.position-other.position)
		if delta.length_squared()<5 and delta.length_squared()>0.02: target+=delta.normalized()*2.2
	target.x=clampf(target.x,-29,29)
	target.z=clampf(target.z,-47,47)
	return target

func keyboard_move() -> Vector2:
	var m:=joystick.value
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_UP): m.y-=1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): m.y+=1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_LEFT): m.x-=1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): m.x+=1
	return m.limit_length()
func tapped(k: int)->bool:
	var now:=Input.is_physical_key_pressed(k)
	var prev:bool=keys.get(k,false)
	keys[k]=now
	return now and not prev

func _physics_process(dt: float) -> void:
	if players.is_empty() or match_over: return
	if restart_timer>0:
		restart_timer-=dt
		if restart_timer<=0: kickoff(restart_side)
		return
	match_time+=dt
	if match_time>=300:
		match_over=true
		status.text="FIN • "+("CHK gagne" if score[0]>score[1] else ("ROUGE gagne" if score[1]>score[0] else "Match nul"))
		return
	if tapped(KEY_E): user_pass()
	if tapped(KEY_SPACE): user_shoot()
	if tapped(KEY_C): user_through()
	if tapped(KEY_R): user_press()
	if tapped(KEY_TAB): switch_player()
	var m:=keyboard_move()
	if m.length()>0.12: pressure=false
	var attack0:=closest(0,ball.position)
	var attack1:=closest(1,ball.position)
	for p in players:
		var speed:=lerpf(4.1,6.6,float(p.data.stats.vitesse)/100.0)
		var wish:=Vector3.ZERO
		if p==selected:
			wish=Vector3(m.x,0,m.y)
			if pressure and owner_player!=p:
				wish=flat(ball.position+flat(ball.linear_velocity)*0.2-p.position).limit_length(1.0)
				speed=6.6
			elif receiver==p and m.length()<0.1: wish=flat(ball.position+flat(ball.linear_velocity)*0.36-p.position).limit_length(1.0)
			if sprint.button_pressed or Input.is_physical_key_pressed(KEY_SHIFT): speed=6.7
			else: speed=minf(speed,4.2)
		else:
			var target:=ai_target(p,attack0 if p.team==0 else attack1)
			wish=flat(target-p.position).limit_length(1.0)
			if flat(target-p.position).length()<0.35: wish=Vector3.ZERO
		if p==owner_player:
			speed=minf(speed,(5.1 if sprint.button_pressed or Input.is_physical_key_pressed(KEY_SHIFT) else 3.65) if p==selected else 3.2)
			if not wish.is_zero_approx() and p.heading.dot(wish.normalized())<0.35:
				speed*=0.68
		p.steer(wish,speed,dt,p==owner_player)
	handle_kick(dt)
	choose_owner(dt)
	dribble(dt)
	if owner_player and owner_player!=selected and pending.is_empty() and hold_timer>0.63:
		var p:=owner_player
		var dgoal:=absf(p.position.z-side(p.team)*52.5)
		var opp:=closest(1-p.team,p.position,true)
		if dgoal<17 and absf(p.position.x)<13:
			queue_kick(p,Vector3(0,0,side(p.team)*53),22,1.0,"Tir")
		elif p.keeper or hold_timer>2.3 or (opp and flat(opp.position-p.position).length()<3.0): do_pass(p)
	var bp:=ball.position
	if absf(bp.z)>52.5+LabFootball.RADIUS and absf(bp.x)<3.66-LabFootball.RADIUS and bp.y<2.44-LabFootball.RADIUS:
		var t:=0 if bp.z<0 else 1
		score[t]+=1
		status.text="BUT • "+("CHK" if t==0 else "ROUGE")
		restart_side=1-t
		restart_timer=1.6
		owner_player=null
		pending.clear()
	elif absf(bp.x)>35 or absf(bp.z)>55 or bp.y< -1.0:
		status.text="Hors terrain • remise en jeu"
		restart_side=1-last_kicker.team if last_kicker else (1-owner_player.team if owner_player else 0)
		restart_timer=0.8
		owner_player=null
		pending.clear()
	update_hud()
	if owner_player==selected and pending.is_empty():
		chosen_pass=pass_target(selected)
	else: chosen_pass=receiver
	for p in players:
		p.label3d.visible=p==selected or p==owner_player or p==chosen_pass

func update_hud() -> void:
	scoreboard.text="CHK  %d — %d  ROUGE     %02d:%02d" % [score[0],score[1],int(match_time)/60,int(match_time)%60]
	possession.text="%s  •  %s  |  Passes %d  •  Interceptions %d" % [selected.data.nom,"Ballon" if selected==owner_player else "Sans ballon",passes[0],interceptions[0]]

func _process(dt: float) -> void:
	if not is_instance_valid(selected) or not is_instance_valid(camera): return
	var center:=selected.position+flat(ball.position-selected.position).limit_length(8.0)*0.25
	var desired:=center+Vector3(0,17,15) if camera_mode==0 else center+Vector3(0,29,25)
	camera.position=camera.position.lerp(desired,minf(1.0,dt*5.0))
	camera.look_at(center+Vector3(0,0,-4.5))

