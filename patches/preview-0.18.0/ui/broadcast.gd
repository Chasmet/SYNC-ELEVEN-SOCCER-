extends Control
const S = preload("res://ui/style.gd")
const Kits = preload("res://team/club_kits.gd")
const INK:= Color("#071a22")
const NAVY:= Color("#09232df8")
const WHITE:= Color("#f6faf8")
const MINT:= Color("#77f0d1")
const GOLD:= Color("#ffd487")
const WIDTH:= 366.0
const GOAL_SECONDS:= 1.55
var game
var crests: Array [Texture2D] = []
var shirts: Array [Color] = []
var clubs: Array [String] = []
var result:= Vector2i.ZERO
var clock:= -1
var selected_id:= 0
var attacking:= false
var stamina:= 100
var replay:= false
var finished:= false
var scorer:= -1
var goal_age:= 0.0
var lower_third:= ""
var panel: StyleBoxFlat
var small_panel: StyleBoxFlat
var clock_panel: StyleBoxFlat
func setup(match_node: Control) -> void:
	game = match_node
	name = "Broadcast"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.move_child(self, game.camera_settings.get_index())
	game.scoreboard.hide()
	game.possession.self_modulate.a = 0.0
	panel = S.panel(NAVY, 8, Color("#ffffff33"), 1, 0)
	panel.shadow_color = Color("#02121c55")
	panel.shadow_size = 4
	panel.shadow_offset = Vector2(0, 2)
	clock_panel = S.panel(Color("#143943"), 6, Color.TRANSPARENT, 0, 0)
	small_panel = S.panel(Color("#081c27e8"), 5, Color("#ffffff23"), 1, 0)
	for side in 2:
		var profile: Dictionary = game.players [side * game.roster_size + 1].data
		var badge: Texture2D = Kits.CREST if side == 0 else Kits.CREST_EXAMPLE
		var shirt:= Color.html(Kits.PALETTES.CHK.home [0] if side == 0 else Kits.PALETTES.EXEMPLE.third [0])
		var title:= str(game.team_names [side])
		if game.career_mode:
			var code:= str(profile.crest)
			badge = load("res://career/assets/" + code + ".png") as Texture2D
			shirt = Color.html(str(profile.kit [0]))
			title = str(game.career_state.clubs [code].name)
		crests.append(badge)
		shirts.append(shirt)
		clubs.append(title)
	_style_controls()
	resized.connect(_layout)
	_layout()
	_process(0.0)
func _style_controls() -> void:
	var box:= S.panel(Color("#091f29e6"), 6, Color("#ffffff26"), 1, 0)
	game.status.add_theme_stylebox_override("normal", box)
	game.status.add_theme_font_override("font", S.BOLD)
	game.status.add_theme_font_size_override("font_size", 17)
	game.status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for b: Button in [game.pause_button, game.skip_replay_button, game.finish_button]:
		var final_action: bool = b == game.finish_button
		b.add_theme_font_override("font", S.BOLD)
		b.add_theme_font_size_override("font_size", 19)
		for state in ["normal", "hover", "pressed"]:
			var bg:= MINT if final_action else NAVY
			if state != "normal":
				bg = bg.lightened(0.14)
			b.add_theme_stylebox_override(state, S.panel(bg, 8, Color("#ffffff44"), 1, 6))
			b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", INK if final_action else WHITE)
func _layout() -> void:
	if not game:
		return
	var edge: Vector2 = game.pad.inset
	var left: float = edge.x + 8.0 + WIDTH + 14.0
	var right: float = size.x - edge.x - 164.0
	var wide: bool = right - left >= 310.0
	var center: float = clampf(size.x / 2.0, left + 155.0, right - 155.0) if wide else size.x / 2.0
	game.status.position = Vector2(roundf(center - 155.0), edge.y + (10.0 if wide else 98.0))
	game.status.size = Vector2(310.0, 36.0)
	queue_redraw()
func _process(delta: float) -> void:
	if not game or not is_instance_valid(game.selected):
		return
	visible = not game.paused
	if not visible:
		return
	var now:= Vector2i(game.score [0], game.score [1])
	var tick:= int(game.match_time)
	var current: int = game.selected.get_instance_id()
	var attack: bool = game.attack_phase()
	var energy:= roundi(100.0 * float(game.selected.brain.energy))
	if stamina != energy:
		stamina = energy
		queue_redraw()
	if now != result:
		if now.x > result.x or now.y > result.y:
			scorer = 0 if now.x > result.x else 1
			goal_age = 0.0
			lower_third = clubs [scorer]
			if is_instance_valid(game.last_kicker) and game.last_kicker.team == scorer and game.ball.last_hit_kind == "Tir":
				lower_third = "%s   ·   %s" % [clubs [scorer], game.last_kicker.data.nom]
		else:
			scorer = -1
		result = now
		queue_redraw()
	if replay != game.replay_active or finished != game.match_over or clock != tick or selected_id != current or attack != attacking:
		replay = game.replay_active
		finished = game.match_over
		clock = tick
		selected_id = current
		attacking = attack
		queue_redraw()
	if scorer >= 0:
		goal_age += delta
		if goal_age >= GOAL_SECONDS or(not replay and game.restart_timer <= 0):
			scorer = -1
		queue_redraw()
	if replay:
		queue_redraw()
	game.status.self_modulate.a = 0.0 if replay or scorer >= 0 else 1.0
