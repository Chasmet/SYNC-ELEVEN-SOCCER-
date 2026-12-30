extends RefCounted
var targets: Dictionary = { }
var runners: Dictionary = { }
var run_timers: Dictionary = { }
var markers: Dictionary = { }
var pressers: Array = [null, null]
var cover: Array = [null, null]
var refresh:= 0.0
var last_owner: TrainingPlayer
var possession:= -1
var support: Dictionary = { }
var previous_targets: Dictionary = { }
var last_markers: Dictionary = { }
var time:= 0.0
var ai_decision:= 0.0
func reset() -> void:
	targets.clear()
	runners.clear()
	run_timers.clear()
	markers.clear()
	pressers = [null, null]
	cover = [null, null]
	refresh = 0.0
	time = 0.0
	last_owner = null
	possession = -1
	support.clear()
	previous_targets.clear()
	last_markers.clear()
	ai_decision = 0.0
func flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func bound(p: Vector3) -> Vector3: return Vector3(clampf(p.x, -31.0, 31.0), 0, clampf(p.z, -48.5, 48.5))
func role(p: TrainingPlayer) -> String: return str(p.data.get("role", "CM"))
func nearest_space(game, p: TrainingPlayer, at: Vector3) -> float:
	var space:= 20.0
	for rival in game.players:
		if rival.team != p.team: space = minf(space, flat(rival.position - at).length())
	return space
func lane_score(game, team: int, from: Vector3, to: Vector3) -> float:
	var clearance:= 5.0
	for rival in game.players:
		if rival.team == team: continue
		var point:= flat(rival.position) + flat(rival.velocity) * 0.18
		var closest:= Geometry3D.get_closest_point_to_segment(point, flat(from), flat(to))
		clearance = minf(clearance, point.distance_to(closest))
	return clearance
func pass_lead(game, p: TrainingPlayer, mate: TrainingPlayer, through: bool) -> Vector3:
	var distance:= flat(mate.position - game.ball.position).length()
	var speed:= clampf(7.6 + distance * 0.53, 8.4, 23.5) * lerpf(0.88, 1.08, float(p.data.stats.passe) * 0.01)
	var seconds:= clampf(0.13 + distance / speed, 0.18, 1.12)
	var run:= flat(mate.velocity) * seconds
	var intent: Vector3 = targets.get(mate, Vector3.INF)
	if intent.is_finite() and mate != game.selected:
		var remaining:= flat(intent - mate.position)
		run = run.limit_length(maxf(0.45, remaining.dot(run.normalized()) + 0.45))
	if through:
		var axis:= Vector3(0, 0, game.side(p.team))
		run -= axis * maxf(0, run.dot(axis)) * 0.52
	return run.limit_length(5.2)
func pass_clearance(game, p: TrainingPlayer, mate: TrainingPlayer, through: bool) -> float:
	var start:= flat(game.ball.position)
	var end:= flat(mate.position) + pass_lead(game, p, mate, through)
	if through:
		end.z += game.side(p.team) * clampf(flat(mate.position - start).length() * 0.24, 2.7, 5.1)
	end.x = clampf(end.x, -32.6, 32.6)
	end.z = clampf(end.z, -50.6, 50.6)
	var path:= end - start
	var distance:= path.length()
	if distance < 0.1: return 0.0
	var axis:= path / distance
	var pace:= clampf(7.6 + distance * 0.53, 8.4, 23.5) * lerpf(0.88, 1.08, float(p.data.stats.passe) * 0.01)
	var clearance:= 3.6
	for defender: TrainingPlayer in game.players:
		if defender.team == p.team: continue
		var offset:= flat(defender.position) - start
		var along:= offset.dot(axis)
		if along < - 0.15 or along > distance + 5.0: continue
		var eta:= clampf(0.16 + along / pace, 0.16, 0.82)
		var projected:= offset + flat(defender.velocity) * eta
		var intercept:= axis * clampf(projected.dot(axis), 0, distance)
		var margin:= projected.distance_to(intercept) - minf(0.65, maxf(0, eta - 0.3) * 1.25)
		clearance = minf(clearance, margin)
	return maxf(0, clearance)
func pass_adjustment(game, p: TrainingPlayer, mate: TrainingPlayer, through: bool, directed: bool) -> float:
	var gap:= pass_clearance(game, p, mate, through)
	var score:= lerpf(-5.4, 0.75, smoothstep(0.55, 2.2, gap))
	if through and not mate.run_intent: score -= 0.55
	return score * (0.56 if directed else 1.0)
