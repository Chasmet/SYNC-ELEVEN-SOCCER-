extends SkeletonModifier3D
## Stride-aware two-bone leg IK on the flat football pitch. Original GLBs and
## action animations remain untouched. Only locomotion is corrected.
var profile: Dictionary = {}
var weight_move := 0.0
var weight_idle := 0.0
var phase := 0.0
var glance := 0.0
var clock := 0.0
var lean := 0.0
var bank := 0.0
var stride_angle := 0.0 # retained for compatible callers
var animation_source: AnimationPlayer
var travel := Vector3.ZERO
var step_rate := 0.0
var ground_y := 0.0
var carrying := false
var foot_ik := false
var ids: Dictionary = {}
var legs: Array[Dictionary] = []
var boot_segments: Array = []
var last_origin := Vector3.INF
var locks: Array[Vector3] = [Vector3.INF,Vector3.INF]
var stance: Array[bool] = [false,false]
var contact_ball := Vector3.INF

func reset_layers() -> void:
	weight_idle=0.0
	weight_move=0.0
	glance=0.0
	lean=0.0
	bank=0.0
	stride_angle=0.0
	foot_ik=false
	travel=Vector3.ZERO
	step_rate=0.0
	contact_ball=Vector3.INF
	clear_locks()
	boot_segments.clear()

func clear_locks() -> void:
	locks=[Vector3.INF,Vector3.INF]
	stance=[false,false]
	last_origin=Vector3.INF

func _ready() -> void:
	var s:=get_skeleton()
	if not s:return
	for n in ["spine","chest","neck","head","upper_arm.L","upper_arm.R","forearm.L","forearm.R","pelvis"]:
		ids[n]=s.find_bone(n)
	for suffix in [".L",".R"]:
		var leg:Dictionary={}
		for bone in ["thigh","shin","foot","toe"]:
			leg[bone]=s.find_bone(bone+suffix)
		legs.append(leg)

# Rotate in the skeleton's coordinate system (rig local axes differ between bones).
func rotate_global(s: Skeleton3D, bone: int, rotation: Quaternion) -> void:
	if bone<0:return
	var pose:=s.get_bone_global_pose(bone).basis.orthonormalized()
	var parent:=s.get_bone_parent(bone)
	var base:=s.get_bone_global_pose(parent).basis.orthonormalized() if parent>=0 else Basis.IDENTITY
	s.set_bone_pose_rotation(bone,(base.inverse()*Basis(rotation)*pose).get_rotation_quaternion())

func offset(s: Skeleton3D, name_: String, axis: Vector3, angle: float) -> void:
	var i:int=ids.get(name_,-1)
	if i<0 or absf(angle)<.00001:return
	rotate_global(s,i,Quaternion(axis,angle))

func aim_bone(s: Skeleton3D, bone: int, child: int, direction: Vector3) -> void:
	var d:=s.get_bone_global_pose(child).origin-s.get_bone_global_pose(bone).origin
	if d.length_squared()<.00001 or direction.length_squared()<.00001:return
	rotate_global(s,bone,Quaternion(d.normalized(),direction.normalized()))

func solve_leg(s: Skeleton3D, leg: Dictionary, target: Vector3, blend:float) -> void:
	var top:int=leg.thigh
	var mid:int=leg.shin
	var ankle:int=leg.foot
	if mini(top,mini(mid,ankle))<0:return
	var a:=s.get_bone_global_pose(top).origin
	var b:=s.get_bone_global_pose(mid).origin
	var c:=s.get_bone_global_pose(ankle).origin
	var sole:=s.get_bone_global_pose(ankle).basis.orthonormalized()
	var length_a:=a.distance_to(b)
	var length_b:=b.distance_to(c)
	if minf(length_a,length_b)<.05:return
	var ray:=c.lerp(target,blend)-a
	var distance:=clampf(ray.length(),absf(length_a-length_b)+.025,(length_a+length_b)*.975)
	if ray.length_squared()<.0001:return
	var direction:=ray.normalized()
	var pole:=b-a-direction*(b-a).dot(direction)
	# Keep the bend on the footballer's forward side, including contact frames.
	var forward:=Vector3.BACK-direction*Vector3.BACK.dot(direction)
	if pole.length_squared()<.0001 or pole.dot(forward)<0.0:pole=forward
	if pole.length_squared()<.0001:return
	var along:float=(length_a*length_a+distance*distance-length_b*length_b)/(2.0*distance)
	var bend:=sqrt(maxf(.0001,length_a*length_a-along*along))
	var knee:=a+direction*along+pole.normalized()*bend
	aim_bone(s,top,mid,knee-a)
	aim_bone(s,mid,ankle,a+direction*distance-s.get_bone_global_pose(mid).origin)
	# Keep the original shoe's orientation after leg correction.
	var parent:=s.get_bone_global_pose(mid).basis.orthonormalized()
	s.set_bone_pose_rotation(ankle,(parent.inverse()*sole).get_rotation_quaternion())

