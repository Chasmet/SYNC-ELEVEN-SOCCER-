extends RefCounted
var traits: Dictionary = { }
var energy:= 1.0
var think_at:= 0.0
var touch_index:= 0
var action_choice:= "carry"
var planned_lane:= Vector3.INF
var observed_at:= 0.0
var last_target:= Vector3.INF
var choices: Dictionary = { "carry": 0, "pass": 0, "through": 0, "shoot": 0 }
func configure(p: Dictionary) -> void:
	traits = preload("res://team/football_identity.gd").build(p)
	energy = 1.0
	reset_possession()
func reset_possession() -> void:
	think_at = 0.0
	touch_index = 0
	action_choice = "carry"
	planned_lane = Vector3.INF
	observed_at = 0.0
	last_target = Vector3.INF
func exert(speed: float, dt: float) -> void:
	if speed > 5.5: energy = maxf(0.3, energy - dt * (0.0045 + (speed - 5.5) * 0.003) / float(traits.stamina))
	else: energy = minf(1, energy + dt * (0.0028 if speed < 1.6 else 0.0012) * float(traits.stamina))
func speed_factor() -> float: return lerpf(0.9, 1.0, energy)
func touch_side() -> float:
	touch_index += 1
	var dominant: float = -1.0 if traits.left else 1.0
	var pattern: int = 3 + int(traits.seed) % 2
	return - dominant if touch_index % pattern == 0 else dominant
func time_between_touches(speed:float,pressure:float)->float:
	# Two to four purposeful touches per second rather than six to ten tethers.
	var sprint:=smoothstep(3.0,6.8,speed)
	return clampf(lerpf(.30,.39,sprint)*lerpf(1.13,.91,float(traits.touch))*lerpf(.83,1.10,clampf(pressure/3.0,0.0,1.0)),.21,.46)
func decide(distance: float, angle: float, near: float, lane: float, pass_quality: float, has_run: bool, hold: float, progress: float, through_quality: float = -1.0) -> String:
	var r: float = traits.risk
	var p: float = traits.patience
	var f: float = traits.finish
	var danger:= 1.0 - clampf(near / 4.5, 0, 1)
	var shot_range:= lerpf(15.0, 25.0, f) * lerpf(0.93, 1.1, r)
	var carry:= 0.54 + r * 0.9 + float(traits.touch) * 0.35 + clampf(near / 5.0, 0, 1) * 0.32 - danger * 0.8 - hold * (0.37 + p * 0.1)
	carry += clampf(progress, -1, 1) * 0.11 + float(traits.forward) * 0.15 + (float(traits.speed) - 0.64) * 0.42 + (r - 0.46) * 0.36
	var pass_value:= pass_quality * 0.76 + danger * 0.65 + p * 0.39 + hold * 0.25 + (1.0 - r) * 0.18 - 0.14
	carry -= maxf(0, 0.62 - energy) * 0.36
	if near < 1.1: carry -= 0.44
	var opening:= pass_quality if through_quality < 0.0 else through_quality
	var through:= -10.0
	if has_run and opening > 0.31:
		through = pass_value + (opening - pass_quality) * 0.76 + float(traits.anticipation) * 0.4 + float(traits.forward) * 0.31 - 0.38
	var shot:= -10.0
	if distance < shot_range and angle < 17.0 and lane > 0.38:
		shot = 1.05 + (1.0 - distance / shot_range) * 1.25 + f * 0.42 + r * 0.2 - danger * 0.21 + clampf(lane / 4.0, 0, 1) * 0.32
		shot -= angle * 0.018
	var best:= carry
	var pick:= "carry"
	if pass_value > best and pass_quality > 0.08: best = pass_value; pick = "pass"
	if through > best: best = through; pick = "through"
	if shot > best: pick = "shoot"
	choices [pick] = int(choices [pick]) + 1
	action_choice = pick
	return pick