func pass_quality(game, p: TrainingPlayer, mate: TrainingPlayer, through: bool) -> float:
	if not mate: return 0.0
	if mate.position.z * game.side(p.team) > offside_line(game, p.team) + 0.4: return 0.0
	var gap:= pass_clearance(game, p, mate, through)
	var room:= nearest_space(game, mate, mate.position)
	var quality:= smoothstep(0.48, 2.85, gap) * lerpf(0.57, 1.0, smoothstep(0.75, 3.8, room))
	return quality * lerpf(1.0, 0.48, smoothstep(20.0, 38.0, flat(mate.position - p.position).length()))
func offside_line(game, team: int) -> float:
	var direction: float = game.side(team)
	var depths: Array [float] = []
	for p: TrainingPlayer in game.players:
		if p.team != team: depths.append(p.position.z * direction)
	depths.sort()
	return maxf(0.0, maxf(game.ball.position.z * direction, depths [depths.size() - 2] if depths.size() > 1 else 47.0))
func tick(game, dt: float) -> void:
	time += dt
	ai_decision = maxf(0, ai_decision - dt)
	var carrier: TrainingPlayer = game.owner_player if game.owner_player else game.receiver
	var team: int = carrier.team if carrier else -1
	if carrier != last_owner:
		if team != possession:
			runners.clear()
			run_timers.clear()
			support.clear()
			targets.clear()
			markers.clear()
		refresh = 0.0
		last_owner = carrier
		possession = team
	refresh -= dt
	if refresh > 0: return
	refresh = 0.14
	var focus:= flat(game.ball.position + flat(game.ball.linear_velocity).limit_length(11.0) * 0.2)
	var attack_focus:= focus
	if game.receiver and not game.owner_player:
		attack_focus = focus.lerp(flat(game.receiver.position), 0.68)
	previous_targets = targets
	targets = { }
	last_markers = markers
	markers = { }
	for runner: TrainingPlayer in run_timers.keys():
		if run_timers [runner] <= time or runner == carrier:
			run_timers.erase(runner)
			runners.erase(runner)
	if carrier: assign_support(game, carrier, attack_focus)
	for t in range(2):
		var defending:= team != -1 and team != t
		var attacking:= team == t
		var candidates: Array = []
		for p: TrainingPlayer in game.players:
			if p.team != t or p.keeper or p == game.owner_player: continue
			var distance:= flat(p.position - focus).length()
			if p == pressers [t] and not attacking: distance -= 1.1
			var ahead: float = maxf(0, (p.position.z - focus.z) * game.side(t))
			candidates.append([p, distance + ahead * 0.12 + float(p.cooldown) * 3.0 + (1.0 - float(p.brain.traits.press)) * 2.2 + (1.0 - p.brain.energy) * 2.5])
		candidates.sort_custom(func(a, b): return a [1] < b [1])
		pressers [t] = candidates [0] [0] if not candidates.is_empty() else null
		cover [t] = candidates [1] [0] if candidates.size() > 1 else null
		var used: Dictionary = { }
		var line:= offside_line(game, t)
		var attackers:= runners.size()
		for p: TrainingPlayer in game.players:
			if p.team != t or p.keeper: continue
			p.run_intent = false
			p.defensive_stance = false
			p.look_target = Vector3.INF
			if p == game.receiver:
				targets [p] = game.receive_point(p)
				continue
			if p == game.owner_player:
				targets [p] = carry_target(game, p)
				continue
			if not attacking and game.owner_player and p == pressers [t] and(t == 0 or game.opposition_pressing):
				targets [p] = bound(focus)
				continue
			if attacking:
				targets [p] = attack_position(game, p, attack_focus, line, attackers < 2)
				attackers = runners.size()
			elif defending:
				targets [p] = defend_position(game, p, focus, used, p == cover [t])
			else:
				targets [p] = bound(p.home + Vector3(focus.x * 0.18, 0, focus.z * 0.43))
			if p == game.selected: continue
			if not runners.has(p) and previous_targets.has(p):
				var old: Vector3 = previous_targets [p]
				var next: Vector3 = targets [p]
				var change:= old.distance_to(next)
				if change < 0.5: next = old
				elif change < 10.0: next = old.lerp(next, 0.56)
				if attacking: next.z = minf(next.z * game.side(t), line - 0.55) * game.side(t)
				targets [p] = bound(next)
			if attacking:
				targets [p] = open_lane(game, p, carrier, targets [p], line)
			p.run_intent = attacking and run_timers.get(p, 0.0) > time and runners.has(p)
			p.defensive_stance = defending and p != pressers [t]
			p.look_target = focus if p.defensive_stance else Vector3.INF
