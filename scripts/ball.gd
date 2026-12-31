extends RigidBody3D
class_name LabFootball

signal struck(speed: float)
const RADIUS := 0.11
var original_spawn := Vector3.ZERO
var contact_count := 0
var last_hit_speed := 0.0
var last_hit_kind := ""
var rolling_resistance := 0.82
var enable_magnus := true
var reset_requested := false
var reset_position := Vector3.ZERO
var free_timer := 0.0
var controlled := false
var touch_count := 0
var last_contact_position := Vector3.ZERO
var prior_vertical := 0.0
var was_grounded := false

# Assisted possession is a local, bounded velocity controller, not a parent
# attachment or a position override. Free shots remain ordinary rigid physics.
const CONTROL_REACH := 1.35
const CONTROL_HEIGHT := 0.34
const CONTROL_ACCEL := 48.0
const CONTROL_GAIN := 9.0
var control_touch_clock := 0.0

func planar(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func can_control(center: Vector3, reach: float = CONTROL_REACH) -> bool:
	var relative := global_position - center
	return not reset_requested and relative.y >= -0.15 and relative.y <= CONTROL_HEIGHT and planar(relative).length() <= reach

func guide(center: Vector3, heading: Vector3, carrier_velocity: Vector3, dt: float) -> bool:
	if not can_control(center) or free_timer > 0.0:
		return false
	var forward := planar(heading).normalized()
	if forward.is_zero_approx():
		return false
	var motion := planar(carrier_velocity)
	var speed := motion.length()
	# Short touches at walking pace; a slightly longer lead while running.
	var lead := lerpf(0.43, 0.68, clampf(speed / 5.2, 0.0, 1.0))
	var desired := center + forward * lead
	var error := planar(desired - global_position)
	var wanted := (motion + error * CONTROL_GAIN).limit_length(minf(7.5, maxf(2.4, speed + 1.8)))
	var difference := (wanted - planar(linear_velocity)).limit_length(CONTROL_ACCEL * dt)
	# No vertical impulse: the ball rolls on the turf and can still be tackled.
	if difference.length_squared() > 0.000001:
		sleeping = false
		apply_central_impulse(difference * mass)
	controlled = true
	control_touch_clock = maxf(0.0, control_touch_clock - dt)
	if difference.length_squared() > 0.0025 and control_touch_clock <= 0.0:
		touch_count += 1
		last_contact_position = global_position
		control_touch_clock = 0.11 if speed > 3.5 else 0.16
	return true

func cushion(center: Vector3, dt: float) -> void:
	# Arrest the previous dribble as the kicking animation prepares.
	if can_control(center) and free_timer <= 0.0:
		var brake := (-planar(linear_velocity)).limit_length(CONTROL_ACCEL * dt)
		if brake.length_squared() > 0.000001:
			sleeping = false
			apply_central_impulse(brake * mass)


func _ready() -> void:
	mass = 0.43
	gravity_scale = 1.0
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.025
	angular_damp = 0.12
	max_contacts_reported = 8
	contact_monitor = true
	collision_layer = 4
	# The body capsule is NOT a football boot. Contacts with feet are tested
	# against their animated positions by LabPlayer; the pitch is rigid physics.
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.38
	pm.friction = 0.52
	physics_material_override = pm
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	add_child(shape)
	var res = load("res://assets/Ballon.glb")
	if res is PackedScene:
		add_child(res.instantiate())
	else:
		var mesh := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = RADIUS
		s.height = RADIUS*2.0
		mesh.mesh = s
		add_child(mesh)
	original_spawn = position

func launch(direction: Vector3, speed: float, lift: float, spin: float = 0.0, kind: String = "tir") -> void:
	var d := Vector3(direction.x, 0, direction.z).normalized()
	if d.length_squared() < 0.001:
		return
	sleeping = false
	free_timer = 0.7
	controlled = false
	control_touch_clock = 0.0
	var desired := d*speed + Vector3.UP*lift
	# One discrete impulse at foot contact. Never change the ball's position.
	apply_central_impulse((desired - linear_velocity)*mass)
	# Right-handed axis: forward ground roll, controlled sidespin and backspin.
	angular_velocity = Vector3.UP*spin + d.cross(Vector3.UP)*minf(speed/RADIUS,48.0)*(0.12 if lift > 2.0 else -0.75)
	last_hit_speed = desired.length()
	last_hit_kind = kind
	struck.emit(last_hit_speed)

func tap(direction: Vector3, target_speed: float, contact: Vector3, trap := false) -> void:
	var d := Vector3(direction.x,0,direction.z).normalized()
	var h := Vector3(linear_velocity.x,0,linear_velocity.z)
	var wanted := d*target_speed
	var dv := (wanted-h).limit_length(5.5 if trap else 4.5)
	sleeping = false
	apply_central_impulse((dv + Vector3.UP*(-maxf(0.0,linear_velocity.y)*0.45 if trap else 0.0))*mass)
	angular_velocity = Vector3.UP.cross(wanted)/RADIUS*0.86
	touch_count += 1
	last_contact_position = contact
	controlled = true

func reset_to(p: Vector3) -> void:
	reset_position = p
	reset_requested = true
	free_timer = 0
	controlled = false
	control_touch_clock = 0.0
	sleeping = false

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	free_timer = maxf(0.0,free_timer-state.step)
	if reset_requested:
		state.transform = Transform3D(Basis.IDENTITY, reset_position)
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		reset_requested = false
		prior_vertical = 0.0
		was_grounded = false
		return
	contact_count = state.get_contact_count()
	var on_grass := false
	for i in range(contact_count):
		if state.get_contact_local_normal(i).y > 0.52:
			on_grass = true
	var v := state.linear_velocity
	# On the first turf impact, enforce a measured-looking low restitution
	# rather than relying on material-combination defaults. No height correction.
	if (on_grass or (state.transform.origin.y < RADIUS+0.035 and v.y > prior_vertical*0.5)) and not was_grounded and prior_vertical < -1.45:
		v.y = maxf(v.y,-prior_vertical*0.46)
		state.linear_velocity = v
	was_grounded = on_grass and v.y < 0.60
	prior_vertical = v.y
	if (on_grass or state.transform.origin.y < RADIUS+0.035) and absf(v.y) < 0.65:
		var horizontal := Vector3(v.x, 0.0, v.z).move_toward(Vector3.ZERO, rolling_resistance*state.step)
		state.linear_velocity = Vector3(horizontal.x, v.y, horizontal.z)
		var roll := Vector3.UP.cross(horizontal)/RADIUS
		state.angular_velocity = state.angular_velocity.lerp(roll, minf(1.0,state.step*9.0))
		if horizontal.length() < 0.035:
			state.linear_velocity = Vector3(0,v.y,0)
			state.angular_velocity = state.angular_velocity.move_toward(Vector3.ZERO, 15.0*state.step)
	else:
		# Quadratic aerodynamic drag, capped Magnus effect. Gravity from solver.
		var drag := -v*v.length()*0.017
		var magnus := state.angular_velocity.cross(v)*0.008 if enable_magnus else Vector3.ZERO
		state.linear_velocity += (drag+magnus.limit_length(2.8))*state.step

