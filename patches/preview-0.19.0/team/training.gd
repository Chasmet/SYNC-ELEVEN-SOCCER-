extends Control
class_name TeamTraining
const ROSTER_PATH = "res://team/roster.json"
const BP = preload("res://scripts/touch_button.gd")
const FORMATION = [Vector3(0, 0, 47), Vector3(-12, 0, 24), Vector3(12, 0, 24), Vector3(0, 0, 13), Vector3(-12, 0, 3), Vector3(12, 0, 3)]
const TEAMS = [[0, 2, 4, 7, 11, 8], [1, 3, 5, 9, 10, 6]]
var players: Array [TrainingPlayer] = []
var selected: TrainingPlayer
var owner_player: TrainingPlayer
var receiver: TrainingPlayer
var last_kicker: TrainingPlayer
var restarts:= preload("res://team/restarts.gd").new()
var last_touch_side:= 0
var recorded_ball:= Vector3.INF
var active_seconds:= 0.0
var last_side:= 0
var match_shots: Array [int] = [0, 0]
var time_on_ball: Array [float] = [0.0, 0.0]
var last_steer:= Vector3.ZERO
var camera_flow:= 0.0
var pending: Dictionary = { }
var ball: LabFootball
var sound_desk
var world: Node3D
var camera: Camera3D
var joystick: LabJoystick
var status: Label
var scoreboard: Label
var possession: Label
const Pad = preload("res://team/match_pad.gd")
var pad:= Pad.new()
var duels:= preload("res://team/duel.gd").new()
var ai_duels:= preload("res://team/duel.gd").new()
var tactics:= preload("res://team/match_tactics.gd").new()
var keeper_holding: TrainingPlayer
var keeper_hold_age:= 0.0
var save_count: Array [int] = [0, 0]
var keeper_contact_lock:= 0.0
var ai_action_delay:= 0.0
var official: Node3D
var official_anim: AnimationPlayer
var official_clip:= ""
var official_velocity:= Vector3.ZERO
var official_signal_time:= 0.0
var referee:= preload("res://team/referee_brain.gd").new()
var foul_pause:= 0.0
var foul_grace:= 0.0
var foul_count: Array [int] = [0, 0]
var foul_player: TrainingPlayer
var foul_spot:= Vector3.ZERO
var caution_count: Dictionary = { }
var previous_owner: TrainingPlayer
var view: SubViewportContainer
var pause_button: Button
var original_canvas:= Vector2i.ZERO
var original_orientation:= 0
var buffer_action:= -1
var buffer_time:= 0.0
var buffer_force:= 0.0
var buffer_variant := "simple"
var combination_runner: TrainingPlayer
var combination_time := 0.0
var buffer_recipient: TrainingPlayer
var switch_delay:= 0.0
var flight_seconds:= 0.0
var pass_aim:= Vector3.ZERO
var last_target_update:= 0.0
var pause_info: Label
var ball_shadow: MeshInstance3D
var at_kickoff:= false
var score: Array [int] = [0, 0]
var passes: Array [int] = [0, 0]
var interceptions: Array [int] = [0, 0]
var match_time:= 0.0
var restart_timer:= 0.0
var restart_side:= 0
var release_lock:= 0.0
var hold_timer:= 0.0
var assisted_switch:= true
var pressure:= false
var opposition_pressing:= true
const CameraDirector = preload("res://team/match_camera.gd")
var camera_director:= CameraDirector.new()
var camera_settings: Control
var camera_choices: OptionButton
var camera_desc: Label
var camera_zoom: HSlider
var camera_height: HSlider
var skip_replay_button: Button
var camera_paused_ball:= false
var paused_ball_velocity:= Vector3.ZERO
var paused_ball_spin:= Vector3.ZERO
var paused_animation_speeds:= PackedFloat32Array()
var replay_frames: Array = []
var replay_clock:= 0.0
var replay_sample:= 0.0
var replay_active:= false
var replay_time:= 0.0
var replay_goal_sign:= 1.0
const REPLAY_STEP:= 0.05
const REPLAY_SECONDS:= 4.0
var match_over:= false
var paused:= false
var keys: Dictionary = { }
var chosen_pass: TrainingPlayer
var roster_size = 6
var career_mode = false
var career_state: Node
var team_names = ["CHK", "ROUGE"]
var stadium: SoccerStadium
var finish_button: Button
func style(color: Color, radius:= 13) -> StyleBoxFlat:
	var p:= StyleBoxFlat.new()
	p.bg_color = color
	p.set_corner_radius_all(radius)
	p.content_margin_left = 12
	p.content_margin_right = 12
	p.content_margin_top = 5
	p.content_margin_bottom = 5
	return p
func label(text_: String, font:= 22, color:= Color("#eaf5ed")) -> Label:
	var l:= Label.new()
	l.text = text_
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
func button(text_: String, cb: Callable, accent:= false) -> Button:
	var b: Button = BP.new()
	b.text = text_
	b.custom_minimum_size = Vector2(100, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", style(Color("#24776f") if accent else Color("#243946")))
	b.add_theme_stylebox_override("pressed", style(Color("#38958c")))
	b.add_theme_stylebox_override("hover", style(Color("#325664")))
	b.pressed.connect(cb)
	return b
func _ready() -> void:
	career_state = get_node("/root/Career")
	sound_desk = get_node("/root/StadiumSound")
	var bg:= ColorRect.new()
	bg.color = Color("#101e29")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	original_canvas = get_window().content_scale_size
	get_window().content_scale_size = Vector2i(720, 720)
	if OS.has_feature("android"):
		original_orientation = DisplayServer.screen_get_orientation()
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	view = SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(resize_field)
	var vp:= SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(720, 1000)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X if get_node("/root/Preferences").msaa else Viewport.MSAA_DISABLED
	view.add_child(vp)
	resize_field()
	world = Node3D.new()
	vp.add_child(world)
	career_mode = not career_state.active_match.is_empty()
	if career_mode:
		stadium = SoccerStadium.new()
		stadium.variant = int(career_state.active_match.venue)
		stadium.tint = Color.html(career_state.clubs [career_state.active_match.real_home].kits.home [0])
		world.add_child(stadium)
	else:
		var pitch:= LabPitch.new()
		world.add_child(pitch)
	ball = LabFootball.new()
	if career_mode:
		var variant:= absi(str(career_state.active_match.home + career_state.active_match.away + str(career_state.active_match.venue)).hash()) % 4
		ball.visual_path = ["res://team/balls/BA-01-Classique-Anime-V1.0.glb", "res://team/balls/BA-02-Azur-Anime-V1.0.glb", "res://team/balls/BA-03-Hiver-Anime-V1.0.glb", "res://team/balls/BA-04-Orbite-Anime-V1.0.glb"] [variant]
	world.add_child(ball)
	for visual_node in ball.get_children():
		if visual_node is Node3D and not visual_node is CollisionShape3D: visual_node.scale *= 1.24
	ball_shadow = MeshInstance3D.new()
	var disc:= CylinderMesh.new()
	disc.height = 0.004
	disc.top_radius = 0.165
	disc.bottom_radius = 0.165
	disc.radial_segments = 18
	ball_shadow.mesh = disc
	var ink:= StandardMaterial3D.new()
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.012, 0.035, 0.038, 0.61)
	ball_shadow.material_override = ink
	ball_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ball_shadow)
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	var profiles = []
	var formation: Array = FORMATION
	if career_mode:
		roster_size = 11
		formation = [Vector3(0, 0, 47), Vector3(23, 0, 30), Vector3(7, 0, 34), Vector3(-7, 0, 34), Vector3(-23, 0, 30), Vector3(0, 0, 22), Vector3(24, 0, 8), Vector3(0, 0, 14), Vector3(0, 0, 2), Vector3(-8, 0, 8), Vector3(-24, 0, 8)]
		var home: Dictionary = career_state.clubs [career_state.active_match.home]
		var away: Dictionary = career_state.clubs [career_state.active_match.away]
		team_names = [home.short, away.short]
		var kits = [home.kits.home.duplicate(), away.kits.away.duplicate()]
		var hcol = Color.html(kits [0] [0])
		var best_contrast:= -1.0
		for alt in [away.kits.away, away.kits.home, away.kits.third]:
			var a_color = Color.html(alt [0])
			var contrast:= absf(hcol.get_luminance() - a_color.get_luminance()) + Vector3(hcol.r - a_color.r, hcol.g - a_color.g, hcol.b - a_color.b).length() * 0.32
			if contrast > best_contrast:
				kits [1] = alt.duplicate()
				best_contrast = contrast
		if Color.html(kits [1] [0]).get_luminance() > 0.66:
			kits [1] [1] = kits [1] [0]
			kits [1] [2] = kits [1] [0]
		for t in range(2):
			var club: Dictionary = home if t == 0 else away
			var list: Array = career_state.squad(club.id).slice(0, 11)
			for i in range(11):
				list [i] ["kit"] = (club.kits.keeper if t == 0 else ["8e37b5", "17212a", "8e37b5", "301844", "e8d5fa", "161d25", "d8b7ed", "ffffff"]) if i == 0 else kits [t]
				list [i] ["crest"] = club.id
			profiles.append(list)
	else:
		for t in range(2):
			var list = []
			for i in TEAMS [t]: list.append(roster [i])
			profiles.append(list)
	for t in range(2):
		for slot in range(roster_size):
			var profile: Dictionary = profiles [t] [slot]
			var p:= TrainingPlayer.new()
			var anchor: Vector3 = formation [slot] * (-1 if t == 1 else 1)
			if career_mode and profile.role == "LM": anchor = Vector3(-20, 0, 19) * (-1 if t == 1 else 1)
			p.setup(profile, t, slot, anchor, slot == 0)
			world.add_child(p)
			players.append(p)
	if career_mode: spawn_official()
	camera = Camera3D.new()
	camera.fov = 74
	camera.near = 0.15
	camera_director.read_settings()
	camera.far = 240
	camera.current = true
	world.add_child(camera)
	joystick = LabJoystick.new()
	joystick.hide()
	add_child(joystick)
	scoreboard = label("", 22)
	possession = label("", 17, Color("#87ffe3"))
	status = label("", 18)
	for l in [scoreboard, possession, status]:
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_stylebox_override("normal", style(Color(0.018, 0.075, 0.115, 0.86), 9))
		add_child(l)
	pause_button = button("Ⅱ   Caméra", open_camera_settings)
	add_child(pause_button)
	skip_replay_button = button("Passer le ralenti", skip_replay, true)
	skip_replay_button.hide()
	add_child(skip_replay_button)
	finish_button = button("Retour au club" if career_mode else "Rejouer", leave_game if career_mode else reset_match, true)
	finish_button.hide()
	add_child(finish_button)
	pad.game = self
	add_child(pad)
	build_camera_settings()
	reset_match()
	update_hud()
	var broadcast:= preload("res://ui/broadcast.gd").new()
	add_child(broadcast)
	broadcast.setup(self)
	start_presentation()
