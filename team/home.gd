extends Control
func _ready() -> void:
	var bg:=ColorRect.new()
	bg.color=Color("#0c1c25")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,36)
	add_child(margin)
	var box:=VBoxContainer.new()
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",25)
	margin.add_child(box)
	var crest:=TextureRect.new()
	crest.texture=preload("res://team/assets/club_chk.png")
	crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size=Vector2(0,230)
	box.add_child(crest)
	var title:=Label.new()
	title.text="CHK FOOTBALL LAB"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",40)
	title.add_theme_color_override("font_color",Color("#d3f4ee"))
	box.add_child(title)
	var desc:=Label.new()
	desc.text="CENTRE D’ENTRAÎNEMENT\n6 CONTRE 6  •  12 JOUEURS"
	desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size",23)
	desc.add_theme_color_override("font_color",Color("#9ab7bf"))
	box.add_child(desc)
	var gap:=Control.new()
	gap.custom_minimum_size.y=50
	box.add_child(gap)
	add_btn(box,"ENTRAÎNEMENT COLLECTIF","res://team/Training.tscn",true)
	add_btn(box,"LABORATOIRE INDIVIDUEL","res://Individual.tscn",false)
	var note:=Label.new()
	note.text="Version test 0.5.0  •  SYNC 30 NUMÉRIQUE"
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size",18)
	note.add_theme_color_override("font_color",Color("#9ab7bf"))
	box.add_child(note)
func add_btn(parent: Node,text: String,path: String,primary: bool) -> void:
	var b:=Button.new()
	b.text=text
	b.custom_minimum_size.y=108
	b.add_theme_font_size_override("font_size",25)
	for kind in ["normal","hover","pressed"]:
		var panel:=StyleBoxFlat.new()
		panel.bg_color=Color("#186d63") if primary else Color("#243e49")
		if kind=="pressed": panel.bg_color=Color("#32988b")
		panel.set_corner_radius_all(18)
		b.add_theme_stylebox_override(kind,panel)
	b.pressed.connect(func(): get_tree().change_scene_to_file(path))
	parent.add_child(b)