func open_lane(game, p: TrainingPlayer, carrier: TrainingPlayer, target: Vector3, line: float) -> Vector3:
	var d: float = game.side(p.team)
	var center:= flat(carrier.position) + flat(carrier.velocity) * 0.33
	var offset:= flat(p.position) - center
	if offset.length_squared() > 81.0: return target
	var aim:= flat(target - p.position).limit_length(6.0)
	var closest:= Geometry3D.get_closest_point_to_segment(center, flat(p.position), flat(p.position) + aim)
	var gap:= flat(closest - center)
	if gap.length_squared() > 4.6 * 4.6: return target
	var lateral:= Vector3(- aim.z, 0, aim.x).normalized()
	if lateral.length_squared() < 0.01: lateral = Vector3.RIGHT
	var outside:= gap.dot(lateral)
	if absf(outside) < 0.1: outside = flat(p.home - center).dot(lateral)
	if outside < 0: lateral = - lateral
	var escape:= gap.normalized() if gap.length_squared() > 1.0 else lateral
	var bend:= center + escape * 5.25 + aim * 0.35
	bend.z = minf(bend.z * d, line - 0.55) * d
	return bound(bend)
func assign_support(game, carrier: TrainingPlayer, focus: Vector3) -> void:
	var old:= support
	support = { }
	var d: float = game.side(carrier.team)
	var inward:= - signf(focus.x) if absf(focus.x) > 4 else(-1.0 if carrier.brain.traits.left else 1.0)
	var deep:= focus.z * d < -33.0
	for slot in 2:
		var lateral:= inward * 8.0 if slot == 0 else(inward * 11.5 if absf(focus.x) > 21 else - inward * 8.5)
		var depth:= (-5.4 if not deep else 3.0) if slot == 0 else(5.5 if not deep else 9.0)
		var outlet:= bound(focus + Vector3(lateral, 0, d * depth))
		var best: TrainingPlayer
		var score:= INF
		for p: TrainingPlayer in game.players:
			if p.team != carrier.team or p.keeper or p == carrier or p == game.selected or runners.has(p) or support.has(p): continue
			var r:= role(p)
			if r == "CB" and not deep: continue
			if r in ["ST", "LW", "RW"] and(slot == 0 or deep): continue
			var travel:= flat(p.position - outlet).length()
			if travel > 18.0: continue
			var cost:= travel + absf(p.home.x - outlet.x) * 0.18
			if r in ["LB", "RB"]: cost += 2.0
			if r == "DM" and slot == 1: cost += 4.5
			if r == "ST": cost += 4.0
			if old.has(p) and old [p].distance_to(outlet) < 8.0: cost -= 3.5
			if cost < score:
				score = cost
				best = p
		if best: support [best] = outlet
func carry_target(game, p: TrainingPlayer) -> Vector3:
	var d: float = game.side(p.team)
	var best:= p.position + Vector3(0, 0, d * 7.0)
	var score:= - INF
	for x in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		var aim:= bound(p.position + Vector3(x, 0, d * 7.5))
		var inward: float = absf(p.position.x) - absf(aim.x)
		var traits: Dictionary = p.brain.traits
		var preferred:= signf(p.position.x) if absf(p.position.x) > 4 else(-1.0 if traits.left else 1.0)
		var value:= nearest_space(game, p, aim) * lerpf(1.65, 1.1, float(traits.risk)) + lane_score(game, p.team, p.position, aim) * 1.6 - absf(x) * 0.07
		value += inward * (0.1 - float(traits.width) * 0.19) + x * preferred * (float(traits.width) - 0.5) * 0.11
		if value > score: score = value; best = aim
	return best
