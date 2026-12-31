extends RefCounted
## Keeper only: bake corrected versions of original authored actions. Root
## translation is driven by the CharacterBody3D; the rig supplies articulation.
const SIDES = [".L", ".R"]
var rig: Skeleton3D
var player: AnimationPlayer
var path: String
var pelvis: int
var root_id:int
var ready_pelvis:Vector3
var ready: Array = []
var low: Array = []
var names: PackedStringArray = []
var lib := AnimationLibrary.new()

func source(name_: String) -> String:
	return "complement/"+name_ if player.has_animation("complement/"+name_) else name_

func read_pose() -> Array:
	var result: Array = []
	for i in rig.get_bone_count():
		result.append([rig.get_bone_pose_position(i), rig.get_bone_pose_rotation(i), rig.get_bone_pose_scale(i)])
	return result

func apply_pose(pose: Array) -> void:
	for i in pose.size():
		rig.set_bone_pose_position(i,pose[i][0])
		rig.set_bone_pose_rotation(i,pose[i][1])
		rig.set_bone_pose_scale(i,pose[i][2])
	rig.force_update_all_bone_transforms()

func mix(a: Array,b: Array,t: float) -> Array:
	var result: Array = []
	for i in a.size():
		result.append([a[i][0].lerp(b[i][0],t),a[i][1].slerp(b[i][1],t).normalized(),a[i][2].lerp(b[i][2],t)])
	return result

func sample(clip: String, phase: float) -> Array:
	var actual := source(clip)
	if not player.has_animation(actual): return ready
	player.play(actual,0.0)
	player.advance(0.0)
	player.seek(clampf(phase,0.0,0.9999)*player.current_animation_length,true)
	rig.force_update_all_bone_transforms()
	return read_pose()

func bone_position(name_: String) -> Vector3:
	var id := rig.find_bone(name_)
	return rig.get_bone_global_pose(id).origin if id>=0 else Vector3.ZERO

func rotate_bone(id: int,q: Quaternion) -> void:
	var pose:=rig.get_bone_global_pose(id).basis.orthonormalized()
	var parent:=rig.get_bone_parent(id)
	var local:=rig.get_bone_global_pose(parent).basis.orthonormalized() if parent>=0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(id,(local.inverse()*Basis(q)*pose).get_rotation_quaternion())
	rig.force_update_all_bone_transforms()

func aim(id: int,child: int,wish: Vector3) -> void:
	var old:=rig.get_bone_global_pose(child).origin-rig.get_bone_global_pose(id).origin
	if old.length_squared()>.0001 and wish.length_squared()>.0001:
		rotate_bone(id,Quaternion(old.normalized(),wish.normalized()))

func arm_to(suffix: String,target: Vector3,weight: float) -> void:
	var upper:=rig.find_bone("upper_arm"+suffix)
	var elbow:=rig.find_bone("forearm"+suffix)
	var hand:=rig.find_bone("hand"+suffix)
	if mini(upper,mini(elbow,hand))<0:return
	var a:=rig.get_bone_global_pose(upper).origin
	var b:=rig.get_bone_global_pose(elbow).origin
	var c:=rig.get_bone_global_pose(hand).origin
	var la:=a.distance_to(b)
	var lb:=b.distance_to(c)
	var ray:=c.lerp(target,weight)-a
	if ray.length_squared()<.0001:return
	var direction:=ray.normalized()
	var distance:=clampf(ray.length(),absf(la-lb)+.02,(la+lb)*.98)
	var outward:=1.0 if suffix==".L" else -1.0
	var pole:=Vector3(outward,-.68,-.10)
	pole-=direction*pole.dot(direction)
	if pole.length_squared()<.01:pole=Vector3.UP-direction*direction.y
	var along:float=(la*la-lb*lb+distance*distance)/(2.0*distance)
	var bend:=sqrt(maxf(.0001,la*la-along*along))
	var knee:=a+direction*along+pole.normalized()*bend
	aim(upper,elbow,knee-a)
	aim(elbow,hand,a+direction*distance-rig.get_bone_global_pose(elbow).origin)

func align_hands(center: Vector3, weight: float) -> void:
	arm_to(".L",center+Vector3(.145,0,0),weight)
	arm_to(".R",center-Vector3(.145,0,0),weight)

func floor_correct() -> void:
	var correction:=0.0
	for name_ in ["foot.L","foot.R","toe.L","toe.R","hand.L","hand.R","forearm.L","forearm.R","shin.L","shin.R","head","pelvis"]:
		var id:=rig.find_bone(name_)
		if id<0:continue
		var point:=rig.get_bone_global_pose(id).origin
		var margin:=.095 if name_.begins_with("hand") or name_.begins_with("forearm") else .038
		correction=maxf(correction,margin-point.y)
	if correction>0:
		var parent:=rig.get_bone_parent(pelvis)
		var parent_basis:=rig.get_bone_global_pose(parent).basis
		rig.set_bone_pose_position(pelvis,rig.get_bone_pose_position(pelvis)+parent_basis.inverse()*Vector3.UP*correction)
		rig.force_update_all_bone_transforms()

