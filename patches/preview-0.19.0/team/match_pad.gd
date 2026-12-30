extends Control
const ATTACK = ["Passe", "Tir", "Profondeur", "Centre", "Sprint"]
const DEFEND = ["Tacle\ndebout", "Tacle\nglissé", "Changer", "Presser", "Sprint"]
const RADIUS = [57.0, 54.0, 51.0, 46.0, 49.0]
const CORNER = [Vector2(193, 83), Vector2(87, 193), Vector2(298, 175), Vector2(198, 267), Vector2(69, 69)]
const GREEN = Color("#74ffe0")
const AMBER = Color("#ffce78")
const INK = Color("#09202b")
# A first short tap is delayed just long enough to disambiguate a genuine double tap.
const DOUBLE_WINDOW := 0.24
const LONG_PRESS := 0.32
const SHOT_FULL := 0.78
const BURST_WINDOW := 0.30
const BURST_LENGTH := 1.35
const BURST_RECOVERY := 2.8
var attack_finger := -100
var attack_index := -1
var attack_owner: TrainingPlayer
var press_age := 0.0
var second_tap := false
var tap_pending: Dictionary = {}
var sprint_window := 0.0
var burst_remaining := 0.0
var burst_cooldown := 0.0
var burst_owner: TrainingPlayer
var game
var fingers: Dictionary = { }
var shooting:= false
var shot_age:= 0.0
var charge_owner: TrainingPlayer
var pad_origin:= Vector2.ZERO
var pad_finger:= -100
var inset:= Vector2(18, 12)
var flash:= 0.0
var old_message:= ""
var show_map:= true
var previous_attack:= true
var scale_pad:= 1.0
var score_origin:= Vector2.ZERO
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	layout()
func layout() -> void:
	if size.x < 1 or not game: return
	inset = Vector2(16, 12)
	if OS.has_feature("android"):
		var bounds:= DisplayServer.get_display_safe_area()
		var pixels:= DisplayServer.screen_get_size()
		if bounds.size.x > 0 and pixels.x > 0 and(pixels.x > pixels.y) == (size.x > size.y):
			inset.x = maxf(16, maxf(bounds.position.x, pixels.x - bounds.end.x) * size.x / pixels.x + 8)
			inset.y = maxf(12, maxf(bounds.position.y, pixels.y - bounds.end.y) * size.y / pixels.y + 6)
	scale_pad = clampf(minf((size.x - inset.x * 2) / 790.0, (size.y - inset.y * 2) / 665.0), 0.77, 1.0)
	score_origin = inset + Vector2(8, 5)
	game.scoreboard.position = score_origin + Vector2(9, 0)
	game.scoreboard.size = Vector2(257, 45)
	game.possession.position = score_origin + Vector2(0, 47)
	game.possession.size = Vector2(274, 33)
	game.status.position = Vector2(size.x / 2 - 172, inset.y + 7) if size.x > 1040 else Vector2(size.x / 2 - 172, inset.y + 93)
	game.status.size = Vector2(344, 36)
	if game.pause_button:
		game.pause_button.position = Vector2(size.x - inset.x - 150, inset.y + 4)
		game.pause_button.size = Vector2(144, 54)
	if game.skip_replay_button:
		game.skip_replay_button.position = size - inset - Vector2(242, 76)
		game.skip_replay_button.size = Vector2(232, 64)
	if game.finish_button:
		game.finish_button.position = Vector2(size.x * 0.5 - 145, size.y * 0.5 + 22)
		game.finish_button.size = Vector2(290, 66)
	reset_inputs()
func anchor_stick() -> Vector2:
	return Vector2(inset.x + 147 * scale_pad, size.y - inset.y - 139 * scale_pad)
func center(i: int) -> Vector2:
	return size - inset - CORNER [i] * scale_pad
func held(i: int) -> bool:
	return fingers.values().has(i)
