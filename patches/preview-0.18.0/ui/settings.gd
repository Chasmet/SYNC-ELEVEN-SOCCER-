extends Control
const S = preload("res://ui/style.gd")
const CameraDirector = preload("res://team/match_camera.gd")
var camera:= CameraDirector.new()
var status_label: Label
var checked_label: Label
var check_button: Button
var install_button: Button
var cancel_button: Button
var bar: ProgressBar
var automatic: CheckButton
var content: VBoxContainer
var section_buttons: Array [Button] = []
var tabs: Array [Control] = []
func _ready() -> void:
	theme = S.theme_()
	S.full_bg(self)
	camera.read_settings()
	var margin:= MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer:= VBoxContainer.new()
	outer.add_theme_constant_override("separation", 22)
	margin.add_child(outer)
	var header:= HBoxContainer.new()
	outer.add_child(header)
	var back:= S.button_("‹  Accueil", func(): get_tree().change_scene_to_file("res://Main.tscn"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 168
	header.add_child(back)
	var page_title:= S.label_("RÉGLAGES", 46, S.PAPER, S.DISPLAY)
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(page_title)
	var selectors:= HBoxContainer.new()
	selectors.add_theme_constant_override("separation", 8)
	outer.add_child(selectors)
	for index in range(3):
		var b:= S.button_(["Mises à jour", "Caméra", "Image et son"] [index], func(): show_tab(index))
		b.custom_minimum_size.y = 72
		b.add_theme_font_size_override("font_size", 22)
		selectors.add_child(b)
		section_buttons.append(b)
	var scroll:= ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)
	build_update()
	build_camera()
	build_display()
	show_tab(0)
	var footer:= S.label_("SYNC ELEVEN SOCCER  •  " + Updates.VERSION_NAME, 18, S.MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(footer)
	Updates.changed.connect(refresh)
	refresh()
func panel_tab() -> VBoxContainer:
	var tab:= VBoxContainer.new()
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 18)
	content.add_child(tab)
	tabs.append(tab)
	return tab
func card(parent: Node) -> VBoxContainer:
	var p:= PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var box:= VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	p.add_child(box)
	return box
func paragraph(parent: Node, text: String, color: Color = S.MUTED) -> Label:
	var l:= S.label_(text, 22, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l
func show_tab(index: int) -> void:
	for i in range(tabs.size()):
		tabs [i].visible = i == index
		var b:= section_buttons [i]
		var col:= S.GOLD if i == index else S.CARD
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, S.panel(col, 14, Color("#45615c"), 1, 10))
		for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(state, S.INK if i == index else S.PAPER)
func build_update() -> void:
	var tab:= panel_tab()
	var version_card:= card(tab)
	version_card.add_child(S.heading("VERSION INSTALLÉE"))
	version_card.add_child(S.label_(Updates.VERSION_NAME, 64, S.PAPER, S.DISPLAY))
	paragraph(version_card, "Version Android Preview • code " + str(Updates.VERSION_CODE))
	var box:= card(tab)
	box.add_child(S.heading("MISE À JOUR AUTOMATIQUE"))
	automatic = CheckButton.new()
	automatic.text = "Vérification automatique"
	automatic.button_pressed = Updates.auto_check
	automatic.custom_minimum_size.y = 66
	automatic.toggled.connect(Updates.set_automatic)
	box.add_child(automatic)
	paragraph(box, "Vérification du canal GitHub Preview au démarrage puis toutes les 6 heures. Les APK reçus dans CHK s’installent séparément.")
	checked_label = paragraph(box, "Dernière vérification : jamais")
	status_label = paragraph(box, "", S.PAPER)
	status_label.add_theme_font_override("font", S.BOLD)
	check_button = S.button_("Vérifier les mises à jour", Updates.check_updates)
	box.add_child(check_button)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 38
	bar.show_percentage = false
	box.add_child(bar)
	install_button = S.button_("Télécharger et installer", Updates.download_or_install, true)
	box.add_child(install_button)
	cancel_button = S.button_("Annuler le téléchargement", Updates.cancel_download)
	box.add_child(cancel_button)
	var note:= card(tab)
	note.add_child(S.heading("INSTALLATION"))
	paragraph(note, "Android demande une confirmation. Une mise à jour conserve ton équipe, ta carrière et tes réglages si la signature est identique. Ne désinstalle pas le jeu.")
func build_camera() -> void:
	var tab:= panel_tab()
	var box:= card(tab)
	box.add_child(S.heading("CAMÉRA DE MATCH"))
	var choices:= OptionButton.new()
	choices.custom_minimum_size.y = 74
	for n in CameraDirector.NAMES: choices.add_item(n)
	choices.select(camera.mode)
	box.add_child(choices)
	var desc:= paragraph(box, CameraDirector.DESCRIPTIONS [camera.mode])
	choices.item_selected.connect(func(index: int):
		camera.mode = index
		desc.text = CameraDirector.DESCRIPTIONS [index]
		camera.store_settings())
	for param in ["Zoom", "Hauteur"]:
		var value:= camera.zoom if param == "Zoom" else camera.height
		var label:= S.label_(param + "  " + str(roundi(value * 100)) + " %", 24, S.PAPER, S.BOLD)
		box.add_child(label)
		var slider:= HSlider.new()
		slider.min_value = 0.85
		slider.max_value = CameraDirector.MAX_ZOOM if param == "Zoom" else 1.15
		slider.step = 0.01
		slider.value = value
		slider.custom_minimum_size.y = 60
		box.add_child(slider)
		slider.value_changed.connect(func(v: float):
			if param == "Zoom": camera.zoom = v
			else: camera.height = v
			label.text = param + "  " + str(roundi(v * 100)) + " %"
			camera.store_settings())
	var replays:= CheckButton.new()
	replays.text = "Ralenti automatique après un but"
	replays.add_theme_font_size_override("font_size", 22)
	replays.custom_minimum_size.y = 65
	replays.button_pressed = camera.auto_replay
	replays.toggled.connect(func(on: bool): camera.auto_replay = on; camera.store_settings())
	box.add_child(replays)
	paragraph(box, "Ces réglages s’appliquent aux prochains matchs et entraînements.")
func build_display() -> void:
	var tab:= panel_tab()
	var audio:= card(tab)
	audio.add_child(S.heading("SON"))
	volume_slider(audio, "Volume général", &"sound")
	audio.add_child(HSeparator.new())
	volume_slider(audio, "Commentaires", &"commentary")
	volume_slider(audio, "Supporters et tribunes", &"crowd")
	volume_slider(audio, "Musique", &"music")
	volume_slider(audio, "Bruits de jeu", &"effects")
	var box:= card(tab)
	box.add_child(S.heading("IMAGE"))
	paragraph(box, "Limite d’images par seconde", S.PAPER)
	var fps:= OptionButton.new()
	fps.custom_minimum_size.y = 74
	for n in [30, 60, 90]: fps.add_item(str(n) + " FPS", n)
	fps.select([30, 60, 90].find(Preferences.fps))
	box.add_child(fps)
	fps.item_selected.connect(func(index: int): Preferences.fps = fps.get_item_id(index); Preferences.store())
	var smooth_edges:= CheckButton.new()
	smooth_edges.name = "MSAA"
	smooth_edges.text = "Anticrénelage 2×"
	smooth_edges.custom_minimum_size.y = 66
	smooth_edges.button_pressed = Preferences.msaa
	smooth_edges.toggled.connect(func(on: bool):
		Preferences.msaa = on
		Preferences.store())
	box.add_child(smooth_edges)
	paragraph(box, "Lisse les contours dès le prochain match. Désactive cette option si le jeu ralentit.")
func volume_slider(parent: VBoxContainer, title: String, key: StringName) -> void:
	var master:= key == &"sound"
	var tint:= S.GOLD if master else S.MINT
	var group:= VBoxContainer.new()
	group.add_theme_constant_override("separation", 0)
	parent.add_child(group)
	var row:= HBoxContainer.new()
	group.add_child(row)
	row.add_child(S.label_(title, 24, S.PAPER, S.BOLD))
	var percent:= S.label_("", 24, tint, S.BOLD)
	percent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	var slider:= HSlider.new()
	slider.name = key
	slider.max_value = 100.0 if master else 1.0
	slider.step = 1.0 if master else 0.01
	slider.value = float(Preferences.get(key))
	slider.custom_minimum_size.y = 60
	slider.scrollable = false
	slider.add_theme_stylebox_override("slider", S.panel(Color("#345158"), 6, Color.TRANSPARENT, 0, 5))
	slider.add_theme_stylebox_override("grabber_area", S.panel(tint, 6, Color.TRANSPARENT, 0, 5))
	slider.add_theme_stylebox_override("grabber_area_highlight", S.panel(tint.lightened(0.12), 6, Color.TRANSPARENT, 0, 5))
	group.add_child(slider)
	percent.text = "%d %%" % roundi(100.0 * slider.ratio)
	slider.value_changed.connect(func(v: float):
		if master: Preferences.sound = roundi(v)
		else: Preferences.set(key, v)
		percent.text = "%d %%" % roundi(100.0 * slider.ratio)
		Preferences.store())
func refresh() -> void:
	if not is_instance_valid(status_label): return
	status_label.text = Updates.status
	checked_label.text = "Dernière vérification : " + (Updates.last_check if not Updates.last_check.is_empty() else "jamais")
	automatic.set_pressed_no_signal(Updates.auto_check)
	check_button.disabled = Updates.state in ["checking", "downloading", "verifying", "ready"]
	bar.visible = Updates.state in ["downloading", "verifying", "ready"]
	bar.value = Updates.progress
	install_button.visible = Updates.state in ["available", "ready"]
	install_button.text = "Installer la mise à jour" if Updates.state == "ready" else "Télécharger et installer"
	cancel_button.visible = Updates.state == "downloading"
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		get_tree().change_scene_to_file("res://Main.tscn")