func _text(value: String, area: Rect2, face: Font, pts: int, color: Color) -> void:
	while pts > 12 and face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x > area.size.x:
		pts -= 1
	var baseline:= area.get_center().y + (face.get_ascent(pts) - face.get_descent(pts)) * 0.5
	draw_string(face, Vector2(area.position.x, roundf(baseline)), value, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, pts, color)
func _draw() -> void:
	if not game or crests.size() != 2 or not is_instance_valid(game.selected):
		return
	var origin: Vector2 = game.pad.score_origin.round()
	draw_set_transform(origin)
	draw_style_box(panel, Rect2(0, 0, WIDTH, 48))
	draw_style_box(clock_panel, Rect2(283, 3, 80, 42))
	for i in 2:
		var offset:= 0.0 if i == 0 else 180.0
		draw_rect(Rect2(offset + 6, 43, 89, 4), shirts [i])
		draw_rect(Rect2(offset + 6, 42, 89, 1), Color("#ffffff33"))
		var badge_x:= 4.0 if i == 0 else 235.0
		if crests [i]:
			draw_texture_rect(crests [i], Rect2(badge_x, 1, 42, 42), false)
		_text(str(game.team_names [i]), Rect2(46 if i == 0 else 183, 0, 51, 44), S.DISPLAY, 26, WHITE)
	var flare:= clampf(1.0 - goal_age * 1.7, 0.0, 1.0) if scorer >= 0 else 0.0
	draw_colored_polygon(PackedVector2Array([Vector2(102, 0), Vector2(183, 0), Vector2(178, 48), Vector2(97, 48)]), WHITE.lerp(GOLD, flare))
	for i in 2:
		_text(str(result [i]), Rect2(103 + 42 * i, 0, 32, 46), S.DISPLAY, 32, INK)
	draw_rect(Rect2(136, 23, 8, 3), INK)
	_text("%02d:%02d" % [clock / 60, clock % 60], Rect2(284, 1, 78, 44), S.DISPLAY, 26, MINT)
	if scorer >= 0:
		_goal(origin)
	elif not finished and not replay:
		_selection()
	if replay:
		_replay()
	draw_set_transform(Vector2.ZERO)
func _selection() -> void:
	var data: Dictionary = game.selected.data
	var accent:= MINT if attacking else GOLD
	draw_style_box(small_panel, Rect2(0, 52, 267, 32))
	draw_rect(Rect2(0, 56, 3, 24), accent)
	draw_rect(Rect2(5, 85, 257, 4), Color("#09232dcf"))
	var bar_color:= MINT if stamina > 50 else(GOLD if stamina > 28 else Color("#ff906b"))
	draw_rect(Rect2(5, 85, 257 * clampf(stamina * 0.01, 0, 1), 4), bar_color)
	_text("%02d" % int(data.number), Rect2(4, 51, 38, 32), S.DISPLAY, 21, accent)
	_text(str(data.nom), Rect2(42, 51, 126, 32), S.BOLD, 18, WHITE)
	draw_rect(Rect2(172, 59, 1, 18), Color("#ffffff44"))
	_text("ATTAQUE" if attacking else "DÉFENSE", Rect2(177, 51, 85, 32), S.DISPLAY, 19, accent)
func _goal(origin: Vector2) -> void:
	var entry:= 1.0 - pow(1.0 - clampf(goal_age / 0.2, 0.0, 1.0), 3.0)
	var leave:= smoothstep(GOAL_SECONDS - 0.25, GOAL_SECONDS, goal_age)
	var lift:= (1.0 - entry + leave) * 14.0
	draw_set_transform(origin + Vector2(0, 54 + lift), 0.0, Vector2(1.0, maxf(0.001, entry - leave)))
	draw_style_box(small_panel, Rect2(0, 0, WIDTH, 43))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(72, 0), Vector2(66, 43), Vector2(0, 43)]), GOLD)
	draw_rect(Rect2(74, 5, 5, 33), shirts [scorer])
	_text("BUT", Rect2(0, -1, 66, 43), S.DISPLAY, 29, INK)
	_text(lower_third, Rect2(86, -1, 272, 43), S.BOLD, 18, WHITE)
	draw_set_transform(origin)
func _replay() -> void:
	if game.replay_frames.size() < 2:
		return
	var start: float = game.replay_frames [0].time
	var end: float = game.replay_frames [-1].time
	var progress:= clampf((game.replay_time - start) / maxf(end - start, 0.001), 0.0, 1.0)
	var x: float = size.x - game.pad.score_origin.x * 2.0 - 124.0
	draw_style_box(small_panel, Rect2(x, 0, 124, 40))
	for i in 2:
		var at:= Vector2(x + 24 + i * 9, 18)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(0, 6), at + Vector2(-9, 0)]), GOLD)
	_text("RALENTI", Rect2(x + 37, -2, 80, 40), S.DISPLAY, 21, WHITE)
	draw_rect(Rect2(x + 4, 37, 116 * progress, 3), GOLD)