func resize_field() -> void:
	if not is_instance_valid(view): return
	view.offset_bottom = - minf(338, size.y * 0.32) if size.y > size.x * 1.14 else 0.0
	if camera: camera_director.initialized = false
func _exit_tree() -> void:
	if is_instance_valid(sound_desk) and sound_desk.is_inside_tree(): sound_desk.call_deferred("enter_menu")
	if original_canvas != Vector2i.ZERO and get_window(): get_window().content_scale_size = original_canvas
	if OS.has_feature("android"): DisplayServer.screen_set_orientation(original_orientation)
func leave_game() -> void:
	career_state.active_match.clear()
	get_tree().change_scene_to_file("res://career/career.tscn" if career_mode else "res://Main.tscn")
func _notification(what: int) -> void:
	if not is_node_ready() or not is_instance_valid(camera_settings): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pad.reset_inputs()
		if not paused and not replay_active and not match_over: open_camera_settings()
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if replay_active: skip_replay()
		elif match_over: leave_game()
		elif paused: close_camera_settings()
		else: open_camera_settings()
		get_viewport().set_input_as_handled()
func flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func side(team: int) -> float: return -1.0 if team == 0 else 1.0
func set_selected(p: TrainingPlayer) -> void:
	if not is_instance_valid(p) or p.team != 0: return
	if p != selected and is_instance_valid(pad): pad.cancel_attack()
	if is_instance_valid(selected): selected.active = false
	selected = p
	selected.active = true
func kickoff(t: int) -> void:
	restarts.reset()
	last_touch_side = t
	last_side = t
	recorded_ball = Vector3.INF
	last_steer = Vector3.ZERO
	camera_flow = side(t)
	duels.reset()
	ai_duels.reset()
	tactics.reset()
	combination_runner = null
	combination_time = 0.0
	referee.reset()
	foul_pause = 0.0
	foul_grace = 0.0
	foul_player = null
	previous_owner = null
	for p in players: p.brain.reset_possession()
	keeper_holding = null
	keeper_hold_age = 0.0
	keeper_contact_lock = 0.0
	ai_action_delay = 0.0
	if official:
		official.position = Vector3(9, 0, 9 if t == 0 else -9)
		official_velocity = Vector3.ZERO
		official_signal("Arbitre_Sifflet", 0.75)
	pad.reset_inputs()
	clear_buffer()
	chosen_pass = null
	flight_seconds = 0.0
	switch_delay = 0.0
	last_target_update = 0
	for p in players: p.reset_player()
	var p:= players [t * roster_size + (8 if career_mode else 4)]
	p.position = Vector3(0, 0, 0.55 if t == 0 else -0.55)
	owner_player = p
	receiver = null
	last_kicker = null
	pending.clear()
	release_lock = 0.0
	hold_timer = 0.0
	ball.reset_to(Vector3(0, 0.12, 0))
	ball.position = ball.reset_position
	ball.linear_velocity = Vector3.ZERO
	at_kickoff = t == 0
	ball.free_timer = 0
	for rival in players:
		if rival.team != t and flat(rival.position).length() < 9.25:
			rival.position = rival.position.normalized() * 9.25
	if t == 0: set_selected(p)
	else: set_selected(players [8 if career_mode else 4])
	replay_frames.clear()
	replay_clock = 0.0
	replay_sample = 0.0
	ball.freeze = false
	update_match_camera(0.0, true)
	status.text = "Coup d’envoi  ·  " + team_names [t]
	update_hud()
func reset_match() -> void:
	sound_desk.begin_match(stadium.variant if stadium else 0)
	score = [0, 0]
	passes = [0, 0]
	interceptions = [0, 0]
	save_count = [0, 0]
	foul_count = [0, 0]
	caution_count.clear()
	referee.complaints.clear()
	for p in players: p.brain.energy = 1.0
	match_time = 0
	match_shots = [0, 0]
	time_on_ball = [0.0, 0.0]
	active_seconds = 0.0
	restart_timer = 0
	match_over = false
	finish_button.hide()
	kickoff(0)
func closest(t: int, point: Vector3, include_keeper:= false, omit: TrainingPlayer = null) -> TrainingPlayer:
	var best: TrainingPlayer
	var dist:= INF
	for p in players:
		if p.team != t or p == omit or(p.keeper and not include_keeper): continue
		var d:= flat(p.position - point).length_squared()
		if d < dist:
			dist = d
			best = p
	return best
func pass_target(p: TrainingPlayer, through:= false) -> TrainingPlayer:
	var best: TrainingPlayer
	var best_value:= - INF
	var aimed:= p.heading
	var directed:= p == selected and keyboard_move().length() > 0.22
	var line:= tactics.offside_line(self, p.team)
	if directed: aimed = CameraDirector.screen_direction(camera, keyboard_move()).normalized()
	for other in players:
		if other.team != p.team or other == p: continue
		var delta:= flat(other.position - p.position)
		var d:= delta.length()
		if d < 1.8: continue
		var rival:= closest(1 - p.team, other.position, true)
		var space:= flat(rival.position - other.position).length() if rival else 7.0
		var align:= aimed.dot(delta.normalized())
		var patience: float = p.brain.traits.patience
		var range_preference:= lerpf(13.0, 8.0, patience) + (5.0 if through else 0.0)
		var value:= align * (12.0 if directed else 3.6) - absf(d - range_preference) * 0.31 + minf(space, 6) * lerpf(0.35, 0.52, patience)
		if directed and align < 0.25: value -= 6.5
		if d > 26: value -= (d - 26) * 0.46
		value += delta.z * side(p.team) * lerpf(0.075, 0.17, float(p.brain.traits.forward))
		if other.run_intent: value += 3.8 if through else 1.5
		if through and delta.z * side(p.team) > 2.0: value += 2.0
		if other.position.z * side(p.team) > line + 0.4: value -= 9.5
		if through: value += clampf(delta.z * side(p.team), -10, 15) * 0.23
		if other.keeper: value -= 3
		value += tactics.pass_adjustment(self, p, other, through, directed)
		if value > best_value:
			best_value = value
			best = other
	return best
func queue_kick(p: TrainingPlayer, target: Vector3, strength: float, lift: float, typ: String, rec: TrainingPlayer = null, variant: String = "simple") -> bool:
	if foul_pause > 0 or owner_player != p or not pending.is_empty() or p.cooldown > 0: return false
	var direction:= flat(target - ball.position).normalized()
	if direction.length() < 0.1: return false
	p.heading = direction
	var start_yaw:= p.visual.rotation.y
	var left:= str(p.data.get("foot", "")).to_lower() in ["left", "gauche"]
	var clip:= "Tir_Gauche" if left else "Tir_Droit"
	if typ != "Tir":
		clip = "Passe_Courte_Gauche" if left else "Passe_Courte_Droite"
		if typ == "Centre": clip = "Centre_Gauche" if left else "Centre_Droite"
	if p.keeper: clip = "Relance_Main" if keeper_holding == p and typ != "Tir" else "Degagement_Pied"
	p.action(clip, 0.42 if p.keeper else 0.36)
	pending = { "start_yaw": start_yaw, "point": target, "p": p, "timer": 0.16, "dir": direction, "speed": strength, "lift": lift, "kind": typ, "rec": rec, "variant": variant }
	var label_text := typ
	if typ == "Tir":
		if variant == "double": label_text = "Tir à ras de terre"
		elif variant == "long": label_text = "Tir puissant"
	elif typ == "Centre":
		if variant == "double": label_text = "Centre à ras de terre"
		elif variant == "long": label_text = "Centre second poteau"
	elif typ == "Passe":
		if variant == "double": label_text = "Une-deux"
		elif variant == "long": label_text = "Passe appuyée"
	elif typ == "Profondeur" and variant == "double": label_text = "Profondeur lobée"
	elif typ == "Profondeur" and variant == "long": label_text = "Profondeur appuyée"
	status.text = label_text + " • " + str(p.data.nom)
	return true
func do_pass(p: TrainingPlayer, through:= false, variant: String = "simple") -> void:
	var target:= pass_target(p, through)
	if not target: return
	var distance:= flat(target.position - ball.position).length()
	var lead:= tactics.pass_lead(self, p, target, through)
	if through:
		var forward:= Vector3(0, 0, side(p.team))
		if p == selected and keyboard_move().length() > 0.2:
			forward = forward.lerp(CameraDirector.screen_direction(camera, keyboard_move()), 0.42).normalized()
		lead += forward * clampf(distance * 0.24, 2.7, 5.1)
	var point:= target.position + lead
	point.x = clampf(point.x, -32.6, 32.6)
	point.z = clampf(point.z, -50.6, 50.6)
	var d:= flat(point - ball.position).length()
	var speed:= clampf(7.6 + d * 0.53, 8.4, 23.5) * lerpf(0.88, 1.08, float(p.data.stats.passe) / 100)
	var lift := 0.3 if through else 0.1
	if variant == "long":
		speed = minf(29.0, speed * 1.19)
		lift = 0.08 if not through else 0.16
	elif through and variant == "double":
		lift = clampf(d * 0.27, 4.0, 7.2)
		speed = clampf(d * 4.905 / lift + 1.15, 8.0, 25.0)
	queue_kick(p, point, speed, lift, "Profondeur" if through else "Passe", target, variant)
