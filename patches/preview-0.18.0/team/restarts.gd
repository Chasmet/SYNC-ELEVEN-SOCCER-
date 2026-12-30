extends RefCounted
const THROW:= "Touche"
const CORNER:= "Corner"
const SIX:= "Six mètres"
const RIGHT_LINE:= 34.0
const END_LINE:= 52.5
var active:= false
var kind:= ""
var team:= 0
var spot:= Vector3.ZERO
var aim:= Vector3.ZERO
var taker: TrainingPlayer
var recipient: TrainingPlayer
var _gesture: ThrowPose
var _duration:= 0.0
var _elapsed:= 0.0
var _winding_up:= false
var _direction:= Vector3.ZERO
var _reach:= 1.94
class ThrowPose extends SkeletonModifier3D:
	var centre:= Vector3.ZERO
	var release:= false
	var age:= 0.0
	var arms: Array = []
	func _ready() -> void:
		var s:= get_skeleton()
		for suffix in [".L", ".R"]:
			var top:= s.find_bone("upper_arm" + suffix)
			var elbow:= s.find_bone("forearm" + suffix)
			var wrist:= s.find_bone("hand" + suffix)
			if mini(top, mini(elbow, wrist)) >= 0:
				arms.append([top, elbow, wrist, 1.0 if suffix == ".L" else -1.0])
	func _process(dt: float) -> void:
		if not release: return
		age += dt
		influence = 1.0 - smoothstep(0.04, 0.31, age)
		if age >= 0.31: queue_free()
	func point_bone(s: Skeleton3D, bone: int, tip: int, toward: Vector3) -> void:
		var a:= s.get_bone_global_pose(bone)
		var d:= s.get_bone_global_pose(tip).origin - a.origin
		if d.length_squared() < 0.0001 or toward.length_squared() < 0.0001: return
		var rotation:= Quaternion(d.normalized(), toward.normalized())
		var base:= s.get_bone_global_pose(s.get_bone_parent(bone)).basis.orthonormalized()
		s.set_bone_pose_rotation(bone, (base.inverse() * Basis(rotation) * a.basis.orthonormalized()).get_rotation_quaternion())
	func _process_modification() -> void:
		var s:= get_skeleton()
		for arm in arms:
			var a:= s.get_bone_global_pose(arm [0]).origin
			var b:= s.get_bone_global_pose(arm [1]).origin
			var c:= s.get_bone_global_pose(arm [2]).origin
			var dist1:= a.distance_to(b)
			var dist2:= b.distance_to(c)
			var outward:= Vector3.RIGHT * float(arm [3])
			var target:= s.to_local(centre) + outward * 0.105 + Vector3.DOWN * 0.045
			var axis:= (target - a).normalized()
			if axis.is_zero_approx() or minf(dist1, dist2) < 0.01: continue
			var span:= clampf(target.distance_to(a), absf(dist1 - dist2) + 0.002, dist1 + dist2 - 0.002)
			var along:= (dist1 * dist1 - dist2 * dist2 + span * span) / (2.0 * span)
			var pole:= (outward * 0.83 + Vector3.BACK * 0.38 + Vector3.DOWN * 0.38).slide(axis).normalized()
			var elbow:= axis * along + pole * sqrt(maxf(0, dist1 * dist1 - along * along))
			point_bone(s, arm [0], arm [1], elbow)
			point_bone(s, arm [1], arm [2], axis * span - elbow)
func reset() -> void:
	if is_instance_valid(_gesture): _gesture.queue_free()
	_gesture = null
	active = false
	kind = ""
	taker = null
	recipient = null
	_elapsed = 0.0
	_winding_up = false
func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func _last_side(g) -> int:
	if is_instance_valid(g.owner_player): return g.owner_player.team
	if is_instance_valid(g.last_kicker): return g.last_kicker.team
	if g.last_touch_side in [0, 1]: return g.last_touch_side
	return 1
