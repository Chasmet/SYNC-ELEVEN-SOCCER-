extends RefCounted
class_name MatchCameraDirector
enum Mode { TV_WIDE, TV_DYNAMIC, TOUCHLINE, TACTICAL, END_TO_END, PLAYER }
const NAMES = ["Match TV", "TV rapprochée", "Bord de terrain", "Tactique", "Dans l’axe", "Joueur"]
const DESCRIPTIONS = [
	"Vue conseillée. Attaque vers la droite, avec de l’espace devant le porteur.",
	"Vue TV rapprochée, visages et duels plus visibles. Zoom jusqu’à 175 %.",
	"Vue latérale basse, à hauteur des tribunes. Attaque vers la droite.",
	"Vue d’ensemble des deux formations. Attaque vers la droite.",
	"Vue dans la longueur du terrain. Attaque vers le haut.",
	"Suivi rapproché du joueur et du ballon. Attaque vers le haut."
]
const MAX_ZOOM:= 1.75
const SETTINGS_PATH = "user://match_camera.cfg"
var mode: int = Mode.TV_WIDE
var zoom: float = 1.0
var height: float = 1.0
var auto_replay: bool = true
var target: Vector3 = Vector3.ZERO
var initialized:= false
var _target_speed:= Vector3.ZERO
var _last_mode:= -1
var _last_aspect:= 0.0
func read_settings() -> void:
	var cfg:= ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK: return
	auto_replay = bool(cfg.get_value("camera", "auto_replay", true))
	if not cfg.get_value("camera", "landscape_v2", false): return
	mode = clampi(int(cfg.get_value("camera", "mode", 0)), 0, NAMES.size() - 1)
	zoom = clampf(float(cfg.get_value("camera", "zoom", 1.0)), 0.85, MAX_ZOOM)
	height = clampf(float(cfg.get_value("camera", "height", 1.0)), 0.85, 1.15)
func store_settings() -> void:
	var cfg:= ConfigFile.new()
	cfg.set_value("camera", "landscape_v2", true)
	cfg.set_value("camera", "mode", mode)
	cfg.set_value("camera", "zoom", zoom)
	cfg.set_value("camera", "height", height)
	cfg.set_value("camera", "auto_replay", auto_replay)
	cfg.save(SETTINGS_PATH)