func user_cross(variant: String = "simple") -> void:
	if owner_player != selected: return
	var target: TrainingPlayer
	var best:= - INF
	for mate in players:
		if mate == selected or mate.team != 0 or mate.keeper: continue
		var distance:= flat(mate.position - selected.position).length()
		if distance < 5.0 or distance > 42: continue
		var value:= - absf(mate.position.x) * 0.58 - absf(mate.position.z + 42) * 0.55
		if variant == "long":
			var far_x := -signf(selected.position.x) * 5.0
			value = -absf(mate.position.x - far_x) * 0.94 - absf(mate.position.z + 45.0) * 0.64
		if value > best:
			best = value
			target = mate
	if not target: return
	var point:= target.position + flat(target.velocity) * 0.4
	var d:= flat(point - ball.position).length()
	var loft:= clampf(0.27 * d, 4.0, 8.0)
	var speed := clampf(d * 5.2 / loft + 1.6, 8, 27)
	if variant == "double":
		loft = 0.08
		speed = clampf(11.0 + d * 0.56, 13.0, 29.0)
	elif variant == "long":
		loft = clampf(d * 0.30, 5.2, 8.7)
		speed = clampf(d * 4.905 / loft + 1.8, 9.0, 29.0)
	queue_kick(selected, point, speed, loft, "Centre", target, variant)
func attack_phase() -> bool:
	if owner_player: return owner_player.team == 0
	return receiver != null and receiver.team == 0 and last_kicker != null and last_kicker.team == 0 and flight_seconds < 3.0
func clear_buffer() -> void:
	buffer_action = -1
	buffer_variant = "simple"
	buffer_recipient = null
	buffer_time = 0
func request_attack(index: int, force: float = 0.15, variant: String = "simple") -> void:
	if foul_pause > 0: return
	if paused or replay_active or match_over or restart_timer > 0 or not attack_phase(): return
	if owner_player != selected or selected.cooldown > 0:
		buffer_recipient = receiver if receiver else selected
		buffer_action = index
		buffer_time = 0.62
		buffer_force = force
		buffer_variant = variant
		return
	if not pending.is_empty(): return
	match index:
		0: do_pass(selected, false, variant)
		1: shoot(force, variant)
		2: do_pass(selected, true, variant)
		3: user_cross(variant)
func user_pass() -> void:
	if attack_phase(): request_attack(0)
	else: user_tackle(false)
func user_through() -> void:
	if attack_phase(): request_attack(2)
	else: switch_player()
func user_shoot() -> void:
	if attack_phase(): request_attack(1, 0.24)
	else: user_tackle(true)
func shoot(force: float, variant: String = "simple") -> void:
	var aim_x:= clampf(- selected.position.x * 0.18, -1.85, 1.85)
	var stick:= keyboard_move()
	if stick.length() > 0.19:
		var aim:= CameraDirector.screen_direction(camera, stick)
		aim_x = clampf(aim_x * 0.32 + aim.x * 3.4, -3.05, 3.05)
	var goal:= Vector3(aim_x, 0, -52.8)
	var d:= flat(goal - ball.position).length()
	var power:= clampf(16.8 + d * 0.19 + force * 8.6, 17, 31) * lerpf(0.89, 1.1, float(selected.data.stats.tir) / 100)
	var lift := clampf(d * 0.083 + force * 2.7, 0.42, 5.7)
	if variant == "double":
		power = clampf(18.9 + d * 0.28, 20.0, 29.0) * lerpf(0.91, 1.06, float(selected.data.stats.tir) / 100.0)
		lift = 0.03
	elif variant == "long":
		power = clampf(19.0 + d * 0.13 + force * 11.5, 23.0, 34.0) * lerpf(0.90, 1.06, float(selected.data.stats.tir) / 100.0)
		lift = clampf(d * 0.055 + force * 1.6, 0.55, 3.65)
	queue_kick(selected, goal, power, lift, "Tir", null, variant)
func user_press() -> void:
	if paused or replay_active or match_over or restart_timer > 0 or attack_phase(): return
	pressure = true
func user_tackle(slide: bool) -> void:
	if foul_pause > 0 or foul_grace > 0: return
	if not attack_phase(): duels.attempt(self, slide)
func radio_id(p: TrainingPlayer) -> String:
	if not is_instance_valid(p): return ""
	return str(p.data.get("call_id", p.data.get("id", "")))
func win_duel(tackler: TrainingPlayer, slide: bool) -> void:
	if keeper_holding: return
	if owner_player and owner_player != tackler: owner_player.cooldown = 0.64
	pending.clear()
	clear_buffer()
	owner_player = tackler
	set_selected(tackler)
	receiver = null
	last_kicker = null
	release_lock = 0.0
	hold_timer = 0.0
	interceptions [tackler.team] += 1
	sound_desk.recover(slide, radio_id(tackler))
	pressure = false
	trap_ball(tackler)
	status.text = "Ballon récupéré • " + str(tackler.data.nom) + ("  ✓" if slide else "")
func trap_ball(p: TrainingPlayer) -> void:
	var h:= flat(ball.linear_velocity)
	var skill:= clampf(float(p.data.stats.get("dribble", 70)) * 0.01, 0.0, 1.0)
	var desired:= flat(p.velocity) * 0.48 + h * lerpf(0.18, 0.05, skill)
	if p.keeper: desired = Vector3.ZERO
	ball.apply_central_impulse((desired - h).limit_length(20.0) * ball.mass)
	ball.angular_velocity = ball.angular_velocity.lerp(Vector3.UP.cross(desired) / LabFootball.RADIUS, 0.75)
	ball.sleeping = false
	ball.controlled = true
	ball.free_timer = 0.0
	p.control_time = 0.025
func switch_player() -> void:
	if paused or replay_active or match_over or restart_timer > 0 or attack_phase(): return
	var p: TrainingPlayer
	var best:= INF
	var focus:= ball.position + flat(ball.linear_velocity).limit_length(10) * 0.32
	var stick:= keyboard_move()
	var aim:= CameraDirector.screen_direction(camera, stick).normalized()
	for mate in players:
		if mate.team != 0 or mate == selected or mate.keeper or mate.tackle_duration > 0: continue
		var value:= flat(focus - mate.position).length()
		if stick.length() > 0.25: value -= aim.dot(flat(mate.position - selected.position).normalized()) * 8
		if mate.position.z > focus.z: value -= 1.4
		if value < best:
			best = value
			p = mate
	if p: set_selected(p)
	switch_delay = 1.5
	pressure = false
func handle_kick(dt: float) -> void:
	if pending.is_empty(): return
	pending.timer -= dt
	var p: TrainingPlayer = pending.p
	var turn:= smoothstep(0.0, 0.16, 0.16 - float(pending.timer))
	p.visual.rotation.y = lerp_angle(float(pending.start_yaw), atan2(pending.dir.x, pending.dir.z), turn)
	if pending.timer > 0: return
	if owner_player == p and flat(p.position - ball.position).length() < 1.45 and(ball.position.y < 0.65 or keeper_holding == p):
		if keeper_holding == p:
			keeper_holding = null
			keeper_hold_age = 0.0
			ball.freeze = false
			keeper_contact_lock = 0.32
		var left:= str(p.data.get("foot", "")).to_lower() in ["left", "gauche"]
		var spin:= (3.5 if left else -3.5) if pending.kind == "Tir" else((8.5 if left else -8.5) if pending.kind == "Centre" else 0.0)
		var variant: String = pending.get("variant", "simple")
		if variant == "double" and pending.kind in ["Tir", "Centre"]: spin *= 0.12
		if variant == "double" and pending.kind == "Passe" and p.team == 0 and not p.keeper and pending.rec:
			combination_runner = p
			combination_time = 2.5
		var launch_direction:= flat(Vector3(pending.point) - ball.position)
		if launch_direction.length_squared() < 0.04: launch_direction = pending.dir
		ball.launch(launch_direction.normalized(), pending.speed, pending.lift, spin, pending.kind)
		if pending.kind == "Tir": match_shots [p.team] += 1
		last_touch_side = p.team
		sound_desk.strike(pending.kind, pending.speed, radio_id(p))
		receiver = pending.rec
		pass_aim = pending.point
		flight_seconds = 0.0
		last_kicker = p
		p.cooldown = 0.36
		owner_player = null
		release_lock = 0.12
		hold_timer = 0.0
		if receiver and receiver.team == 0 and p == selected: set_selected(receiver)
	else: status.text = "Contact manqué"
	pending.clear()
