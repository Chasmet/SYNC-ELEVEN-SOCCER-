extends SceneTree
var fail:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("OK " if ok else "FAIL ")+msg)
	if not ok:fail+=1
func _initialize()->void:call_deferred("run")
func tick()->void:
	await physics_frame
	await process_frame
func run()->void:
	var world:=Node3D.new()
	root.add_child(world)
	var floor_body:=StaticBody3D.new()
	floor_body.collision_layer=1
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(120,1,120)
	shape.shape=box
	floor_body.position.y=-.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var rows:Array=JSON.parse_string(FileAccess.get_file_as_string("res://team/roster.json"))
	for idx in [1,3,7]:
		var p:=TrainingPlayer.new()
		p.setup(rows[idx],0,idx,Vector3(0,0,20),false)
		world.add_child(p)
		p.active=true
		for i in 10:await tick()
		for speed in [1.4,3.8,6.2]:
			var planted_samples:=0
			var total_foot:=0.0
			var total_body:=0.0
			var worst_floor:=0.0
			var previous:Array[Vector3]=[Vector3.INF,Vector3.INF]
			var planted:Array[bool]=[false,false]
			for i in 100:
				p.steer(Vector3.FORWARD,speed,1.0/60,speed<4)
				await tick()
				var rig:Skeleton3D=p.motion.get_skeleton()
				for b in p.motion.boot_segments:
					var k:int=b.side
					var boot:=rig.to_global(b.ankle)
					var toe:=rig.to_global(b.toe)
					worst_floor=minf(worst_floor,toe.y-p.position.y)
					if i>25 and p.motion.stance[k] and planted[k] and previous[k].is_finite():
						var d:=boot-previous[k]
						d.y=0
						total_foot+=d.length()
						total_body+=p.gait_speed/60.0
						planted_samples+=1
					previous[k]=boot
					planted[k]=p.motion.stance[k]
			var ratio:=total_foot/maxf(.001,total_body)
			check(planted_samples>25 and ratio<.80,"player "+str(idx)+" speed "+str(speed)+" support slip ratio "+str(ratio)+" samples "+str(planted_samples))
			check(worst_floor>-.14,"toe floor minimum "+str(worst_floor))
			check(absf(p.visual.rotation.x)<.015 and absf(p.visual.rotation.z)<.015,"body tilt isolated in bones")
		p.queue_free()
		await process_frame
	print("FOOTLOCKS: ",checks," checks, ",fail," failures")
	quit(fail)