func caption(i: int) -> String:
	if i == 4 and boosted(): return "Turbo"
	return ATTACK [i] if game.attack_phase() else DEFEND [i]
func boosted() -> bool:
	return burst_remaining > 0.0 and is_instance_valid(burst_owner) and game.selected == burst_owner
func sprinting() -> bool:
	return held(4) or boosted()
func cancel_attack() -> void:
	attack_finger = -100
	attack_index = -1
	attack_owner = null
	press_age = 0.0
	second_tap = false
	tap_pending.clear()
	shooting = false
	charge_owner = null
	shot_age = 0.0
func dispatch_tap() -> void:
	if tap_pending.is_empty(): return
	var tap := tap_pending.duplicate()
	tap_pending.clear()
	if game.attack_phase() and game.selected == tap.owner:
		game.request_attack(tap.index, tap.force, "simple")
func begin_attack(id: int, index: int) -> void:
	if attack_index >= 0: return
	second_tap = not tap_pending.is_empty() and tap_pending.index == index and tap_pending.owner == game.selected
	if second_tap: tap_pending.clear()
	elif not tap_pending.is_empty(): dispatch_tap()
	attack_finger = id
	attack_index = index
	attack_owner = game.selected
	press_age = 0.0
	if index == 1:
		shot_age = 0.0
		charge_owner = attack_owner
		shooting = true
func begin_sprint() -> void:
	if sprint_window > 0.0 and burst_cooldown <= 0.0 and is_instance_valid(game.selected) and game.selected.brain.energy > 0.36:
		burst_owner = game.selected
		burst_remaining = BURST_LENGTH
		burst_cooldown = BURST_RECOVERY
		sprint_window = 0.0
	else:
		sprint_window = BURST_WINDOW
func finish_attack(id: int, cancelled: bool) -> void:
	if id != attack_finger: return
	var index := attack_index
	var owner := attack_owner
	var age := press_age
	var doubled := second_tap
	attack_finger = -100
	attack_index = -1
	attack_owner = null
	press_age = 0.0
	second_tap = false
	shooting = false
	charge_owner = null
	shot_age = 0.0
	if cancelled or not game.attack_phase() or game.selected != owner: return
	var force := clampf(age / SHOT_FULL, 0.08, 1.0) if index == 1 else 0.15
	if age >= LONG_PRESS:
		game.request_attack(index, force, "long")
	elif doubled:
		game.request_attack(index, force, "double")
	else:
		tap_pending = {"index": index, "owner": owner, "force": force, "remaining": DOUBLE_WINDOW}
func advance_gestures(dt: float) -> void:
	sprint_window = maxf(0.0, sprint_window - dt)
	burst_cooldown = maxf(0.0, burst_cooldown - dt)
	burst_remaining = maxf(0.0, burst_remaining - dt)
	if game.selected != burst_owner: burst_remaining = 0.0
	if game.paused or game.replay_active or game.match_over or game.restart_timer > 0 or game.foul_pause > 0:
		cancel_attack()
		burst_remaining = 0.0
		sprint_window = 0.0
		return
	if not game.attack_phase():
		cancel_attack()
		return
	if attack_index >= 0:
		if game.selected != attack_owner: cancel_attack()
		else:
			press_age += dt
			if shooting: shot_age = press_age
	if not tap_pending.is_empty():
		if game.selected != tap_pending.owner: tap_pending.clear()
		else:
			tap_pending.remaining -= dt
			if tap_pending.remaining <= 0.0: dispatch_tap()
func reset_inputs() -> void:
	fingers.clear()
	pad_finger = -100
	cancel_attack()
	sprint_window = 0.0
	burst_remaining = 0.0
	burst_cooldown = 0.0
	burst_owner = null
	if game:
		game.pressure = false
		if game.joystick: game.joystick.finish()
func steer_stick(point: Vector2) -> void:
	var v:= (point - pad_origin) / (78.0 * scale_pad)
	if v.length() > 1.24:
		pad_origin = point - v.normalized() * 96.0 * scale_pad
	game.joystick.value = v.normalized() * clampf((v.length() - 0.09) / 0.85, 0, 1)