func choose_owner(dt: float) -> void:
	release_lock = maxf(0, release_lock - dt)
	if keeper_holding:
		hold_timer += dt
		return
	if owner_player:
		var d:= flat(owner_player.position - ball.position).length()
		if d > (2.05 if owner_player.gait_speed>4.5 else 1.73) or ball.position.y > 0.9:
			owner_player = null
			hold_timer = 0.0
		else:
			hold_timer += dt
			return
	flight_seconds += dt
	if receiver and(flight_seconds > 3.0 or(flight_seconds > 0.45 and flat(ball.linear_velocity).dot(flat(receiver.position - ball.position)) < -12 and receiver.position.distance_to(ball.position) > 3.8)):
		receiver = null
	if release_lock > 0 or ball.position.y > 1.8: return
	var winner: TrainingPlayer
	var best:= INF
	for p in players:
		if p.cooldown > 0: continue
		var d:= flat(p.position - ball.position).length()
		var catches:= p.keeper and absf(p.position.z) > 36 and absf(p.position.x) < 18
		if ball.position.y > (1.8 if catches else 0.57): continue
		var reach:= 1.18 if catches else(1.04 if p == receiver else 0.78)
		if d<=reach and d<best:
			# A field player must meet the incoming ball with an animated boot.
			# The keeper retains the existing hand/air interception rules.
			if not catches and p.dribble_contact(ball.global_position,.46 if p==receiver else .39).is_empty():continue
			best=d
			winner=p
	if winner:
		if last_kicker and winner != last_kicker:
			if last_kicker.team == winner.team:
				passes [winner.team] += 1
				sound_desk.complete_pass(radio_id(winner))
			else:
				interceptions [winner.team] += 1
				if not winner.keeper: sound_desk.recover(false, radio_id(winner))
		owner_player = winner
		receiver = null
		last_kicker = null
		hold_timer = 0
		var incoming_speed:= flat(ball.linear_velocity).length()
		trap_ball(winner)
		pressure = false
		if winner.team == 1:
			clear_buffer()
			if switch_delay <= 0 and selected.position.distance_to(winner.position) > 7.5:
				set_selected(closest(0, winner.position))
		if winner.keeper and absf(winner.position.z - side(1 - winner.team) * 52.5) < 16.0 and absf(winner.position.x) < 20.0:
			catch_keeper(winner, ball.position.y)
		elif winner.action_remaining <= 0 and not winner.keeper:
			var foot_delta:= flat(ball.position - winner.position).dot(winner.heading.cross(Vector3.UP))
			var left: bool = foot_delta < 0 if absf(foot_delta) > 0.075 else winner.brain.traits.left
			var contact_duration:= lerpf(0.25, 0.17, float(winner.brain.traits.touch))
			winner.action("Controle_Ballon_Gauche" if left else "Controle_Ballon_Droit", contact_duration)
		if winner.team == 0 and assisted_switch: set_selected(winner)
		status.text = "Contrôle • " + str(winner.data.nom)
func dribble(dt:float)->void:
	if not owner_player or not pending.is_empty() or keeper_holding:return
	var p:=owner_player
	p.control_time=maxf(0.0,p.control_time-dt)
	if p.control_time>0.0 or p.action_remaining>0.0 or ball.position.y>.38:return
	var vel:=flat(p.velocity)
	var speed:=vel.length()
	var face:=Vector3(sin(p.visual.rotation.y),0.0,cos(p.visual.rotation.y))
	var direction:=p.ball_wish.normalized() if p.ball_wish.length()>.10 else (vel.normalized() if speed>.35 else face)
	var moving_ball:=flat(ball.linear_velocity)
	var rel:=flat(ball.position-p.position)
	var skill:=float(p.brain.traits.touch)
	var rival:=closest(1-p.team,p.position,true)
	var near:=flat(rival.position-p.position).length() if rival else 7.0
	var sprint:=smoothstep(3.0,6.7,speed)
	var contact:=p.dribble_contact(ball.global_position,lerpf(.32,.43,sprint))
	if contact.is_empty():return
	var gap:float=contact.gap
	p.last_touch_gap=gap
	# A ball at rest is not continuously nudged. Trap only if it is rolling.
	if p.ball_wish.length()<.10:
		if moving_ball.length()>.18:
			var braking_speed:=minf(moving_ball.length()*.50,clampf(speed*.48,0.0,2.4)) if speed>1.3 else 0.0
			ball.tap(moving_ball.normalized(),braking_speed,contact.point,true)
			p.control_time=.12
		return
	var interval:=p.brain.time_between_touches(speed,near)
	var lead:=lerpf(.40,.93,sprint)*lerpf(.79,1.0,smoothstep(1.0,4.0,near))
	var side_dir:=direction.cross(Vector3.UP)
	var foot_side:=1.0 if int(contact.side)==0 else -1.0
	var ideal:=direction*lead+side_dir*foot_side*lerpf(.07,.16,sprint)
	var requested:=p.carry_speed*p.ball_wish.length()
	var forward_speed:=maxf(0.0,vel.dot(direction))
	var correction:=clampf((lead-rel.dot(direction))/maxf(.25,interval),-1.6,2.4)
	var target_speed:=clampf(lerpf(forward_speed,requested,.72)+correction,maxf(.25,requested*.60),minf(8.5,requested+1.55))
	var side_error:=ideal-rel-direction*(ideal-rel).dot(direction)
	var wanted:Vector3=(direction*target_speed+side_error*2.1).limit_length(8.7)
	# Bound the shove to an actual boot reach, with a freely rolling gap after impact.
	if wanted.length()>.20 and (wanted-moving_ball).length()>.15:
		ball.tap(wanted.normalized(),wanted.length(),contact.point,wanted.length()<.70)
		if (wanted-moving_ball).length()>.65:sound_desk.tap()
		p.dribble_foot=int(contact.side)
		p.brain.touch_side()
		p.control_time=interval

# Slightly adjust the player's approach, not the ball's physics, to keep the
# next touch reachable. Player input remains dominant; sharp cuts cost speed.
func carry_control(p:TrainingPlayer,wish:Vector3,speed:float)->Vector3:
	if wish.length()<.10 and p.ball_wish.length()>=.10:p.control_time=minf(p.control_time,.04)
	p.ball_wish=wish
	p.carry_speed=speed
	var rel:=flat(ball.position-p.position)
	var rolling:=flat(ball.linear_velocity)
	var aim:=wish.normalized()
	if wish.length()<.10:
		if rolling.length()>.22 and rel.length()>.24 and rel.length()<2.05:
			# Do not brake the hips before the boot can catch a sprint touch.
			var follow:=clampf(rolling.dot(rel.normalized())+maxf(.65,(rel.length()-.30)*1.90),.8,7.9)
			p.carry_speed=maxf(speed,follow)
			return rel.normalized()*clampf(follow/maxf(.1,p.carry_speed),0.0,1.0)
		return Vector3.ZERO
	var facing:=rel.dot(aim)
	var lateral:=rel-aim*facing
	# Meet the ball when it is off the running line (especially after a cut).
	var chase:=flat(rel+rolling*.12)
	var assist:=maxf(smoothstep(.22,.91,lateral.length()),smoothstep(.12,.80,-facing))
	if rel.length()>1.05:assist=maxf(assist,.54)
	var heading:=aim.lerp(chase.normalized(),clampf(assist,0.0,.93))
	if heading.length()<.05:heading=chase.normalized()
	var factor:=1.0
	if facing<-.12 or lateral.length()>.50:factor=lerpf(1.0,.70,assist)
	# If we are about to run past a slow ball, shorten this step until the next touch.
	if facing>=-.05 and facing<.48 and lateral.length()<.45 and p.control_time>.06:
		factor=minf(factor,clampf((maxf(0.0,rolling.dot(aim))+1.0)/maxf(1.0,speed*wish.length()),.36,1.0))
	return heading.normalized()*wish.length()*factor
func receive_point(p: TrainingPlayer) -> Vector3:
	var future:= ball.position + flat(ball.linear_velocity) * 0.2
	if flat(ball.linear_velocity).length() < 1.6: return ball.position
	if ball.last_hit_kind in ["Profondeur", "Centre"] and flat(ball.linear_velocity).dot(flat(pass_aim - ball.position)) > 0:
		return pass_aim
	var foot:= Geometry3D.get_closest_point_to_segment(flat(p.position), flat(ball.position), flat(future + ball.linear_velocity * 1.2))
	return foot.lerp(flat(future), 0.36)
func keeper_target(p: TrainingPlayer) -> Vector3:
	var d:= side(1 - p.team)
	var bp:= ball.position
	var goal_z:= d * 52.5
	var z:= d * (48.7 - lerpf(- 0.4, 0.7, float(p.brain.traits.risk)))
	var vx:= ball.linear_velocity
	var threatening:= not owner_player and vx.z * d > 2.0 and absf(bp.z - goal_z) < 31.0
	if threatening:
		var eta:= (z - bp.z) / vx.z
		if eta > 0 and eta < 2.1:
			var aim_x:= bp.x + vx.x * eta
			return Vector3(clampf(aim_x, -3.3, 3.3), 0, z)
	if owner_player and owner_player.team != p.team and absf(bp.z - goal_z) < 19:
		var advance:= clampf((5.5 - absf(bp.z - goal_z) * 0.16) * lerpf(0.82, 1.19, float(p.brain.traits.risk)), 0, 3.8)
		z -= d * advance
	if not owner_player and absf(bp.z - goal_z) < 10 and absf(bp.x) < 8 and flat(vx).length() < 6.0:
		return Vector3(clampf(bp.x, -9, 9), 0, clampf(bp.z, minf(goal_z - d * 11, goal_z), maxf(goal_z - d * 11, goal_z)))
	return Vector3(clampf(bp.x * 0.21, -3.1, 3.1), 0, z)
func ai_target(p: TrainingPlayer, attacker: TrainingPlayer) -> Vector3:
	if p.keeper: return keeper_target(p)
	if p == receiver: return receive_point(p)
	if p == combination_runner and combination_time > 0.0 and attack_phase() and p != owner_player:
		var d := side(p.team)
		var run_point := p.position + Vector3(0, 0, d * 5.0)
		run_point.z = minf(run_point.z * d, maxf(p.position.z * d, tactics.offside_line(self, p.team) - 0.65)) * d
		return Vector3(clampf(run_point.x, -30.0, 30.0), 0.0, clampf(run_point.z, -50.0, 50.0))
	if not owner_player and attacker == p and(not receiver or receiver.team != p.team):
		return ball.position + flat(ball.linear_velocity).limit_length(18.0) * 0.2
	return tactics.get_target(p)