func _classify(g, bp: Vector3) -> void:
	var sx:= 1.0 if bp.x >= 0 else -1.0
	var sz:= 1.0 if bp.z >= 0 else -1.0
	var dx:= absf(bp.x) - RIGHT_LINE - LabFootball.RADIUS
	var dz:= absf(bp.z) - END_LINE - LabFootball.RADIUS
	var v: Vector3 = g.ball.linear_velocity
	var by_side:= dx >= 0.0 if maxf(dx, dz) >= 0.0 else dx > dz
	if dx >= 0 and dz >= 0:
		by_side = dx / maxf(0.001, absf(v.x)) >= dz / maxf(0.001, absf(v.z))
	var last:= _last_side(g)
	if by_side:
		kind = THROW
		team = 1 - last
		var z:= bp.z
		if absf(v.x) > 0.01: z -= v.z * clampf(dx / absf(v.x), 0.0, 0.1)
		spot = Vector3(sx * RIGHT_LINE, 0, clampf(z, -52.05, 52.05))
	else:
		var defending:= 0 if sz > 0 else 1
		if last == defending:
			kind = CORNER
			team = 1 - defending
			spot = Vector3(sx * 33.4, 0, sz * 51.97)
		else:
			kind = SIX
			team = defending
			spot = Vector3(sx * 5.25, 0, sz * 47.15)
func _choose_outlet(g) -> void:
	var sx:= signf(spot.x)
	var sz:= signf(spot.z)
	var attack: float = g.side(team)
	var options: Array [Vector3] = []
	match kind:
		THROW:
			for z in [6.8, -5.7, 1.8]:
				options.append(Vector3(sx * (23.9 if z == 1.8 else 26.4), 0, clampf(spot.z + attack * z, -48.3, 48.3)))
		SIX:
			options = [Vector3(sx * 15.0, 0, sz * 33.0), Vector3(- sx * 9.0, 0, sz * 34.0), Vector3(sx * 4.0, 0, sz * 29.0)]
		CORNER:
			options = [Vector3(sx * 6.6, 0, sz * 41.7), Vector3(sx * 2.7, 0, sz * 39.4), Vector3(sx * 12.7, 0, sz * 37.2)]
	var best:= - INF
	for destination in options:
		var mate: TrainingPlayer = g.closest(team, destination, false, taker)
		if not mate: continue
		var room:= 5.0
		for rival: TrainingPlayer in g.players:
			if rival.team != team: room = minf(room, _flat(rival.position - destination).length())
		var merit:= room - 0.13 * _flat(mate.position - destination).length() - 0.48 * options.find(destination)
		if merit > best:
			best = merit
			aim = destination
			recipient = mate
	if not recipient: aim = spot.lerp(Vector3.ZERO, 0.32)
	_direction = (aim - spot).normalized()
func _face(p: TrainingPlayer, d: Vector3) -> void:
	p.heading = d
	p.visual.rotation.y = atan2(d.x, d.z)
	p.visual.rotation.x = 0
	p.visual.rotation.z = 0
func _position_players(g) -> void:
	for p: TrainingPlayer in g.players:
		p.velocity = Vector3.ZERO
		p.action_remaining = 0
		p.tackle_duration = 0
		p.control_time = 0
		p.cooldown = 0
		p.keeper_save_time = 0
		p.keeper_recovery = 0
		p.gait_speed = 0
		p.run_intent = false
		p.defensive_stance = false
		p.brain.reset_possession()
		p.play("Position_Gardien" if p.keeper else "Idle_Naturel", 0.16)
		if p.motion: p.motion.weight_move = 0.0
		if p.animation: p.animation.speed_scale = 1.0
		if p == taker:
			p.position = spot if kind == THROW else spot - _direction * 0.54
			_face(p, _direction)
			continue
		if p == recipient:
			p.position = aim
			_face(p, - _direction)
			continue
		if kind == SIX and p.team != team and absf(p.position.x) < 20.35 and p.position.z * signf(spot.z) > 35.8:
			p.position.z = signf(spot.z) * 35.6
		var clearance:= (9.25 if kind == CORNER else 2.1) if p.team != team else 1.15
		if _flat(p.position - spot).length() < clearance:
			var away:= _flat(p.position - spot).normalized()
			if away.is_zero_approx(): away = _direction
			p.position = spot + away * clearance
		if _flat(p.position - aim).length() < 1.0:
			p.position = aim + Vector3(1 if p.slot % 2 else -1, 0, 0.4)
		p.position.x = clampf(p.position.x, -33.5, 33.5)
		p.position.z = clampf(p.position.z, -51.8, 51.8)
	if team == 0: g.set_selected(taker)
	else: g.set_selected(g.closest(0, aim))
func _hold_throw(g, phase: float) -> void:
	var load_up:= smoothstep(0.0, 0.56, phase)
	var propel:= smoothstep(0.72, 1.0, phase)
	var height:= _reach - 0.5 * (1.0 - load_up) - 0.12 * propel
	var reach:= 0.35 - 0.41 * load_up + 0.42 * propel
	g.ball.position = spot + Vector3.UP * height + _direction * reach
	if is_instance_valid(_gesture): _gesture.centre = g.ball.global_position
