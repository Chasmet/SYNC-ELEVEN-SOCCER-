extends RigidBody3D
class_name LabFootball

signal struck(speed: float)
const RADIUS := 0.11
var visual_path: String="res://assets/Ballon.glb"
var original_spawn := Vector3.ZERO
var contact_count := 0
var last_hit_speed := 0.0
var last_hit_kind := ""
var rolling_resistance := 0.74
const AIR_DRAG := 0.014
const MAX_SPEED := 35.0
const MAX_SPIN := 125.0
var enable_magnus := true
var reset_requested := false
var reset_position := Vector3.ZERO
var free_timer := 0.0
var controlled := false
var touch_count := 0
var last_contact_position := Vector3.ZERO
var prior_vertical := 0.0
var was_grounded := false

# Local, bounded assistance; never attach or teleport the rigid body.
const CONTROL_REACH := 1.60
const CONTROL_HEIGHT := 0.38
const CONTROL_ACCEL := 64.0
const CONTROL_GAIN := 11.0
var guidance_clock := 0.0

func planar(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func guide(center: Vector3, heading: Vector3, carrier_velocity: Vector3, dt: float, contact: Dictionary = {}) -> bool:
	var relative := global_position-center
	if reset_requested or free_timer>0.0 or relative.y>CONTROL_HEIGHT or relative.y<-.15 or planar(relative).length()>CONTROL_REACH:
		return false
	var forward := planar(heading).normalized()
	if forward.is_zero_approx(): return false
	var motion := planar(carrier_velocity)
	var speed := motion.length()
	var lead := lerpf(.43,.78,clampf(speed/7.8,0.0,1.0))
	var error := planar(center+forward*lead-global_position)
	var wanted := (motion+error*CONTROL_GAIN).limit_length(minf(10.0,maxf(2.4,speed+2.0)))
	var change := (wanted-planar(linear_velocity)).limit_length(CONTROL_ACCEL*dt)
	if change.length_squared()>.000001:
		sleeping=false
		apply_central_impulse(change*mass)
	controlled=true
	# Audible/recorded boot contacts remain separate from the continuous assist.
	guidance_clock=maxf(0.0,guidance_clock-dt)
	if not contact.is_empty() and guidance_clock<=0.0 and change.length_squared()>.001:
		touch_count+=1
		last_contact_position=contact.point
		guidance_clock=lerpf(.18,.10,clampf(speed/7.8,0.0,1.0))
	return true

func cushion(center: Vector3, dt: float) -> void:
	var relative := global_position-center
	if reset_requested or free_timer>0.0 or relative.y>CONTROL_HEIGHT or planar(relative).length()>CONTROL_REACH:return
	var change:=(-planar(linear_velocity)).limit_length(CONTROL_ACCEL*dt)
	if change.length_squared()>.000001:
		sleeping=false
		apply_central_impulse(change*mass)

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
	pm.bounce = 0.34
	pm.friction = 0.52
	physics_material_override = pm
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	add_child(shape)
	var res = load(visual_path)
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
	guidance_clock=0.0
	var desired := d*clampf(speed,0.0,MAX_SPEED) + Vector3.UP*clampf(lift,0.0,12.0)
	# One discrete impulse at foot contact. Never change the ball's position.
	apply_central_impulse((desired - linear_velocity)*mass)
	# Right-handed axis: forward ground roll, controlled sidespin and backspin.
	# Roll on the grass; lofted balls carry backspin, with sidespin for curve.
	var roll := Vector3.UP.cross(d) * minf(speed/RADIUS,MAX_SPIN)
	angular_velocity = (roll * (-0.20 if lift > 2.0 else 0.90) + Vector3.UP*clampf(spin,-25.0,25.0)).limit_length(MAX_SPIN)
	last_hit_speed = desired.length()
	last_hit_kind = kind
	struck.emit(last_hit_speed)

func tap(direction: Vector3, target_speed: float, contact: Vector3, trap := false) -> void:
	var d := Vector3(direction.x,0,direction.z).normalized()
	var h := Vector3(linear_velocity.x,0,linear_velocity.z)
	var wanted := d * clampf(target_speed,0.0,9.0)
	# A boot can dissipate incoming momentum on reception; a dribble touch
	# has a smaller impulse and never teleports or attaches the ball.
	var dv := (wanted-h).limit_length(6.8 if trap else 3.8)
	sleeping = false
	var vertical := clampf(-linear_velocity.y*0.55,-2.5,2.5) if trap else 0.0
	apply_central_impulse((dv + Vector3.UP*vertical)*mass)
	var new_roll := Vector3.UP.cross(h+dv)/RADIUS
	angular_velocity = angular_velocity.lerp(new_roll,0.64 if trap else 0.42).limit_length(MAX_SPIN)
	touch_count += 1
	last_contact_position = contact
	controlled = true

func reset_to(p: Vector3) -> void:
	reset_position = p
	reset_requested = true
	free_timer = 0
	controlled = false
	guidance_clock=0.0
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
	# Distinguish a real landing from rolling and small solver vibrations.
	var near_ground := state.transform.origin.y < RADIUS+0.038
	var grounded := (on_grass or near_ground) and absf(v.y)<0.68
	if (on_grass or near_ground) and not was_grounded and prior_vertical < -1.45 and v.y >= -0.2:
		# Restitution decreases on gentle impacts; prevent repeated trampoline bounces.
		var restitution := lerpf(0.33,0.48,clampf(-prior_vertical/9.0,0.0,1.0))
		v.y = minf(maxf(v.y,-prior_vertical*restitution*0.82),-prior_vertical*restitution)
		state.linear_velocity = v
		grounded = v.y < 0.68
	was_grounded = grounded
	prior_vertical = v.y
	if grounded:
		var horizontal := Vector3(v.x,0.0,v.z)
		var speed := horizontal.length()
		var resistance := rolling_resistance + 0.012*speed
		horizontal = horizontal.move_toward(Vector3.ZERO,resistance*state.step)
		state.linear_velocity = Vector3(horizontal.x,v.y,horizontal.z)
		# Spin follows travelled distance rather than an unrelated animation.
		var roll := Vector3.UP.cross(horizontal)/RADIUS
		var side_spin := Vector3.UP*state.angular_velocity.y*exp(-2.2*state.step)
		state.angular_velocity = state.angular_velocity.lerp(roll+side_spin,1.0-exp(-8.0*state.step))
		if horizontal.length()<0.045:
			state.linear_velocity = Vector3(0.0,v.y if absf(v.y)>.15 else 0.0,0.0)
			state.angular_velocity = state.angular_velocity.move_toward(Vector3.ZERO,18.0*state.step)
	else:
		var drag := -v*v.length()*AIR_DRAG
		var magnus := state.angular_velocity.cross(v)*0.0065 if enable_magnus else Vector3.ZERO
		state.linear_velocity += (drag+magnus.limit_length(2.5))*state.step
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED+5.0)
	state.angular_velocity = state.angular_velocity.limit_length(MAX_SPIN)