func catch_keeper(p: TrainingPlayer, height: float) -> void:
	if not keeper_holding and(ball.last_hit_kind == "Tir" or flat(ball.linear_velocity).length() > 4.0):
		save_count [p.team] += 1
		sound_desk.saved(false, sound_desk.last_touch == "Tir", radio_id(p))
	keeper_holding = p
	keeper_hold_age = 0.0
	keeper_contact_lock = 0.25
	owner_player = p
	receiver = null
	last_kicker = null
	hold_timer = 0.0
	pending.clear()
	ball.freeze = true
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	if p.keeper_save_time <= 0: p.keeper_catch(height)
	if p.team == 0 and assisted_switch: set_selected(p)
	status.text = "Arrêt • " + str(p.data.nom)
func update_keeper_ball(dt: float) -> void:
	keeper_contact_lock = maxf(0, keeper_contact_lock - dt)
	if keeper_holding:
		keeper_hold_age += dt
		var p:= keeper_holding
		var height:= 1.12 if p.action_remaining <= 0 else 0.7
		ball.position = p.position + p.heading * 0.4 + Vector3.UP * height
		if keeper_hold_age > lerpf(1.25, 2.15, float(p.brain.traits.patience)) and pending.is_empty():
			do_pass(p)
		return
	if keeper_contact_lock > 0: return
	if owner_player:
		var carrier:= owner_player
		if carrier.keeper or not pending.is_empty() or ball.position.y > 0.6: return
		var guard:= players [(1 - carrier.team) * roster_size]
		if not guard.keeper or guard.keeper_recovery > 0: return
		var near_line:= ball.position.z * side(carrier.team)
		if near_line < 36.1 or near_line > 52.5 or absf(ball.position.x) > 19.8: return
		var reach:= flat(ball.position - guard.position)
		if reach.length_squared() > 0.76 or flat(carrier.position - guard.position).length_squared() < reach.length_squared() + 0.16: return
		if reach.length_squared() > 0.1 and guard.heading.dot(reach.normalized()) < 0.18: return
		guard.begin_keeper_save(ball.position, 0.2)
		carrier.cooldown = 0.45
		clear_buffer()
		catch_keeper(guard, 0.25)
		return
	var v:= ball.linear_velocity
	var p0:= ball.position
	for p in players:
		if not p.keeper: continue
		p.look_target = p0
		var d:= side(1 - p.team)
		var goal_z:= d * 52.5
		if absf(p0.z - goal_z) > 27 or absf(p0.x) > 20: continue
		var eta:= (p.position.z - p0.z) / v.z if absf(v.z) > 0.1 else INF
		var projected:= p0 + v * clampf(eta, 0, 0.44)
		projected.y = maxf(0.12, p0.y + v.y * clampf(eta, 0, 0.44) - 4.9 * pow(clampf(eta, 0, 0.44), 2))
		var threatening:= v.z * d > 3 and eta > 0 and eta < lerpf(0.36, 0.49, float(p.brain.traits.keeper)) and absf(projected.x) < 4.4 and projected.y < 2.6
		if threatening and flat(projected - p.position).length() < 2.4 and p.keeper_recovery <= 0:
			p.begin_keeper_save(projected, projected.y)
		var skill:= clampf(float(p.data.stats.get("gardien", 70)) * 0.01, 0.3, 0.99)
		var reach:= 0.8 + skill * 0.23 + (0.53 if p.keeper_save_time > 0 else 0.0)
		if flat(p0 - p.position).length() <= reach and p0.y <= (2.12 if p.keeper_save_time > 0 else 1.55) and p0.y >= 0.04:
			var speed:= flat(v).length()
			if speed > 23.0 + skill * 5.0 or(p0.y > 1.6 and speed > 19.0):
				save_count [p.team] += 1
				if p.keeper_save_time <= 0: p.begin_keeper_save(p0, p0.y)
				var parry:= Vector3(signf(p0.x - p.position.x) * 0.65, 0.0, - d).normalized()
				sound_desk.saved(true, sound_desk.last_touch == "Tir", radio_id(p))
				ball.launch(parry, clampf(speed * 0.3, 5.0, 12.0), 2.1, 0, "Parade")
				keeper_contact_lock = 0.65
				last_kicker = p
				status.text = "Parade • " + str(p.data.nom)
			else:
				catch_keeper(p, p0.y)
			return
func cpu_actions(dt: float) -> void:
	ai_action_delay = maxf(0, ai_action_delay - dt)
	if owner_player != previous_owner:
		previous_owner = owner_player
		if is_instance_valid(previous_owner): previous_owner.brain.reset_possession()
	if ai_action_delay > 0: return
	ai_action_delay = 0.09
	if owner_player and owner_player != selected and pending.is_empty() and not keeper_holding:
		var p:= owner_player
		if hold_timer >= maxf(float(p.brain.traits.reaction), p.brain.think_at):
			p.brain.think_at = hold_timer + float(p.brain.traits.reaction)
			var direction:= side(p.team)
			var goal:= Vector3(0, 0, direction * 52.5)
			var dgoal:= flat(goal - p.position).length()
			var opponent:= closest(1 - p.team, p.position, true)
			var danger:= flat(opponent.position - p.position).length() if opponent else 12.0
			var mate:= pass_target(p, true)
			var quality:= tactics.pass_quality(self, p, pass_target(p, false), false)
			var through_quality:= tactics.pass_quality(self, p, mate, true)
			var run:= mate != null and mate.run_intent and through_quality > 0.31
			var choice:= p.brain.decide(dgoal, absf(p.position.x), danger, tactics.lane_score(self, p.team, p.position, goal), quality, run, hold_timer, p.heading.z * direction, through_quality)
			match choice:
				"shoot":
					var keeper:= players [(1 - p.team) * roster_size]
					var aim_x:= clampf(- keeper.position.x * 0.6 + (-1.6 if p.position.x > 0.0 else 1.6), -2.85, 2.85)
					queue_kick(p, Vector3(aim_x, 0, direction * 53), clampf(19 + dgoal * 0.22, 19, 25) * lerpf(0.88, 1.08, float(p.data.stats.tir) / 100.0), 1.25, "Tir")
				"through": do_pass(p, true)
				"pass": do_pass(p, false)
	if not owner_player or keeper_holding or ai_duels.actor or foul_grace > 0: return
	var other:= 1 - owner_player.team
	if other == 1 and not opposition_pressing: return
	var presser: TrainingPlayer = tactics.pressers [other]
	if not presser or presser == selected or presser.cooldown > 0 or presser.action_remaining > 0: return
	var dist:= flat(ball.position - presser.position).length()
	var readiness:= float(presser.brain.traits.press)
	if dist > 0.62 and dist < lerpf(1.17, 1.43, readiness) and presser.heading.dot(flat(ball.position - presser.position).normalized()) > lerpf(0.65, 0.39, readiness):
		ai_duels.attempt_for(self, presser, false)
func spawn_official() -> void:
	var paths = ["res://team/officials/AR-01-Laurent-Varec-Kit-Anime-V1.0.glb", "res://team/officials/AR-02-Idrissa-Kamale-Kit-Anime-V1.0.glb", "res://team/officials/AR-03-Kenzo-Aramori-Kit-Anime-V1.0.glb", "res://team/officials/AR-04-Omar-Savel-Kit-Anime-V1.0.glb"]
	var index:= absi(str(career_state.active_match.home + career_state.active_match.away).hash()) % paths.size()
	referee.configure(index)
	official = load(paths [index]).instantiate()
	world.add_child(official)
	var aps:= official.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty(): official_anim = aps [0]
	official.position = Vector3(9, 0, 9)
func official_signal(clip: String, duration: float) -> void:
	if not official_anim or not official_anim.has_animation(clip): return
	official_signal_time = duration
	official_clip = clip
	official_anim.speed_scale = 1.0
	official_anim.play(clip, 0.1)
	official_velocity = Vector3.ZERO
func update_official(dt: float) -> void:
	if not official: return
	if official_signal_time > 0.0:
		official_signal_time = maxf(0, official_signal_time - dt)
		return
	var target:= referee.target(self, dt)
	for p in players:
		var delta:= flat(official.position - p.position)
		if delta.length_squared() < 3.0 and delta.length_squared() > 0.01: target += delta.normalized() * 2.2
	var wish:= flat(target - official.position).limit_length(1.0) * float(referee.profile.pace)
	official_velocity = official_velocity.move_toward(wish, dt * float(referee.profile.accel))
	official.position += official_velocity * dt
	official.position.x = clampf(official.position.x, -31, 31)
	official.position.z = clampf(official.position.z, -47, 47)
	var speed:= official_velocity.length()
	var face:= official_velocity if speed > 0.35 else flat(ball.position - official.position)
	if face.length_squared() > 0.02:
		official.rotation.y = lerp_angle(official.rotation.y, atan2(face.x, face.z), 1 - exp(- dt * 9.0))
	if official_anim:
		var clip:= "Course" if speed > 3.1 else("Trot" if speed > 1.7 else("Marche" if speed > 0.35 else "Idle_Naturel"))
		if speed < 0.35 and official.position.distance_to(ball.position) < 17.0 and official_anim.has_animation("Arbitre_Observation"):
			clip = "Arbitre_Observation"
		if official_anim.has_animation(clip) and clip != official_clip:
			var phase:= 0.0
			var running_clip:= official_anim.current_animation
			if running_clip != "" and official_anim.is_playing() and running_clip in ["Course", "Trot", "Marche"]:
				phase = fposmod(official_anim.current_animation_position / maxf(0.05, official_anim.get_animation(running_clip).length), 1.0)
			official_clip = clip
			official_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			official_anim.play(clip, 0.18)
			if speed > 0.35: official_anim.seek(phase * official_anim.get_animation(clip).length, false)
		var nominal:= 4.65 if clip == "Course" else(2.65 if clip == "Trot" else 1.35)
		official_anim.speed_scale = lerpf(official_anim.speed_scale, clampf(speed / nominal, 0.5, 1.4) * float(referee.profile.cadence) if speed > 0.35 else 1.0, 1 - exp(- dt * 10.0))