func down(id: int, point: Vector2) -> bool:
	sync_phase()
	if fingers.has(id) or id == pad_finger: return true
	if pad_finger == -100 and point.x < size.x * 0.43 and point.y > size.y - 335 * scale_pad - inset.y:
		pad_finger = id
		pad_origin = point
		game.joystick.active = true
		game.joystick.finger = id
		if point.distance_to(anchor_stick()) < 106 * scale_pad: pad_origin = anchor_stick()
		steer_stick(point)
		return true
	var nearest:= -1
	var d:= INF
	for i in 5:
		var ratio: float = point.distance_to(center(i)) / (RADIUS [i] * scale_pad)
		if ratio < 1.17 and ratio < d:
			d = ratio
			nearest = i
	if nearest == -1: return false
	if held(nearest): return true
	fingers [id] = nearest
	if nearest == 4:
		begin_sprint()
		return true
	if game.attack_phase():
		begin_attack(id, nearest)
	else:
		match nearest:
			0, 1: game.user_tackle(nearest == 1)
			2: game.switch_player()
			3: game.user_press()
	return true
func drag_action(id: int, point: Vector2) -> bool:
	if id == pad_finger:
		steer_stick(point)
		return true
	if not fingers.has(id): return false
	if fingers [id] == 4:
		for i in 4:
			if point.distance_to(center(i)) < RADIUS [i] * scale_pad * 0.82 and not held(i):
				fingers.erase(id)
				return down(id, point)
	return true
func up(id: int, cancelled:= false) -> bool:
	if id == pad_finger:
		pad_finger = -100
		game.joystick.finish()
		return true
	if not fingers.has(id): return false
	var index: int = fingers [id]
	fingers.erase(id)
	if index == 3: game.pressure = false
	if index < 4: finish_attack(id, cancelled)
	elif cancelled:
		burst_remaining = 0.0
		sprint_window = 0.0
	return true