func write_pose(a:Animation,t:float) -> void:
	for i in rig.get_bone_count():
		a.position_track_insert_key(i*2,t,rig.get_bone_pose_position(i))
		a.rotation_track_insert_key(i*2+1,t,rig.get_bone_pose_rotation(i))

func new_clip(length_:float,loop:=false)->Animation:
	var a:=Animation.new()
	a.length=length_
	a.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in rig.get_bone_count():
		var p:=NodePath(path+":"+rig.get_bone_name(i))
		var pos:=a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(pos,p)
		var rot:=a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rot,p)
	return a

func bake_dive(name_:String,height:float) -> void:
	var duration:=1.38
	var a:=new_clip(duration)
	var fallen:=sample(name_,.83)
	var crouch:=low
	var steps:=42
	for i in range(steps+1):
		var t:=duration*float(i)/steps
		var pose:Array
		if t<.58:pose=sample(name_,lerpf(0,.66,t/.58))
		elif t<.75:pose=mix(sample(name_,.66),fallen,smoothstep(.58,.75,t))
		elif t<1.12:pose=mix(fallen,crouch,smoothstep(.75,1.12,t))
		else:pose=mix(crouch,ready,smoothstep(1.12,duration,t))
		apply_pose(pose)
		# The original clip moves AND rotates the root bone. Centre the rig at
		# its pelvis in skeleton space, rather than zeroing a child-local axis.
		var root_pose:=rig.get_bone_pose_position(root_id)
		var center:=rig.get_bone_global_pose(pelvis).origin
		root_pose.x-=center.x-ready_pelvis.x
		root_pose.z-=center.z-ready_pelvis.z
		var airborne:=sin(clampf(t/.62,0.0,1.0)*PI)
		root_pose.y+=height*airborne
		rig.set_bone_pose_position(root_id,root_pose)
		rig.force_update_all_bone_transforms()
		# The landing hand braces on the turf rather than penetrating it.
		for suffix in SIDES:
			var hand:=bone_position("hand"+suffix)
			if hand.y<.14:
				hand.y=.14
				arm_to(suffix,hand,1.0)
		floor_correct()
		write_pose(a,t)
	lib.add_animation(name_+("_Haut" if height>.1 else "_Bas"),a)

func bake_catch(name_:String,original:String,duration:float,hold:bool) -> void:
	var a:=new_clip(duration,hold)
	var steps:=maxi(8,int(duration*30))
	for i in range(steps+1):
		var t:=duration*float(i)/steps
		var phase:=t/duration
		var pose:=sample(original,0.54 if hold else phase)
		apply_pose(pose)
		var center:=(bone_position("hand.L")+bone_position("hand.R"))*.5
		if hold:
			center=Vector3(0,1.18+sin(phase*TAU)*.009,.47)
		elif name_=="Arret_Bas":
			center.y=lerpf(center.y,.30,sin(phase*PI)*.83)
			center.z=maxf(center.z,.39)
		align_hands(center,1.0 if hold else smoothstep(0.0,.25,phase)*(1.0-smoothstep(.72,1.0,phase)))
		floor_correct()
		write_pose(a,t)
	lib.add_animation(name_,a)

func install(s:Skeleton3D,p:AnimationPlayer)->void:
	rig=s
	player=p
	pelvis=rig.find_bone("pelvis")
	root_id=rig.find_bone("root")
	if pelvis<0 or root_id<0:return
	path=str(player.get_node(player.root_node).get_path_to(rig))
	ready=sample("Position_Gardien",0.0)
	if ready.is_empty():return
	ready_pelvis=rig.get_bone_global_pose(pelvis).origin
	low=sample("Arret_Bas",.4)
	for name_ in ["Plongeon_Gauche","Plongeon_Droite"]:
		if player.has_animation(source(name_)):
			bake_dive(name_,0.0)
			bake_dive(name_,.28)
	for clip in ["Arret_Bas","Arret_Haut","Captation_Poitrine","Sortie_Aerienne"]:
		if player.has_animation(source(clip)):
			bake_catch(clip,clip, .86 if clip=="Arret_Bas" else 1.02,false)
	bake_catch("Maintien_Ballon","Captation_Poitrine",1.20,true)
	player.stop()
	apply_pose(ready)
	player.add_animation_library("gardien",lib)