func attack_position(game, p: TrainingPlayer, focus: Vector3, line: float, allow_run: bool) -> Vector3:
	var d: float = game.side(p.team)
	var carrier: TrainingPlayer = game.owner_player if game.owner_player else game.receiver
	var r:= role(p)
	var base:= p.home + Vector3(focus.x * 0.24, 0, focus.z * 0.57)
	var depth:= 0.0
	var lane:= p.home.x
	match r:
		"CB": depth = -19.0; lane = clampf(p.home.x * 0.82, -12, 12)
		"LB", "RB": depth = -9.5; lane = signf(p.home.x) * 27.0
		"DM": depth = -8.5; lane = p.home.x * 0.3
		"CM", "LM": depth = -3.0; lane = clampf(p.home.x + (-7.0 if focus.x > 0 else 7.0) * 0.65, -19, 19)
		"AM": depth = 5.0; lane = -6.0 if focus.x > 0 else 6.0
		"RW", "LW": depth = 9.0; lane = signf(p.home.x) * 25.0
		"ST": depth = 12.0; lane = clampf(- focus.x * 0.22, -8, 8)
		_: depth = -5.0
	var traits: Dictionary = p.brain.traits
	if r not in ["CB", "DM"]:
		depth += (float(traits.forward) - 0.48) * 5.5
	if r in ["RW", "LW", "RB", "LB"]:
		lane *= lerpf(0.82, 1.1, float(traits.width))
	var z: float = focus.z * d + depth
	if r == "CB": z = minf(z, 15.0)
	if r == "DM": z = minf(z, 28.0)
	z = minf(z, line - 0.8)
	base = bound(Vector3(lerpf(base.x, lane, 0.8), 0, z * d))
	if run_timers.get(p, 0.0) > time and runners.has(p):
		var run: Vector3 = runners [p]
		run.z = minf(run.z * d, line - 0.7) * d
		return bound(run)
	if support.has(p):
		base = support [p]
		base.z = minf(base.z * d, line - 0.8) * d
	var advanced:= r in ["ST", "LW", "RW", "AM"] and not support.has(p)
	if advanced and allow_run and carrier != p and flat(p.position - carrier.position).length() < 32.0 and focus.z * d > -22 and carrier.heading.z * d > - 0.45 and p.brain.energy > 0.48 and float(traits.forward) > 0.3:
		var candidate:= bound(Vector3(lane, 0, minf(line - 0.85, focus.z * d + 13.0) * d))
		var length_ahead: float = (candidate.z - p.position.z) * d
		if length_ahead > 2.6 and nearest_space(game, p, candidate) > 2.1 and lane_score(game, p.team, carrier.position, candidate) > 0.65:
			runners [p] = candidate
			run_timers [p] = time + lerpf(1.35, 2.5, float(traits.forward))
			return candidate
	var best:= base
	var best_value:= - INF
	for dx in [-4.5, 0.0, 4.5]:
		for dz in [-2.5, 2.5]:
			var v:= bound(base + Vector3(dx, 0, dz * d))
			v.z = minf(v.z * d, line - 0.55) * d
			var value:= minf(nearest_space(game, p, v), 8) * lerpf(0.56, 0.92, float(traits.anticipation)) + lane_score(game, p.team, carrier.position, v) * lerpf(0.76, 1.2, float(traits.patience)) - flat(v - base).length() * 0.13
			if previous_targets.has(p): value -= minf(v.distance_to(previous_targets [p]), 8.0) * 0.14
			if support.has(p): value -= absf(dx) * 0.14
			value -= maxf(0, 6.0 - flat(v - carrier.position).length()) * 1.35
			for teammate: TrainingPlayer in game.players:
				if teammate.team != p.team or teammate == p or teammate == carrier: continue
				var expected: Vector3 = targets.get(teammate, teammate.position)
				value -= maxf(0, 5.5 - flat(v - expected).length()) * 0.85
				if flat(v - teammate.position).length_squared() < 12.25: value -= 1.2
			if value > best_value: best_value = value; best = v
	return best
func defend_position(game, p: TrainingPlayer, focus: Vector3, used: Dictionary, second: bool) -> Vector3:
	var d: float = game.side(p.team)
	var own_goal:= Vector3(0, 0, - d * 52.5)
	var r:= role(p)
	if second and flat(p.position - focus).length() < 14:
		var cover_point:= focus + flat(own_goal - focus).normalized() * 4.6
		cover_point.x += -2.0 if focus.x > 0 else 2.0
		return bound(cover_point)
	var base:= bound(p.home + Vector3(focus.x * 0.24, 0, focus.z * 0.44))
	if r in ["CB", "LB", "RB"]:
		base.z = clampf(focus.z * d - 13.0, -45.0, -8.0) * d
	elif r in ["DM", "CM", "AM", "LM"]:
		base.z = clampf(focus.z * d - 6.0, -37.0, 28.0) * d
	var marker: TrainingPlayer
	var best:= INF
	for e: TrainingPlayer in game.players:
		if e.team == p.team or e.keeper or e == game.owner_player or e == game.receiver or used.has(e): continue
		var v:= flat(e.position - base).length() + flat(e.position - focus).length() * 0.2
		if last_markers.get(p) == e: v -= 2.3
		if v < best and v < 30.0:
			best = v; marker = e
	if marker:
		used [marker] = p
		markers [p] = marker
		var mark:= marker.position + flat(own_goal - marker.position).normalized() * lerpf(2.2, 1.25, float(p.brain.traits.press))
		mark += flat(focus - marker.position).limit_length(4) * 0.26
		base = base.lerp(mark, lerpf(0.54, 0.76, float(p.brain.traits.anticipation)))
	var offset:= flat(base - focus)
	if offset.length_squared() < 3.35 * 3.35:
		var guard:= flat(own_goal - focus).normalized()
		var lateral:= -1.0 if p.home.x < focus.x else 1.0
		base = focus + guard * 2.9 + Vector3(lateral * 2.5, 0, 0)
	return bound(base)
func get_target(p: TrainingPlayer) -> Vector3:
	return targets.get(p, p.home)
