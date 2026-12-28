extends Control

var viewport: SubViewport
var world: Node3D
var player: LabPlayer
var ball: LabFootball
var camera: Camera3D
var joystick: LabJoystick
var status: Label
var speed_label: Label
var goal_label: Label
var anim_label: Label
var model_label: Label
var dropdown: OptionButton
var file_dialog: FileDialog
var models_dropdown: OptionButton
const MODELS_DIR := "user://glb_models"
const MAX_GLB_BYTES := 180 * 1024 * 1024
var goal_count := 0
var previous_ball_z := 0.0
var goal_latched := false
var cam_mode := 0
var sprint_button: Button
var dribble_button: Button
var power_bar: ProgressBar
var charging := false
var charge := 0.0
var shot_keyboard_was := false
var keys := {}
var import_name := "CHK • AG 30"
var reset_player_position := Vector3(-1.6,0,-31.0)
var camera_target := Vector3.ZERO
var reset_ball_position := Vector3(-1.45,0.12,-31.55)
var possession_label: Label
var ball_marker: MeshInstance3D
var ball_marker_mat: StandardMaterial3D
var menu_panel: PanelContainer
var updater: Node

func panel_style(c: Color, r:=10) -> StyleBoxFlat:
	var p := StyleBoxFlat.new()
	p.bg_color = c
	p.corner_radius_top_left = r
	p.corner_radius_top_right = r
	p.corner_radius_bottom_left = r
	p.corner_radius_bottom_right = r
	p.content_margin_left = 12
	p.content_margin_right = 12
	p.content_margin_top = 6
	p.content_margin_bottom = 6
	return p

func label_(t:String, fs:=18, col:=Color("#eaf3f3")) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	return l