func adjust_feet(s: Skeleton3D) -> void:
	var walking_speed:=travel.length()
	if not foot_ik or walking_speed<.2 or step_rate<.5:
		clear_locks()
		return
	if last_origin.is_finite() and s.global_position.distance_to(last_origin)>1.1:clear_locks()
	last_origin=s.global_position
	var dir:=travel.normalized()
	var lateral:=Vector3.UP.cross(dir)
	var stride_length:=clampf(walking_speed/maxf(1.0,step_rate)*.47,.07,.61)
	var height:=lerpf(.10,.24,smoothstep(1.0,6.0,walking_speed))
	var stand_fraction:=lerpf(.58,.42,smoothstep(1.1,5.4,walking_speed))
	var strength:=smoothstep(.20,1.10,walking_speed)
	var root:=s.global_position
	for i in range(legs.size()):
		var leg:=legs[i]
		var ankle:int=leg.foot
		var toe:int=leg.toe
		var hip:int=leg.thigh
		if mini(ankle,mini(toe,hip))<0:continue
		var ankle_world:=s.to_global(s.get_bone_global_pose(ankle).origin)
		var toe_world:=s.to_global(s.get_bone_global_pose(toe).origin)
		var hip_world:=s.to_global(s.get_bone_global_pose(hip).origin)
		var side_offset:=clampf((hip_world-root).dot(lateral),-.24,.24)
		var t:=fposmod(phase+float(i)*.5,1.0)
		var planted:=t<stand_fraction
		var advance:float
		var lift:=0.0
		if planted:advance=lerpf(stride_length,-stride_length,t/stand_fraction)
		else:
			var u:float=(t-stand_fraction)/(1.0-stand_fraction)
			advance=lerpf(-stride_length,stride_length,smoothstep(0.0,1.0,u))
			lift=sin(u*PI)*height
		var target:=root+dir*advance+lateral*side_offset
		# Sole height derives from the actual boot orientation, not a generic rig.
		target.y=ground_y+clampf(ankle_world.y-toe_world.y+.052,.055,.23)+lift
		if planted:
			if not stance[i] or not locks[i].is_finite():locks[i]=target
			if Vector2(locks[i].x-hip_world.x,locks[i].z-hip_world.z).length()>.73:locks[i]=target
			target.x=locks[i].x
			target.z=locks[i].z
		else:
			locks[i]=Vector3.INF
			# On a reachable touch the swing foot leans slightly toward the ball.
			if carrying and contact_ball.is_finite() and contact_ball.y-ground_y<.28:
				var to_ball:=contact_ball-target
				to_ball.y=0.0
				if to_ball.length()<.34:
					target+=to_ball.limit_length(.12)*sin((t-stand_fraction)/(1.0-stand_fraction)*PI)
		stance[i]=planted
		solve_leg(s,leg,s.to_local(target),strength*.88)

func cache_boots(s: Skeleton3D) -> void:
	boot_segments.clear()
	for i in range(legs.size()):
		var leg:=legs[i]
		if mini(int(leg.foot),int(leg.toe))<0:continue
		boot_segments.append({"side":i,"ankle":s.get_bone_global_pose(int(leg.foot)).origin,"toe":s.get_bone_global_pose(int(leg.toe)).origin})

func boot_contact(ball_world:Vector3,max_gap:float,preferred:int)->Dictionary:
	var s:=get_skeleton()
	if not s:return {}
	var best:Dictionary={}
	var cost:=INF
	for b in boot_segments:
		var ankle:=s.to_global(b.ankle)
		var toe:=s.to_global(b.toe)
		var point:=Geometry3D.get_closest_point_to_segment(ball_world,ankle,toe)
		var gap:=point.distance_to(ball_world)
		var score:=gap+(.035 if int(b.side)!=preferred else 0.0)
		if gap<=max_gap and score<cost:
			cost=score
			best={"point":point,"gap":gap,"side":int(b.side)}
	return best

func _process_modification() -> void:
	var s:=get_skeleton()
	if not s or profile.is_empty():return
	if animation_source and animation_source.is_playing() and animation_source.current_animation_length>.05:
		phase=fposmod(animation_source.current_animation_position/animation_source.current_animation_length,1.0)
	var p:=phase*TAU
	adjust_feet(s)
	# Lean from the waist with knees and feet unaffected. Negative X tilts +Z forward.
	offset(s,"spine",Vector3.RIGHT,-lean*.60)
	offset(s,"chest",Vector3.RIGHT,-lean*.40+sin(clock*1.6)*.012*weight_idle)
	offset(s,"spine",Vector3.BACK,bank)
	offset(s,"chest",Vector3.FORWARD,(sin(p)*.035*float(profile.sway)+float(profile.asym)*.42)*weight_move)
	offset(s,"neck",Vector3.RIGHT,lean*.48)
	offset(s,"neck",Vector3.UP,glance*.13+sin(p)*.014*weight_move)
	offset(s,"upper_arm.L",Vector3.RIGHT,sin(p)*.16*(float(profile.arm)-.68)*weight_move)
	offset(s,"upper_arm.R",Vector3.RIGHT,-sin(p+float(profile.asym)*6.0)*.16*(float(profile.arm)-.68)*weight_move)
	offset(s,"head",Vector3.UP,sin(clock*float(profile.scan)+float(profile.phase)*TAU)*.08*weight_idle)
	cache_boots(s)