func observe_slide_contact(actor: TrainingPlayer, slide: bool) -> void:
	if not official or foul_pause > 0 or not slide or not is_instance_valid(owner_player) or owner_player.team == actor.team or not referee.pending.is_empty(): return
	var victim:= owner_player
	var separation:= flat(victim.position - actor.position)
	if separation.length() > 0.72 or ball.position.y > 0.8: return
	if absf(victim.position.x) < 20.2 and absf(victim.position.z) > 36.0: return
	var impact:= maxf(0.0, (flat(actor.tackle_motion() - victim.velocity)).dot(separation.normalized()))
	var dist:= flat(ball.position - actor.position).length()
	var rear:= maxf(0.0, actor.heading.dot(victim.heading))
	var severity:= referee.foul_severity(impact, dist, rear, slide)
	if not referee.accepts(severity): return
	referee.interpretation_count += 1
	referee.pending = { "actor": actor, "victim": victim, "point": victim.position, "age": 0.0, "severity": severity, "start": victim.position }
	if flat(victim.velocity).length() > 2.2 and victim.velocity.z * side(victim.team) > 1.3 and severity < 0.9:
		official_signal("Arbitre_Avantage", 0.58)
	else:
		award_foul()
func resolve_advantage(dt: float) -> void:
	if referee.pending.is_empty(): return
	var r: Dictionary = referee.pending
	var victim: TrainingPlayer = r.victim
	var actor: TrainingPlayer = r.actor
	referee.pending.age += dt
	if is_instance_valid(last_kicker) and last_kicker.team == victim.team and ball.last_hit_kind == "Tir":
		referee.pending.clear()
	elif r.age >= 0.16 and is_instance_valid(owner_player) and owner_player.team == actor.team:
		award_foul()
	elif r.age >= float(referee.profile.advantage):
		if is_instance_valid(owner_player) and owner_player.team == victim.team and flat(owner_player.position - r.start).dot(Vector3(0, 0, side(victim.team))) >= 1.15:
			referee.pending.clear()
		elif not owner_player and last_kicker and last_kicker.team == victim.team:
			referee.pending.clear()
		else: award_foul()
func award_foul() -> void:
	if referee.pending.is_empty(): return
	var r: Dictionary = referee.pending.duplicate()
	referee.pending.clear()
	foul_player = r.victim
	foul_spot = Vector3(clampf(r.point.x, -31, 31), 0, clampf(r.point.z, -47, 47))
	var actor: TrainingPlayer = r.actor
	foul_count [actor.team] += 1
	foul_pause = 1.15
	pending.clear()
	clear_buffer()
	duels.reset()
	ai_duels.reset()
	receiver = null
	last_kicker = null
	owner_player = null
	keeper_holding = null
	pressure = false
	ball.freeze = true
	ball.reset_to(foul_spot + Vector3.UP * 0.12)
	ball.position = foul_spot + Vector3.UP * 0.12
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.freeze = true
	var id:= str(actor.data.get("id", actor.data.name))
	referee.complaints [id] = int(referee.complaints.get(id, 0)) + 1
	var caution: bool = not caution_count.has(id) and(float(r.severity) >= 0.89 or int(referee.complaints [id]) >= 2)
	if caution: caution_count [id] = int(caution_count.get(id, 0)) + 1
	official_signal("Arbitre_Carton_Jaune" if caution else "Arbitre_Coup_Franc", 0.94)
	sound_desk._fire("ref", "whistle")
	status.text = ("Avertissement • " if caution else "Faute • ") + str(actor.data.nom) + "  ·  " + str(referee.profile.name)
	pad.reset_inputs()
	for p in players:
		p.velocity = Vector3.ZERO
		p.action_remaining = 0
		p.tackle_duration = 0.0
		p.play("Position_Gardien" if p.keeper else "Idle_Naturel", 0.16)
		if p.motion: p.motion.weight_move = 0.0
		if p.animation: p.animation.speed_scale = 1.0
func resume_foul() -> void:
	if not is_instance_valid(foul_player):
		ball.freeze = false
		return
	var p:= foul_player
	p.heading = Vector3(0, 0, side(p.team))
	p.position = foul_spot - p.heading * 0.54
	p.visual.rotation.y = atan2(p.heading.x, p.heading.z)
	p.cooldown = 0
	p.action_remaining = 0
	ball.reset_to(foul_spot + Vector3.UP * 0.12)
	ball.freeze = false
	owner_player = p
	hold_timer = 0.0
	p.brain.reset_possession()
	release_lock = 0.15
	foul_grace = 0.85
	if p.team == 0: set_selected(p)
	foul_player = null
	status.text = "Coup franc • " + str(p.data.nom)
func keyboard_move() -> Vector2:
	var m:= joystick.value
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_UP): m.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): m.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_LEFT): m.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): m.x += 1
	return m.limit_length()
func tapped(k: int) -> bool:
	var now:= Input.is_physical_key_pressed(k)
	var prev: bool = keys.get(k, false)
	keys [k] = now
	return now and not prev
func _physics_process(dt: float) -> void:
	if players.is_empty() or match_over or paused: return
	if replay_active:
		advance_replay(dt)
		return
	if foul_pause > 0:
		foul_pause = maxf(0, foul_pause - dt)
		if official_signal_time > 0: official_signal_time = maxf(0, official_signal_time - dt)
		if foul_pause <= 0: resume_foul()
		return
	if restart_timer > 0:
		if restarts.active: restarts.step(self, dt)
		restart_timer -= dt
		if restart_timer <= 0:
			if restarts.active:
				restarts.resume(self)
				recorded_ball = ball.position
				last_side = restart_side
			else: kickoff(restart_side)
		return
	if at_kickoff and(keyboard_move().length() > 0.1 or not pending.is_empty() or not owner_player or owner_player.team == 1 or flat(ball.position).length() > 0.95 or pad.shooting):
		at_kickoff = false
	if not at_kickoff:
		match_time += dt
		if owner_player:
			last_side = owner_player.team
		elif last_kicker:
			last_side = last_kicker.team
		time_on_ball [last_side] += dt
		active_seconds += dt
	if match_time >= 300:
		match_over = true
		sound_desk.final_whistle(score [0] == score [1])
		pad.reset_inputs()
		finish_button.show()
		ball.freeze = true
		official_signal("Arbitre_Fin_Match", 1.3)
		status.text = "FIN • " + (team_names [0] + " gagne" if score [0] > score [1] else(team_names [1] + " gagne" if score [1] > score [0] else "Match nul"))
		if career_mode:
			career_state.finish_match(score)
			finish_button.disabled = false
		update_hud()
		return
	if check_boundary(): return
	if tapped(KEY_E): user_pass()
	if tapped(KEY_SPACE): user_shoot()
	if tapped(KEY_C): user_through()
	if tapped(KEY_R) and attack_phase(): request_attack(3)
	if not attack_phase() and Input.is_physical_key_pressed(KEY_R): user_press()
	elif not pad.held(3): pressure = false
	if tapped(KEY_TAB): switch_player()
	var m:= keyboard_move()
	if at_kickoff and pending.is_empty() and m.length() < 0.1:
		for p in players:
			p.steer(Vector3.ZERO, 0.0, dt, p == owner_player)
		if career_mode and camera_director.auto_replay: record_replay(dt)
		if not chosen_pass: chosen_pass = pass_target(selected)
		return
	at_kickoff = false
	switch_delay = maxf(0, switch_delay - dt)
	foul_grace = maxf(0, foul_grace - dt)
	if buffer_time > 0:
		buffer_time -= dt
		if buffer_time <= 0 or not attack_phase() or buffer_recipient != selected: clear_buffer()
		elif owner_player == selected and selected.cooldown <= 0:
			var id:= buffer_action
			var cached_force := buffer_force
			var cached_variant := buffer_variant
			clear_buffer()
			request_attack(id, cached_force, cached_variant)
	combination_time = maxf(0.0, combination_time - dt)
	if not attack_phase() or combination_time <= 0.0 or owner_player == combination_runner:
		combination_time = 0.0
		combination_runner = null
	tactics.tick(self, dt)
	var attack0:= closest(0, ball.position)
	var attack1:= closest(1, ball.position)
	if not attack_phase() and switch_delay <= 0 and not duels.actor and attack0 and selected != attack0:
		var old_distance:= flat(selected.position - ball.position).length()
		var gain:= old_distance - flat(attack0.position - ball.position).length()
		if old_distance > 12 and gain > 5 and(m.length() < 0.15 or pressure or old_distance > 21):
			set_selected(attack0)
			switch_delay = 0.55
	for p in players:
		var speed:= lerpf(4.1, 6.6, float(p.data.stats.vitesse) / 100.0)
		var wish:= Vector3.ZERO
		if p.keeper and p != selected: p.look_target = ball.position
		if p == selected:
			wish = CameraDirector.screen_direction(camera, m)
			var sprinting:= pad.sprinting() or Input.is_physical_key_pressed(KEY_SHIFT)
			var running:= lerpf(5.5, 7.85, float(p.data.stats.vitesse) * 0.01)
			var turbo := pad.boosted() and m.length() > 0.15
			if turbo: running *= 1.23
			speed = running if sprinting else lerpf(4.62, 5.08, float(p.data.stats.vitesse) * 0.01)
			if pressure and not attack_phase():
				var chase:= flat(ball.position + flat(ball.linear_velocity) * 0.16 - p.position).limit_length(1.0)
				wish = (chase * 0.9 + wish * 0.34).limit_length(1.0)
				speed = running
			elif receiver == p:
				var guide:= flat(receive_point(p) - p.position).limit_length(1.0)
				var manual:= clampf(m.length() * 0.54, 0, 1)
				wish = guide.lerp(wish, manual).limit_length()
				speed = running
			elif owner_player == p:
				speed = (running * lerpf(.78,.89,float(p.brain.traits.touch)) if sprinting else lerpf(3.55,4.25,float(p.brain.traits.touch)))
				if turbo: speed = minf(speed, 7.8)
		else:
			var target:= ai_target(p, attack0 if p.team == 0 else attack1)
			wish = flat(target - p.position).limit_length(1.0)
			if flat(target - p.position).length() < 0.35: wish = Vector3.ZERO
		if p == combination_runner and combination_time > 0.0 and p != selected and p != owner_player:
			speed = maxf(speed, lerpf(6.2, 7.7, float(p.data.stats.vitesse) * 0.01))
		if p.run_intent and p != selected and p != owner_player: speed = maxf(speed, lerpf(6.1, 7.4, float(p.data.stats.vitesse) * 0.01))
		if p == owner_player and p != selected: speed = minf(speed,lerpf(3.55,4.35,float(p.brain.traits.touch)))
		if p.keeper and p != selected: speed = lerpf(5.15, 5.95, float(p.brain.traits.keeper))
		if foul_grace > 0 and owner_player and p.team != owner_player.team:
			var retreat:= flat(p.position - foul_spot)
			if retreat.length() < 8.8:
				wish = retreat.normalized() if retreat.length() > 0.05 else Vector3(1, 0, 0)
		if keeper_holding == p: wish = Vector3.ZERO; speed = 0.0
		p.ball_focus=ball.global_position if p==owner_player and not keeper_holding else Vector3.INF
		if p==owner_player and not p.keeper and pending.is_empty():
			wish=carry_control(p,wish,speed)
			speed=p.carry_speed
		p.steer(wish, speed, dt, p == owner_player)
		if p == selected and pad.boosted() and flat(p.velocity).length() > 6.0:
			p.brain.energy = maxf(0.3, p.brain.energy - dt * 0.015)
	duels.step(self, dt)
	ai_duels.step(self, dt)
	if foul_pause > 0: return
	handle_kick(dt)
	update_keeper_ball(dt)
	choose_owner(dt)
	dribble(dt)
	cpu_actions(dt)
	resolve_advantage(dt)
	if foul_pause > 0: return
	update_official(dt)
	if owner_player: last_touch_side = owner_player.team
	elif last_kicker: last_touch_side = last_kicker.team
	var bp:= ball.position
	sound_desk.action(bp.z, match_time, absi(score [0] - score [1]))
	if career_mode and camera_director.auto_replay: record_replay(dt)
	update_hud()
	last_target_update -= dt
	if owner_player == selected and pending.is_empty():
		if last_target_update <= 0:
			chosen_pass = pass_target(selected)
			last_target_update = 0.075
	else:
		last_target_update = 0
		chosen_pass = receiver