func button_(t:String, cb:Callable, accent:=false) -> Button:
	var b: Button = preload("res://scripts/touch_button.gd").new()
	b.text = t
	b.custom_minimum_size = Vector2(100,58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",22)
	b.add_theme_stylebox_override("normal",panel_style(Color("#28744e") if accent else Color("#20352e"),16))
	b.add_theme_stylebox_override("hover",panel_style(Color("#315743"),16))
	b.add_theme_stylebox_override("pressed",panel_style(Color("#51a16d"),16))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#101d24")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation",0)
	add_child(v)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(view)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(720,920)
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var pitch := LabPitch.new()
	world.add_child(pitch)
	ball = LabFootball.new()
	ball.name = "Ballon_physique"
	ball.position = reset_ball_position
	world.add_child(ball)
	player = LabPlayer.new()
	player.name = "Joueur"
	player.position = reset_player_position
	player.ball = ball
	world.add_child(player)
	camera = Camera3D.new()
	camera.fov = 62
	camera.current = true
	camera.near = 0.08
	camera.far = 190
	world.add_child(camera)
	camera.position = player.position+Vector3(0,2.65,4.7)
	camera_target = player.position+Vector3(0,0.8,-1.7)
	camera.look_at(camera_target)
	previous_ball_z = ball.position.z
	# A completely separate control area: the pitch never has HUD controls over it.
	var separator := ColorRect.new()
	separator.color = Color("#98ba84")
	separator.custom_minimum_size.y = 3
	v.add_child(separator)
	var lower := PanelContainer.new()
	var lower_style := panel_style(Color("#10251f"),0)
	lower_style.content_margin_left = 18
	lower_style.content_margin_right = 18
	lower_style.content_margin_top = 12
	lower_style.content_margin_bottom = 15
	lower.add_theme_stylebox_override("panel",lower_style)
	v.add_child(lower)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	lower.add_child(stack)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation",12)
	stack.add_child(stats)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(identity)
	var lab_title := label_("CHK  •  AILIER GAUCHE",24,Color("#c1e39e"))
	identity.add_child(lab_title)
	model_label = label_(import_name,19,Color("#b7c8bb"))
	model_label.clip_text = true
	identity.add_child(model_label)
	var info := VBoxContainer.new()
	stats.add_child(info)
	goal_label = label_("BUTS  0",27,Color("#c1e39e"))
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(goal_label)
	speed_label = label_("0 km/h",20)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(speed_label)
	possession_label = label_("●  BALLON LIBRE",22,Color("#b8c5b8"))
	stack.add_child(possession_label)
	status = label_("Approche le ballon • contacts au pied",20,Color("#b1c8b7"))
	status.clip_text = true
	stack.add_child(status)
	power_bar = ProgressBar.new()
	power_bar.custom_minimum_size.y = 12
	power_bar.max_value = 1.0
	power_bar.show_percentage = false
	power_bar.add_theme_stylebox_override("background",panel_style(Color("#20382b"),5))
	power_bar.add_theme_stylebox_override("fill",panel_style(Color("#93d365"),5))
	stack.add_child(power_bar)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 320
	row.add_theme_constant_override("separation",18)
	stack.add_child(row)
	var move_col := VBoxContainer.new()
	move_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(move_col)
	joystick = LabJoystick.new()
	joystick.custom_minimum_size = Vector2(288,288)
	joystick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_col.add_child(joystick)
	var move_title := label_("DÉPLACER",20,Color("#9db2a4"))
	move_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_col.add_child(move_title)
	var action_grid := GridContainer.new()
	action_grid.columns = 2
	action_grid.custom_minimum_size.x = 330
	action_grid.add_theme_constant_override("h_separation",10)
	action_grid.add_theme_constant_override("v_separation",10)
	row.add_child(action_grid)
	var shot := action_button("TIR",Callable(),true)
	shot.button_down.connect(begin_charge)
	shot.button_up.connect(release_shot)
	action_grid.add_child(shot)
	action_grid.add_child(action_button("PASSE",pass_ball))
	action_grid.add_child(action_button("CENTRE",cross_ball))
	action_grid.add_child(action_button("FEINTE",func(): player.queue_action("Crochet_Gauche",0,0,0,"Feinte")))
	sprint_button = action_button("SPRINT",Callable())
	sprint_button.toggle_mode = true
	action_grid.add_child(sprint_button)
	action_grid.add_child(action_button("RÉCUPÉRER",func(): player.request_recovery(),true))
	var tools_row := HBoxContainer.new()
	tools_row.add_theme_constant_override("separation",8)
	stack.add_child(tools_row)
	tools_row.add_child(button_("＋ GLB",open_glb,true))
	models_dropdown = OptionButton.new()
	models_dropdown.custom_minimum_size = Vector2(158,58)
	models_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	models_dropdown.clip_text = true
	models_dropdown.focus_mode = Control.FOCUS_NONE
	models_dropdown.add_theme_font_size_override("font_size",21)
	models_dropdown.item_selected.connect(select_saved_model)
	tools_row.add_child(models_dropdown)
	tools_row.add_child(button_("⚽",place_ball))
	tools_row.add_child(button_("⚙",toggle_menu))
	# Settings drawer overlays only when requested, not the normal playfield.
	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu_panel.offset_left = -325
	menu_panel.offset_right = 325
	menu_panel.offset_top = -310
	menu_panel.offset_bottom = 310
	menu_panel.add_theme_stylebox_override("panel",panel_style(Color("#19362c"),24))
	menu_panel.hide()
	add_child(menu_panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation",12)
	menu_panel.add_child(menu)
	var mt := HBoxContainer.new()
	menu.add_child(mt)
	var mtitle := label_("RÉGLAGES & TESTS",27,Color("#c1e39e"))
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mt.add_child(mtitle)
	mt.add_child(button_("Fermer",toggle_menu))
	dribble_button = button_("Contrôle assisté : OUI",Callable(),true)
	dribble_button.toggle_mode = true
	dribble_button.button_pressed = true
	dribble_button.toggled.connect(func(on): dribble_button.text = "Contrôle assisté : OUI" if on else "Physique libre")
	menu.add_child(dribble_button)
	menu.add_child(button_("Accueil",func(): get_tree().change_scene_to_file("res://Main.tscn")))
	var modes := HBoxContainer.new()
	menu.add_child(modes)
	modes.add_child(button_("Caméra",change_camera))
	modes.add_child(button_("Replacer",reset_all))
	modes.add_child(button_("Ballon",place_ball))
	modes.add_child(button_("Effet",func(): player.queue_action("Tir_Enroule",20.0,3.4,15.0,"Tir enroulé",aim_goal())))
	anim_label = label_("Animation : Idle Naturel",20,Color("#adc3c5"))
	anim_label.clip_text = true
	menu.add_child(anim_label)
	var animrow := HBoxContainer.new()
	menu.add_child(animrow)
	dropdown = OptionButton.new()
	dropdown.clip_text = true
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dropdown.custom_minimum_size = Vector2(230,60)
	dropdown.add_theme_font_size_override("font_size",21)
	animrow.add_child(dropdown)
	animrow.add_child(button_("▶",preview_animation))
	animrow.add_child(button_("■",func(): player.stop_preview()))
	updater = preload("res://scripts/updater.gd").new()
	menu.add_child(updater)
	updater.update_available.connect(func(ver): status.text = "Mise à jour "+ver+" disponible • ouvre les réglages")
	# Visible ground marker, useful for finding the little ball on a portrait screen.
	ball_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.20
	ring.rings = 24
	ring.ring_segments = 8
	ball_marker.mesh = ring
	ball_marker_mat = StandardMaterial3D.new()
	ball_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball_marker_mat.albedo_color = Color("#e6d687")
	ball_marker.material_override = ball_marker_mat
	ball_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ball_marker)
	player.animation_changed.connect(func(c): anim_label.text = "Animation : "+c.replace("_"," "))
	player.action_feedback.connect(func(s): status.text = s)
	ball.struck.connect(func(s): status.text = "%s • %.0f km/h" % [ball.last_hit_kind,s*3.6])
	file_dialog = FileDialog.new()
	file_dialog.title = "Choisir un fichier GLB / glTF"
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.filters = PackedStringArray(["*.glb ; Modèle GLB","*.gltf ; Modèle glTF"])
	file_dialog.file_selected.connect(on_manual_file)
	add_child(file_dialog)
	get_window().files_dropped.connect(func(files): 
		for f in files:
			if f.get_extension().to_lower() in ["glb","gltf"]:
				on_manual_file(f)
				break)
	refresh_clips()
	DirAccess.make_dir_recursive_absolute(MODELS_DIR)
	refresh_saved_models()
	var cfg := ConfigFile.new()
	if cfg.load("user://football_lab.cfg") == OK:
		var saved: String = cfg.get_value("models","last","")
		if not saved.is_empty() and FileAccess.file_exists(saved):
			if import_glb(saved):
				refresh_saved_models(saved)

func action_button(t: String, cb: Callable, accent := false) -> Button:
	var b := button_(t,cb,accent)
	b.custom_minimum_size = Vector2(157,99)
	b.add_theme_font_size_override("font_size",23 if t != "RÉCUPÉRER" else 19)
	var normal := panel_style(Color("#397949") if accent else Color("#223b32"),48)
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_color = Color("#a1ba79") if accent else Color("#587b60")
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("pressed",panel_style(Color("#6d9d59"),48))
	b.add_theme_stylebox_override("hover",panel_style(Color("#3a6348"),48))
	return b

func toggle_menu() -> void:
	menu_panel.visible = not menu_panel.visible

func aim_goal() -> Vector3:
	if not player.assist:
		return player.direction
	var to_goal := Vector3(0,0,-52.5)-ball.position
	to_goal.y = 0
	var goal_dir := to_goal.normalized()
	if goal_dir.dot(player.direction) > 0.72:
		return player.direction.lerp(goal_dir,0.30).normalized()
	return player.direction

func refresh_clips() -> void:
	dropdown.clear()
	for n in player.animation_names():
		dropdown.add_item(n)
	if dropdown.item_count == 0:
		dropdown.add_item("Aucune animation")
		dropdown.disabled = true
	else:
		dropdown.disabled = false
	model_label.text = "%s  •  %d clips" % [import_name,player.animation_names().size()]

func open_glb() -> void:
	if OS.get_name() == "Android":
		# SAF gives content:// document URIs, including files in Downloads and cloud providers.
		var err := DisplayServer.file_dialog_show("Choisir un fichier GLB", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["* ; Tous les fichiers"]), native_file_selected)
		if err == OK:
			return
	file_dialog.popup_centered_ratio(0.8)