func _input(e: InputEvent) -> void:
	if not game or game.paused or game.replay_active or game.match_over or game.restart_timer > 0: return
	if e.device == InputEvent.DEVICE_ID_EMULATION: return
	var consumed:= false
	if e is InputEventScreenTouch:
		consumed = down(e.index, e.position) if e.pressed else up(e.index, e.canceled)
	elif e is InputEventScreenDrag:
		consumed = drag_action(e.index, e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		consumed = down(-2, e.position) if e.pressed else up(-2)
	elif e is InputEventMouseMotion:
		consumed = drag_action(-2, e.position)
	if consumed: get_viewport().set_input_as_handled()
func sync_phase() -> void:
	var attack: bool = game.attack_phase()
	if attack != previous_attack:
		cancel_attack()
		game.pressure = false
		previous_attack = attack
func update_pad(dt: float) -> void:
	sync_phase()
	advance_gestures(dt)
	if game.status.text != old_message:
		flash = 1.45
		for routine in ["Contrôle •", "Passe •", "Tacle debout •", "Tacle glissé •", "Profondeur •"]:
			if game.status.text.begins_with(routine):
				flash = 0.0
				break
		old_message = game.status.text
	flash = maxf(flash - dt, 0)
	game.status.visible = (flash > 0 or game.match_over or game.replay_active) and not game.paused
	game.status.modulate.a = 1.0 if game.match_over or game.replay_active else minf(1, flash * 4)
	game.possession.visible = not game.replay_active and not game.match_over
	game.pause_button.visible = not game.replay_active and not game.match_over and not game.paused
	queue_redraw()
func stick() -> void:
	var pos:= anchor_stick() if pad_finger == -100 else pad_origin
	var r:= 88.0 * scale_pad
	draw_circle(pos, r, Color(0.01, 0.07, 0.12, 0.32), true, -1, true)
	draw_arc(pos, r, 0, TAU, 64, Color(1, 1, 1, 0.54), 2.0, true)
	draw_arc(pos, r - 8, 0, TAU, 64, Color(1, 1, 1, 0.24), 1.0, true)
	for j in 4:
		var a:= Vector2.UP.rotated(j * PI * 0.5)
		draw_line(pos + a * (r - 16), pos + a * (r - 8), Color(1, 1, 1, 0.7), 3, true)
	var knob: Vector2 = pos + game.joystick.value * r * 0.7
	draw_circle(knob, r * 0.41, Color(0.02, 0.13, 0.18, 0.77), true, -1, true)
	draw_circle(knob, r * 0.37, Color(1, 1, 1, 0.72), true, -1, true)
	draw_circle(knob, r * 0.26, Color(1, 1, 1, 0.23), true, -1, true)
func action_button(i: int) -> void:
	var pos:= center(i)
	var r: float = RADIUS [i] * scale_pad
	var down_now:= held(i)
	var color: Color = (GREEN if game.attack_phase() else AMBER) if i == 0 else(Color("#ffd098") if i == 1 else Color("#ecf7f8"))
	var base:= Color(0.025, 0.105, 0.15, 0.6)
	if i == 0: base = Color(0.02, 0.26, 0.24, 0.8) if game.attack_phase() else Color(0.36, 0.2, 0.09, 0.78)
	if i == 1: base = Color(0.29, 0.12, 0.1, 0.65)
	if down_now: base = color
	draw_circle(pos + Vector2(0, 3), r + 1, Color(0, 0.04, 0.055, 0.23), true, -1, true)
	draw_circle(pos, r, base, true, -1, true)
	draw_arc(pos, r - 1, 0, TAU, 64, Color(color, 0.85), 2.8 if i < 2 else 1.7, true)
	draw_arc(pos, r - 6, PI * 1.1, PI * 1.9, 30, Color(1, 1, 1, 0.28), 1.4, true)
	var words:= caption(i).split("\n")
	var font: Font = preload("res://ui/style.gd").BOLD
	var px:= roundi((22 if i < 2 else 18) * scale_pad)
	for line in words:
		while px > 12 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r * 1.86: px -= 1
	for j in words.size():
		var at:= pos + Vector2(- r, px * 0.34 + (j - (words.size() - 1) * 0.5) * px * 1.07)
		if not down_now: draw_string_outline(font, at, words [j], HORIZONTAL_ALIGNMENT_CENTER, r * 2, px, 3, Color(0, 0, 0, 0.25))
		draw_string(font, at, words [j], HORIZONTAL_ALIGNMENT_CENTER, r * 2, px, INK if down_now else Color.WHITE)
	if i == 4 and boosted(): draw_arc(pos, r + 4, -PI / 2, -PI / 2 + TAU * burst_remaining / BURST_LENGTH, 44, GREEN, 5, true)
	if not tap_pending.is_empty() and tap_pending.index == i: draw_circle(pos + Vector2(0, -r + 9), 3.8, AMBER)
	if i == 1 and shooting: draw_arc(pos, r + 4, - PI / 2, - PI / 2 + TAU * minf(shot_age / SHOT_FULL, 1), 44, AMBER, 5, true)
func radar_point(p: Vector3, mid: Vector2, axial: bool) -> Vector2:
	return mid + (Vector2(p.x, p.z) if axial else Vector2(- p.z, p.x)) * 1.65
func radar() -> void:
	var axial: bool = game.camera_director.mode >= 4
	var half:= Vector2(56, 87) if axial else Vector2(87, 56)
	var mid:= Vector2(size.x * 0.5, size.y - inset.y - half.y - 5)
	if size.x < 965:
		if size.y > size.x * 1.14: mid.y = game.view.size.y - half.y - 8
		else: return
	var fill:= Color(0.017, 0.068, 0.096, 0.55)
	var line:= Color(0.9, 1, 1, 0.57)
	draw_rect(Rect2(mid - half, half * 2), fill)
	draw_rect(Rect2(mid - half, half * 2), line, false, 1.6)
	var delta:= Vector2(half.x, 0) if axial else Vector2(0, half.y)
	draw_line(mid - delta, mid + delta, line, 1.2)
	draw_arc(mid, 15, 0, TAU, 36, line, 1.2)
	for sign_ in [-1, 1]:
		var pen:= Vector2(33, 13.5) if axial else Vector2(13.5, 33)
		var cen: Vector2 = mid + sign_ * (Vector2(0, half.y - pen.y) if axial else Vector2(half.x - pen.x, 0))
		draw_rect(Rect2(cen - pen, pen * 2), line, false, 1.0)
	for p in game.players:
		var pos:= radar_point(p.position, mid, axial)
		var color:= GREEN if p.team == 0 else Color("#ff946f")
		if p == game.selected: draw_arc(pos, 6.1, 0, TAU, 16, Color.WHITE, 1.6, true)
		if p.team == 0:
			draw_circle(pos, 4.5, INK)
			draw_circle(pos, 3.45, color)
		else:
			draw_rect(Rect2(pos - Vector2(4, 4), Vector2(8, 8)), INK)
			draw_rect(Rect2(pos - Vector2(3, 3), Vector2(6, 6)), color)
	var b:= radar_point(game.ball.position, mid, axial)
	draw_circle(b, 5.1, INK)
	draw_circle(b, 3.85, Color.WHITE)
func marker(p: TrainingPlayer, primary: bool) -> void:
	if not p: return
	var cam: Camera3D = game.camera
	var world_pos:= p.position + Vector3.UP * 2.08
	if cam.is_position_behind(world_pos): return
	var plane: Vector2 = game.view.size
	var at:= cam.unproject_position(world_pos) * plane / Vector2(cam.get_viewport().size)
	at.y -= 6
	if not Rect2(Vector2(15, 18), plane - Vector2(30, 28)).has_point(at):
		if primary:
			var clamp_pos:= at.clamp(Vector2(23, 110), plane - Vector2(23, 50))
			var heading:= (at - clamp_pos).normalized()
			if heading.length_squared() > 0.8:
				var ortho:= heading.orthogonal()
				draw_colored_polygon([clamp_pos + heading * 10, clamp_pos - ortho * 7 - heading * 7, clamp_pos + ortho * 7 - heading * 7], GREEN)
		return
	if primary:
		draw_colored_polygon([at + Vector2(0, 2), at + Vector2(-12, -14), at + Vector2(12, -14)], INK)
		draw_colored_polygon([at, at + Vector2(-9, -12), at + Vector2(9, -12)], GREEN)
		if shooting and charge_owner == p:
			var charge:= clampf(shot_age / SHOT_FULL, 0.0, 1.0)
			var corner:= at + Vector2(-36, -30)
			draw_rect(Rect2(corner - Vector2(2, 2), Vector2(76, 11)), INK)
			draw_rect(Rect2(corner, Vector2(72 * charge, 7)), GREEN.lerp(AMBER, smoothstep(0.57, 1.0, charge)))
	else:
		draw_polyline([at + Vector2(-7, -6), at, at + Vector2(7, -6)], Color(0, 0.03, 0.08, 0.56), 5, true)
		draw_polyline([at + Vector2(-7, -6), at, at + Vector2(7, -6)], Color.WHITE, 2.6, true)
func _draw() -> void:
	if not game or not game.selected: return
	if game.paused or game.replay_active or game.match_over: return
	if game.restart_timer > 0: return
	if not is_instance_valid(game.presentation):
		if show_map: radar()
		marker(game.selected, true)
	if not is_instance_valid(game.presentation) and game.attack_phase() and game.chosen_pass and game.chosen_pass != game.selected and game.chosen_pass.team == 0:
		marker(game.chosen_pass, false)
	stick()
	for i in 5: action_button(i)