func check_boundary() -> bool:
	var bp:= ball.position
	var prev:= recorded_ball
	recorded_ball = bp
	var plane:= 52.5 + LabFootball.RADIUS
	if absf(bp.z) < plane and absf(bp.x) < 34.0 + LabFootball.RADIUS and bp.y >= -1.0: return false
	if absf(bp.z) >= plane and prev.is_finite() and absf(prev.z) < plane and prev.distance_squared_to(bp) < 2.0:
		var crossing:= (signf(bp.z) * plane - prev.z) / (bp.z - prev.z)
		var intersect:= prev.lerp(bp, clampf(crossing, 0, 1))
		if absf(intersect.x) < 5.0: bp = intersect
	if absf(bp.z) >= plane - 1e-05 and bp.y >= 0.0 and absf(bp.x) < 3.66 - LabFootball.RADIUS and bp.y < 2.44 - LabFootball.RADIUS:
		var t:= 0 if bp.z < 0 else 1
		referee.pending.clear()
		score [t] += 1
		sound_desk.goal(score [t], score [1 - t], match_time)
		if stadium:
			stadium.crowd_cheer()
			stadium.goal_impact(-1 if bp.z < 0 else 1, bp.x)
		official_signal("Arbitre_Indication_Droite" if t == 0 else "Arbitre_Indication_Gauche", 0.85)
		status.text = "BUT • " + team_names [t]
		restart_side = 1 - t
		restart_timer = 1.6
		pad.reset_inputs()
		owner_player = null
		pending.clear()
		if career_mode and camera_director.auto_replay:
			begin_replay(-1.0 if t == 0 else 1.0)
	else:
		restarts.begin(self, ball.position)
	update_hud()
	return true
func update_hud() -> void:
	scoreboard.text = "%s   %d – %d   %s     %02d:%02d" % [team_names [0], score [0], score [1], team_names [1], int(match_time) / 60, int(match_time) % 60]
	possession.text = "%02d   %s   ·   %s" % [int(selected.data.number), str(selected.data.nom), ("Attaque" if attack_phase() else "Défense")]
	possession.add_theme_color_override("font_color", Pad.GREEN if attack_phase() else Pad.AMBER)
func build_camera_settings() -> void:
	camera_settings = Control.new()
	camera_settings.name = "CameraSettings"
	camera_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_settings.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(camera_settings)
	var dim:= ColorRect.new()
	dim.color = Color(0.025, 0.055, 0.075, 0.17)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera_settings.add_child(dim)
	var panel:= PanelContainer.new()
	camera_settings.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.offset_left = -444
	panel.offset_right = -24
	panel.offset_top = -319
	panel.offset_bottom = 319
	var card_style:= style(Color("#0c2131f5"), 22)
	card_style.content_margin_left = 20
	card_style.content_margin_right = 20
	card_style.content_margin_top = 14
	card_style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", card_style)
	var box:= VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 7)
	panel.add_child(box)
	pause_info = label("", 16, Color("#a1ddd8"))
	box.add_child(pause_info)
	camera_choices = OptionButton.new()
	camera_choices.custom_minimum_size.y = 54
	camera_choices.add_theme_font_size_override("font_size", 22)
	for title in CameraDirector.NAMES: camera_choices.add_item(title)
	camera_choices.select(camera_director.mode)
	box.add_child(camera_choices)
	camera_desc = label(CameraDirector.DESCRIPTIONS [camera_director.mode], 17, Color("#c4d5dc"))
	camera_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	camera_desc.custom_minimum_size = Vector2(350, 55)
	box.add_child(camera_desc)
	camera_choices.item_selected.connect(func(index):
		camera_director.mode = index
		camera_desc.text = CameraDirector.DESCRIPTIONS [index]
		update_match_camera(0, true))
	for key in ["Zoom", "Hauteur"]:
		var line:= HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		box.add_child(line)
		var title:= label(key, 19)
		title.custom_minimum_size.x = 88
		line.add_child(title)
		var slider:= HSlider.new()
		slider.min_value = 0.85
		slider.max_value = CameraDirector.MAX_ZOOM if key == "Zoom" else 1.15
		slider.step = 0.01
		slider.custom_minimum_size = Vector2(192, 48)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value = camera_director.zoom if key == "Zoom" else camera_director.height
		line.add_child(slider)
		var amount:= label("%d %%" % roundi(slider.value * 100), 16)
		amount.custom_minimum_size.x = 60
		line.add_child(amount)
		if key == "Zoom": camera_zoom = slider
		else: camera_height = slider
		slider.value_changed.connect(func(value):
			if key == "Zoom": camera_director.zoom = value
			else: camera_director.height = value
			amount.text = "%d %%" % roundi(value * 100)
			update_match_camera(0, true))
	var replay_toggle:= CheckButton.new()
	replay_toggle.text = "Ralenti après un but"
	replay_toggle.add_theme_font_size_override("font_size", 18)
	replay_toggle.custom_minimum_size.y = 48
	replay_toggle.button_pressed = camera_director.auto_replay
	replay_toggle.toggled.connect(func(on): camera_director.auto_replay = on)
	replay_toggle.visible = career_mode
	box.add_child(replay_toggle)
	var press_toggle:= CheckButton.new()
	press_toggle.text = "Pressing adverse"
	press_toggle.add_theme_font_size_override("font_size", 18)
	press_toggle.custom_minimum_size.y = 48
	press_toggle.button_pressed = opposition_pressing
	press_toggle.toggled.connect(func(on): opposition_pressing = on)
	box.add_child(press_toggle)
	var map_toggle:= CheckButton.new()
	map_toggle.text = "Mini-terrain"
	map_toggle.add_theme_font_size_override("font_size", 18)
	map_toggle.custom_minimum_size.y = 48
	map_toggle.button_pressed = pad.show_map
	map_toggle.toggled.connect(func(on): pad.show_map = on)
	box.add_child(map_toggle)
	var reset:= button("Vue conseillée", func():
		camera_choices.select(0)
		camera_director.mode = 0
		camera_desc.text = CameraDirector.DESCRIPTIONS [0]
		camera_zoom.value = 1.0
		camera_height.value = 1.0
		update_match_camera(0, true))
	reset.custom_minimum_size.y = 48
	box.add_child(reset)
	box.add_child(button("Reprendre", close_camera_settings, true))
	var actions:= HBoxContainer.new()
	actions.add_theme_constant_override("separation", 9)
	box.add_child(actions)
	if not career_mode:
		actions.add_child(button("Rejouer", func():
			close_camera_settings()
			reset_match()))
	actions.add_child(button("Quitter le match", leave_game))
	camera_settings.hide()