func flat(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
func pitch_point(p: Vector3) -> Vector3: return Vector3(clampf(p.x, -34.5, 34.5), 0, clampf(p.z, -53.0, 53.0))
func solve(ball: Vector3, velocity: Vector3, selected: Vector3, aspect: float,
		pass_target: Vector3 = Vector3.INF, attack_sign: float = 0.0) -> Dictionary:
	aspect = clampf(aspect, 0.4, 3.0)
	var span:= 33.6
	var distance:= 23.4
	var elevation:= 14.5
	var axial:= mode == Mode.END_TO_END or mode == Mode.PLAYER
	match mode:
		Mode.TV_DYNAMIC:
			span = 25.8
			distance = 17.8
			elevation = 11.2
		Mode.TOUCHLINE:
			span = 30.5
			distance = 20.0
			elevation = 6.9
		Mode.TACTICAL:
			span = maxf(143.0, aspect * 91.0)
			distance = 14.0
			elevation = 100.0
		Mode.END_TO_END:
			span = 31.5
			distance = 19.0
			elevation = 17.8
		Mode.PLAYER:
			span = 21.5
			distance = 13.0
			elevation = 9.5
	if mode != Mode.TACTICAL:
		span *= maxf(0.68, pow(aspect / (16.0 / 9.0), 0.7))
	var offset:= Vector3.BACK * distance if axial else Vector3.RIGHT * distance
	offset.y = elevation * height
	var zoom_value:= clampf(zoom, 0.85, MAX_ZOOM) if mode != Mode.TACTICAL else minf(zoom, 1.15)
	var min_lens:= lerpf(41.0, 29.0, clampf((zoom_value - 1.15) / (MAX_ZOOM - 1.15), 0.0, 1.0))
	var lens:= clampf(2.0 * rad_to_deg(atan(span / (2.0 * zoom_value * offset.length()))), min_lens, 108.0)
	var width:= 2.0 * offset.length() * tan(deg_to_rad(lens * 0.5))
	var depth:= width / aspect
	var point:= pitch_point(ball)
	var aim:= Vector3.ZERO
	if mode != Mode.TACTICAL:
		var lead:= flat(velocity).limit_length(26.0) * 0.2
		if pass_target.is_finite():
			lead += flat(pass_target - point).limit_length(12.0) * 0.27
		else:
			var weight:= 0.54 if mode == Mode.PLAYER else 0.18
			lead += flat(selected - point).limit_length(12.0) * weight
		var forward_space:= clampf(attack_sign, -1.0, 1.0) * minf(2.6, width * 0.082)
		if not axial:
			var goal_bias:= smoothstep(26.0, 38.0, absf(point.z))
			forward_space = lerpf(forward_space, signf(point.z) * minf(4.5, width * 0.15), goal_bias)
		lead.z += forward_space
		if not axial:
			var inward:= smoothstep(18.5, 33.0, absf(point.x)) * smoothstep(22.0, 43.0, absf(point.z))
			lead.x = lerpf(lead.x, - signf(point.x) * minf(2.15, depth * 0.125), inward * 0.9)
		aim = point + lead
		if axial:
			aim.x = clampf(aim.x, point.x - width * 0.19, point.x + width * 0.19)
			aim.z = clampf(aim.z, point.z - depth * 0.16, point.z + depth * 0.2)
			aim.x = clampf(aim.x, -30.0, 30.0)
			aim.z = clampf(aim.z, -51.0, 51.0)
		else:
			aim.z = clampf(aim.z, point.z - width * 0.185, point.z + width * 0.185)
			aim.x = clampf(aim.x, point.x - depth * 0.165, point.x + depth * 0.2)
			var limit:= 52.5 - minf(7.5, width * 0.1)
			aim.z = clampf(aim.z, - limit, limit)
			var wing_margin:= minf(4.5, depth * 0.25)
			aim.x = clampf(aim.x, -33.5, 34.5 - wing_margin * 0.44)
		aim.y = 0.05 + maxf(ball.y - 0.42, 0.0) * 0.6
	return { "position": aim + offset, "aim": aim, "fov": lens, "mode": mode,
		"aspect": aspect, "point": point, "width": width, "depth": depth, "axial": axial }
func replay_frame(ball: Vector3, goal_sign: float, portion: float) -> Dictionary:
	var focus:= pitch_point(ball)
	focus.y = maxf(0.7, ball.y * 0.65)
	var blend:= smoothstep(0.5, 0.94, portion)
	var arc:= blend * (1.0 - smoothstep(12.0, 21.0, absf(focus.x)))
	var offset:= Vector3(lerpf(19.0, 11.8, blend), lerpf(8.5, 5.6, blend), - goal_sign * 7.5 * arc)
	var pos:= focus + offset
	pos.z = clampf(pos.z, -55.0, 55.0)
	return { "position": pos, "aim": focus, "fov": lerpf(64.0, 57.0, blend) }
func apply(camera: Camera3D, frame: Dictionary, dt: float, snap:= false) -> void:
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	var id:= int(frame.get("mode", -1))
	var aspect:= float(frame.get("aspect", 0.0))
	var desired: Vector3 = frame.aim
	var offset: Vector3 = frame.position - desired
	if snap or not initialized or id != _last_mode or absf(aspect - _last_aspect) > 0.2:
		target = desired
		_target_speed = Vector3.ZERO
	else:
		var step:= clampf(dt, 0.0, 0.15)
		var omega:= 13.6 if id != Mode.TV_DYNAMIC else 16.0
		if zoom > 1.15: omega += 5.0
		var error:= target - desired
		var impulse:= (_target_speed + omega * error) * step
		var decay:= exp(- omega * step)
		target = desired + (error + impulse) * decay
		_target_speed = (_target_speed - omega * impulse) * decay
		if id != -1 and id != Mode.TACTICAL:
			var point: Vector3 = frame.point
			var across: float = frame.width * 0.26
			var along: float = frame.depth * 0.25
			var limit:= Vector3(across, 0.0, along) if frame.axial else Vector3(along, 0.0, across)
			target.x = clampf(target.x, point.x - limit.x, point.x + limit.x)
			target.z = clampf(target.z, point.z - limit.z, point.z + limit.z)
	camera.position = target + offset
	camera.fov = frame.fov
	camera.look_at(target, Vector3.UP)
	var axis:= offset.normalized()
	var near_plane:= 0.15
	if id != Mode.TACTICAL:
		if absf(axis.z) < 0.001:
			near_plane = maxf(near_plane, camera.position.dot(axis) - 43.5 * axis.x)
		elif absf(axis.x) < 0.001:
			near_plane = maxf(near_plane, camera.position.dot(axis) - 57.0 * axis.z)
	camera.near = near_plane
	initialized = true
	_last_mode = id
	_last_aspect = aspect
static func screen_direction(camera: Camera3D, input: Vector2) -> Vector3:
	var right:= camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	if right.length_squared() < 0.5: right = Vector3.RIGHT
	var forward:= Vector3.UP.cross(right).normalized()
	return(right * input.x - forward * input.y).limit_length(1.0)