func native_file_selected(ok: bool, files: PackedStringArray, _filter: int) -> void:
	if ok and not files.is_empty():
		on_manual_file(files[0])

func remember_model(path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("models","last",path)
	cfg.save("user://football_lab.cfg")

func refresh_saved_models(selected := "") -> void:
	models_dropdown.clear()
	models_dropdown.add_item("Mes GLB • CHK")
	models_dropdown.set_item_metadata(0,"")
	var dir := DirAccess.open(MODELS_DIR)
	if dir == null:
		return
	var files := dir.get_files()
	for filename in files:
		if filename.get_extension().to_lower() != "glb":
			continue
		var p := MODELS_DIR.path_join(filename)
		models_dropdown.add_item(filename.get_basename())
		var i := models_dropdown.item_count-1
		models_dropdown.set_item_metadata(i,p)
		if selected == p:
			models_dropdown.select(i)

func select_saved_model(index: int) -> void:
	var path: String = models_dropdown.get_item_metadata(index)
	if path.is_empty():
		var packed := load("res://team/players/CHK-Nohan-Sorel-Kit-V1.1.glb") as PackedScene
		player.set_model(packed.instantiate(),false)
		import_name = "CHK • AG 30"
		refresh_clips()
		remember_model("")
		status.text = "Avatar CHK restauré"
	elif import_glb(path):
		remember_model(path)

func on_manual_file(path: String) -> void:
	# The Android system file picker can return a content URI, not a filesystem name.
	# Validate the actual binary header, not the extension, then copy to the app's local library.
	var source := FileAccess.open(path,FileAccess.READ)
	if source == null:
		status.text = "Impossible de lire ce fichier"
		return
	var length := source.get_length()
	var header := source.get_buffer(12)
	if header.size() < 12 or header.slice(0,4).get_string_from_ascii() != "glTF":
		source.close()
		if path.get_extension().to_lower() == "gltf" and OS.get_name() != "Android":
			import_glb(path)
		else:
			status.text = "Choisis un fichier GLB valide"
		return
	if length < 20 or length > MAX_GLB_BYTES or header.decode_u32(4) != 2 or header.decode_u32(8) != length:
		source.close()
		status.text = "GLB incomplet, invalide ou trop volumineux (180 Mo max)"
		return
	var base := path.uri_decode().get_file().get_basename().validate_filename()
	if base.is_empty() or base.length() > 45 or path.uri_decode().get_extension().to_lower() != "glb":
		base = "Avatar_GL"
	var filename := "%s_%d.glb" % [base,int(Time.get_unix_time_from_system())]
	var local := MODELS_DIR.path_join(filename)
	var target := FileAccess.open(local,FileAccess.WRITE)
	if target == null:
		source.close()
		status.text = "Stockage local indisponible"
		return
	target.store_buffer(header)
	var remaining := length - 12
	while remaining > 0:
		var chunk := source.get_buffer(mini(1048576, remaining))
		if chunk.is_empty():
			break
		target.store_buffer(chunk)
		remaining -= chunk.size()
	source.close()
	target.close()
	if remaining != 0:
		DirAccess.remove_absolute(local)
		status.text = "Copie du GLB incomplète"
		return
	if import_glb(local):
		remember_model(local)
		refresh_saved_models(local)
		status.text = "GLB intégré et enregistré • %d animations" % player.animation_names().size()
	else:
		DirAccess.remove_absolute(local)

func import_glb(path: String) -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_file(path,state)
	if err != OK:
		status.text = "Import impossible : %s" % error_string(err)
		return false
	var scene := document.generate_scene(state)
	if scene == null or not scene is Node3D:
		status.text = "GLB vide ou non compatible"
		return false
	player.set_model(scene,true)
	import_name = path.get_file().get_basename().left(24)
	refresh_clips()
	status.text = "GLB importé • %d animations" % player.animation_names().size()
	return true

func preview_animation() -> void:
	if not dropdown.disabled:
		player.preview(dropdown.get_item_text(dropdown.selected))
		status.text = "Aperçu animation • déplace-toi pour quitter"

func place_ball() -> void:
	ball.reset_to(player.position+player.direction*0.52+player.right_of(player.direction)*0.13+Vector3.UP*0.12)
	goal_latched = false
	player.auto_chase = false
	player.action.clear()
	status.text = "Ballon replacé pour le test"

func reset_all() -> void:
	player.reset_at(reset_player_position)
	ball.reset_to(reset_ball_position)
	goal_latched = false
	previous_ball_z = reset_ball_position.z
	goal_count = 0
	status.text = "Terrain réinitialisé"
	goal_label.text = "BUTS  0"

func change_camera() -> void:
	cam_mode = (cam_mode+1)%3

func begin_charge() -> void:
	charging = true
	charge = 0.0

func release_shot() -> void:
	if not charging: return
	charging = false
	var speed := lerpf(12.0,31.0,charge)
	player.queue_action("Frappe_Puissante" if charge > 0.6 else "Tir_Droit",speed,lerpf(0.7,5.1,charge),2.0,"Tir",aim_goal())
	charge = 0
	power_bar.value = 0

func pass_ball() -> void:
	player.queue_action("Passe_Courte_Droite",7.0,0.18,0,"Passe")

func cross_ball() -> void:
	var target := Vector3(0,0,-43)-ball.position
	target.y = 0
	player.queue_action("Centre_Gauche",17.0,7.5,9.0,"Centre",player.direction.lerp(target.normalized(),0.45).normalized() if player.assist and target.normalized().dot(player.direction) > 0.25 else player.direction)

func tapped(key: int) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var prev: bool = keys.get(key,false)
	keys[key] = now
	return now and not prev

func _physics_process(dt: float) -> void:
	if not is_instance_valid(player): return
	var m := joystick.value
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_UP): m.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): m.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_LEFT): m.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): m.x += 1
	player.motion = m.limit_length(1)
	player.sprint = sprint_button.button_pressed or Input.is_physical_key_pressed(KEY_SHIFT)
	player.assist = dribble_button.button_pressed
	player.dribble = Input.is_physical_key_pressed(KEY_CTRL)
	if menu_panel.visible:
		player.motion = Vector2.ZERO
	var shot_now := Input.is_physical_key_pressed(KEY_SPACE)
	if shot_now and not shot_keyboard_was: begin_charge()
	if not shot_now and shot_keyboard_was: release_shot()
	shot_keyboard_was = shot_now
	if tapped(KEY_E): pass_ball()
	if tapped(KEY_C): cross_ball()
	if tapped(KEY_F): player.queue_action("Crochet_Gauche",0,0,0,"Feinte")
	if tapped(KEY_R): reset_all()
	if tapped(KEY_B): place_ball()
	if tapped(KEY_V): change_camera()
	if charging:
		charge = minf(1.0,charge+dt/0.8)
		power_bar.value = charge
	var p := ball.position
	speed_label.text = "%.0f km/h" % (ball.linear_velocity.length()*3.6)
	var distance := Vector2(p.x-player.position.x,p.z-player.position.z).length()
	possession_label.text = "●  BALLON À PORTÉE" if player.possession else ("↗  RÉCUPÉRATION • %.1f m" % distance if player.auto_chase else "○  BALLON LIBRE • %.1f m" % distance)
	possession_label.modulate = Color("#a4e68a") if player.possession else Color("#d6dbca")
	ball_marker.position = Vector3(p.x,0.035,p.z)
	ball_marker.visible = distance > 1.8
	ball_marker_mat.albedo_color = Color("#a9e77d") if player.possession else Color("#f3cd68")
	var goal_line := 52.5+LabFootball.RADIUS
	if not goal_latched and absf(previous_ball_z) < goal_line and absf(p.z) >= goal_line and absf(p.x) < 3.66-LabFootball.RADIUS and p.y < 2.44-LabFootball.RADIUS:
		goal_latched = true
		goal_count += 1
		goal_label.text = "BUTS  %d" % goal_count
		status.text = "BUT !"
		player.queue_action("Celebration_But",0,0,0,"BUT !")
	if absf(p.z) < 51.0:
		goal_latched = false
	previous_ball_z = p.z
	if p.y < -2 or absf(p.x) > 45 or absf(p.z) > 66:
		status.text = "Ballon hors terrain • bouton Ballon"
		ball.reset_to(player.position+player.direction*0.52+player.right_of(player.direction)*0.13+Vector3.UP*0.12)

func _process(dt: float) -> void:
	if not is_instance_valid(camera): return
	var pos := player.position
	var local_ball := player.flat(ball.position-pos).limit_length(4.0) if ball.position.distance_to(pos) < 10.0 else Vector3.ZERO
	var target := pos+Vector3(0,0.85,-1.7)+local_ball*0.27
	var desired := pos+Vector3(0,2.65,4.7)+local_ball*0.13
	if cam_mode == 1:
		desired = pos+Vector3(0,7.5,10.5)
		target = pos+Vector3(0,0.8,-3.5)
	elif cam_mode == 2:
		desired = pos+Vector3(0,1.65,4.3)
		target = pos+Vector3(0,1.1,-2.0)
	camera.position = camera.position.lerp(desired,minf(1.0,dt*5.0))
	camera_target = camera_target.lerp(target,minf(1.0,dt*7.0))
	camera.look_at(camera_target,Vector3.UP)