func open_camera_settings() -> void:
	if replay_active or paused or match_over: return
	paused = true
	sound_desk.pause_match(true)
	var share:= roundi(100.0 * time_on_ball [0] / active_seconds) if active_seconds > 0.01 else 50
	pause_info.text = "%d %%  ·  %d passe%s  ·  %d tir%s  ·  %d arrêt%s" % [share, passes [0], "s" if passes [0] > 1 else "", match_shots [0], "s" if match_shots [0] > 1 else "", save_count [0], "s" if save_count [0] > 1 else ""]
	pad.reset_inputs()
	clear_buffer()
	camera_paused_ball = ball.freeze
	paused_ball_velocity = ball.linear_velocity
	paused_ball_spin = ball.angular_velocity
	ball.freeze = true
	paused_animation_speeds.clear()
	for p in players:
		paused_animation_speeds.append(p.animation.speed_scale if p.animation else 1.0)
		if p.animation: p.animation.speed_scale = 0.0
	if official_anim: official_anim.speed_scale = 0.0
	joystick.finish()
	camera_settings.show()
func close_camera_settings() -> void:
	if not paused: return
	camera_director.store_settings()
	camera_settings.hide()
	ball.freeze = camera_paused_ball
	if not camera_paused_ball:
		ball.linear_velocity = paused_ball_velocity
		ball.angular_velocity = paused_ball_spin
	for i in range(players.size()):
		if players [i].animation: players [i].animation.speed_scale = paused_animation_speeds [i]
	if official_anim: official_anim.speed_scale = 1.0
	paused = false
	sound_desk.pause_match(false)
func update_match_camera(dt: float, snap:= false) -> void:
	if not is_instance_valid(selected) or not is_instance_valid(camera): return
	var view_size:= camera.get_viewport().get_visible_rect().size
	var aspect:= view_size.x / maxf(view_size.y, 1.0)
	var ref_player:= owner_player if owner_player else last_kicker
	var sign_attack:= side(ref_player.team) if ref_player else 0.0
	camera_flow = sign_attack if snap else lerpf(camera_flow, sign_attack, 1.0 - exp(- dt * 3.6))
	var destination:= receiver.position if receiver else Vector3.INF
	var point:= ball.reset_position if ball.reset_requested else ball.position
	var motion:= Vector3.ZERO if ball.reset_requested else ball.linear_velocity
	if owner_player and not keeper_holding:
		motion = flat(owner_player.velocity) * 0.78 + flat(motion) * 0.22
	last_steer = motion if snap else last_steer.lerp(motion, 1.0 - exp(- dt * (9.0 if owner_player else 24.0)))
	var frame:= camera_director.solve(point, last_steer, selected.position, aspect, destination, camera_flow)
	camera_director.apply(camera, frame, dt, snap)
func record_replay(dt: float) -> void:
	replay_clock += dt
	replay_sample += dt
	if replay_sample < REPLAY_STEP: return
	replay_sample = fmod(replay_sample, REPLAY_STEP)
	capture_replay_frame()
func capture_replay_frame() -> void:
	var positions:= PackedVector3Array()
	var headings:= PackedFloat32Array()
	var clips:= PackedStringArray()
	var clip_times:= PackedFloat32Array()
	var body_angles:= PackedVector3Array()
	var overlays:= PackedVector3Array()
	var clocks:= PackedFloat32Array()
	var balance:= PackedVector3Array()
	var replay_travel:=PackedVector3Array()
	var replay_stride:=PackedVector3Array()
	for p in players:
		positions.append(p.position)
		headings.append(p.visual.rotation.y)
		clips.append(str(p.animation.current_animation) if p.animation else "")
		clip_times.append(p.animation.current_animation_position if p.animation and p.animation.current_animation != "" else 0.0)
		body_angles.append(p.visual.rotation)
		overlays.append(Vector3(p.motion.weight_move, p.motion.weight_idle, p.motion.glance) if p.motion else Vector3.ZERO)
		clocks.append(p.motion_clock)
		balance.append(Vector3(p.motion.lean,p.motion.bank,0.0) if p.motion else Vector3.ZERO)
		replay_travel.append(p.motion.travel if p.motion else Vector3.ZERO)
		replay_stride.append(Vector3(p.motion.step_rate,1.0 if p.motion.foot_ik else 0.0,1.0 if p.motion.carrying else 0.0) if p.motion else Vector3.ZERO)
	replay_frames.append({ "time": replay_clock, "ball": ball.transform, "positions": positions, "headings": headings, "clips": clips, "clip_times": clip_times, "body_angles": body_angles, "overlays": overlays, "motion_clocks": clocks, "balance": balance, "travel":replay_travel,"stride":replay_stride })
	while replay_frames.size() > 2 and replay_clock - float(replay_frames [0].time) > REPLAY_SECONDS:
		replay_frames.pop_front()
func begin_replay(goal_sign: float) -> void:
	capture_replay_frame()
	if replay_frames.size() < 8: return
	if float(replay_frames [-1].time) - float(replay_frames [0].time) < 0.6: return
	replay_active = true
	replay_time = float(replay_frames [0].time)
	replay_goal_sign = goal_sign
	ball.freeze = true
	skip_replay_button.show()
	status.text = "RALENTI • BUT"
	for p in players:
		p.label3d.hide()
		p.ring.hide()
		if p.motion:p.motion.clear_locks()
		if p.animation: p.animation.pause()
	apply_replay_pose(replay_time)
	var frame:= camera_director.replay_frame(ball.position, replay_goal_sign, 0.0)
	camera_director.apply(camera, frame, 0.0, true)
func apply_replay_pose(t: float) -> void:
	var a: Dictionary = replay_frames [0]
	var b: Dictionary = replay_frames [-1]
	for i in range(replay_frames.size() - 1):
		if float(replay_frames [i + 1].time) >= t:
			a = replay_frames [i]
			b = replay_frames [i + 1]
			break
	var f:= clampf((t - float(a.time)) / maxf(float(b.time) - float(a.time), 0.0001), 0, 1)
	ball.transform = a.ball.interpolate_with(b.ball, f)
	for i in range(players.size()):
		var p:= players [i]
		p.position = a.positions [i].lerp(b.positions [i], f)
		p.visual.rotation.y = lerp_angle(a.headings [i], b.headings [i], f)
		p.visual.rotation.x = lerpf(a.body_angles [i].x, b.body_angles [i].x, f)
		p.visual.rotation.z = lerpf(a.body_angles [i].z, b.body_angles [i].z, f)
		if p.motion:
			var mix: Vector3 = a.overlays [i].lerp(b.overlays [i], f)
			p.motion.weight_move = mix.x
			p.motion.weight_idle = mix.y
			p.motion.glance = mix.z
			p.motion.clock = lerpf(a.motion_clocks [i], b.motion_clocks [i], f)
			var tilt: Vector3 = a.balance [i].lerp(b.balance [i], f)
			p.motion.lean = tilt.x
			p.motion.bank = tilt.y
			p.motion.stride_angle=0.0
			if a.has("travel") and b.has("travel"):
				p.motion.travel=a.travel[i].lerp(b.travel[i],f)
				var stride:Vector3=a.stride[i].lerp(b.stride[i],f)
				p.motion.step_rate=stride.x
				p.motion.foot_ik=stride.y>.5
				p.motion.carrying=stride.z>.5
				p.motion.contact_ball=ball.global_position
				p.motion.ground_y=p.global_position.y
		if p.animation:
			var clip: String = a.clips [i]
			if clip != "" and p.animation.has_animation(clip):
				if p.animation.assigned_animation != clip:
					p.animation.play(clip, 0)
					p.animation.advance(0)
				var stamp: float = a.clip_times [i]
				if a.clips [i] == b.clips [i] and b.clip_times [i] >= stamp:
					stamp = lerpf(stamp, b.clip_times [i], f)
				p.animation.seek(stamp, true)
				if p.motion: p.motion.phase = fposmod(stamp / maxf(0.05, p.animation.get_animation(clip).length), 1.0)
				p.animation.pause()
func advance_replay(dt: float) -> void:
	replay_time += dt * 0.72
	var end: float = replay_frames [-1].time
	if replay_time >= end:
		skip_replay()
		return
	apply_replay_pose(replay_time)
	var part:= clampf((replay_time - float(replay_frames [0].time)) / maxf(end - float(replay_frames [0].time), 0.001), 0, 1)
	camera_director.apply(camera, camera_director.replay_frame(ball.position, replay_goal_sign, part), dt)
func skip_replay() -> void:
	if not replay_active: return
	replay_active = false
	ball.freeze = false
	skip_replay_button.hide()
	for p in players:
		p.ring.visible = p.active
		p.current_clip = ""
		if p.animation: p.animation.speed_scale = 1.0
	restart_timer = 0
	kickoff(restart_side)
	update_hud()
func _process(dt: float) -> void:
	if presentation: update_presentation(dt)
	if not replay_active and not paused: update_match_camera(dt)
	if ball_shadow:
		ball_shadow.position = Vector3(ball.position.x, 0.019, ball.position.z)
		ball_shadow.scale = Vector3.ONE * (1.0 + minf(ball.position.y, 4) * 0.11)
	pad.update_pad(dt)
var presentation: Camera3D
var presentation_time:= 0.0
func start_presentation() -> void:
	if not career_mode: return
	presentation = Camera3D.new()
	presentation.name = "Ouverture"
	presentation.keep_aspect = Camera3D.KEEP_WIDTH
	presentation.near = 0.1
	presentation.far = 240
	world.add_child(presentation)
	presentation.make_current()
	update_presentation(0.0)
func update_presentation(dt: float) -> void:
	if not is_instance_valid(presentation): return
	presentation_time += dt
	if not at_kickoff or not pending.is_empty() or match_time > 0 or paused or presentation_time > 2.65 or pad.shooting or joystick.value.length() > 0.05:
		camera.make_current()
		presentation.queue_free()
		presentation = null
		return
	var f:= smoothstep(0.0, 2.65, presentation_time)
	var angle:= lerpf(-1.04, - 0.3, f)
	var distance:= lerpf(6.6, 4.65, f)
	presentation.position = Vector3(distance * cos(angle), 1.25 + f * 0.42, distance * sin(angle) + 0.35)
	presentation.fov = lerpf(77.0, 66.0, f)
	presentation.look_at(Vector3(0, 1.02, 0.37), Vector3.UP)