func begin(g, bp: Vector3) -> void:
	reset()
	_classify(g, bp)
	active = true
	_duration = 1.14 if kind == THROW else(1.46 if kind == CORNER else 1.24)
	g.restart_side = team
	g.restart_timer = _duration
	g.referee.pending.clear()
	g.duels.reset()
	g.ai_duels.reset()
	g.tactics.reset()
	g.pad.reset_inputs()
	g.clear_buffer()
	g.pending.clear()
	g.keeper_holding = null
	g.keeper_hold_age = 0.0
	g.keeper_contact_lock = 0.0
	g.previous_owner = null
	g.owner_player = null
	g.last_kicker = null
	g.receiver = null
	g.chosen_pass = null
	g.at_kickoff = false
	g.pressure = false
	g.foul_grace = 0.0
	g.hold_timer = 0.0
	g.flight_seconds = 0.0
	g.replay_frames.clear()
	g.replay_clock = 0.0
	g.replay_sample = 0.0
	g.ball.freeze = true
	g.ball.reset_requested = false
	g.ball.prior_vertical = 0.0
	g.ball.was_grounded = false
	g.ball.controlled = false
	g.ball.free_timer = 0.0
	g.ball.linear_velocity = Vector3.ZERO
	g.ball.angular_velocity = Vector3.ZERO
	g.ball.position = spot + Vector3.UP * 0.12
	if kind == SIX:
		for p: TrainingPlayer in g.players:
			if p.team == team and p.keeper:
				taker = p
				break
	if not taker: taker = g.closest(team, spot)
	_choose_outlet(g)
	_position_players(g)
	if kind == THROW and taker:
		_reach = clampf(float(taker.data.get("height", 1.8)) + 0.14, 1.85, 2.09)
		var rigs:= taker.visual.find_children("*", "Skeleton3D", true, false)
		if not rigs.is_empty():
			_gesture = ThrowPose.new()
			rigs [0].add_child(_gesture)
		_hold_throw(g, 0.0)
	g.sound_desk.out_of_play(kind == SIX)
	g.official_signal("Arbitre_Indication_Droite" if team == 0 else "Arbitre_Indication_Gauche", 0.85)
	g.status.text = kind + "  ·  " + str(g.team_names [team])
	g.update_hud()
func step(g, dt: float) -> void:
	if not active: return
	_elapsed += dt
	g.official_signal_time = maxf(0, g.official_signal_time - dt)
	if not is_instance_valid(taker): return
	if kind == THROW:
		_hold_throw(g, _elapsed / _duration)
	elif not _winding_up and _elapsed >= _duration - 0.29:
		var foot:= "Gauche" if bool(taker.brain.traits.left) else "Droite"
		taker.action("Degagement_Pied" if kind == SIX else "Centre_" + foot, 0.5)
		_winding_up = true
func resume(g) -> void:
	if not active: return
	active = false
	g.restart_timer = 0.0
	if kind == THROW: _hold_throw(g, 1.0)
	if is_instance_valid(_gesture): _gesture.release = true
	if is_instance_valid(taker):
		taker.cooldown = 0.42
		taker.action_remaining = 0.2
	g.ball.freeze = false
	g.ball.reset_requested = false
	var dist:= _flat(aim - g.ball.position).length()
	var speed:= dist * 1.1
	var lift:= 3.08
	if kind == SIX:
		speed = clampf(8.0 + dist * 0.43, 13.0, 19.5)
		lift = 0.55
	elif kind == CORNER:
		speed = clampf(dist * 0.72, 17.0, 26.5)
		lift = 7.6
	var action:= "Centre" if kind == CORNER else("Passe" if kind == SIX else THROW)
	g.ball.launch(_direction, speed, lift, 0.0, action)
	if kind != THROW: g.sound_desk.strike(action, speed, g.radio_id(taker) if is_instance_valid(taker) else "")
	g.last_kicker = taker if is_instance_valid(taker) else null
	g.receiver = recipient if is_instance_valid(recipient) else null
	g.pass_aim = aim
	g.release_lock = 0.2
	if kind == SIX: g.keeper_contact_lock = 0.5
	g.switch_delay = 0.55
	g.flight_seconds = 0
	g.last_touch_side = team
	if team == 0 and g.receiver: g.set_selected(g.receiver)
	g.update_hud()
