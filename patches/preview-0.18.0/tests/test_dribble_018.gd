extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label_:String)->void:
	checks+=1
	print(("OK " if ok else "FAIL ")+label_)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func step(n:int)->void:
	for i in range(n):
		await physics_frame
		await process_frame
func run()->void:
	var c=get_root().get_node("Career")
	c.friendly("C04","C05",1)
	var g=load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(12)
	g.set_physics_process(false)
	g.set_process(false)
	g.camera_director.auto_replay=false
	g.at_kickoff=false
	var p:TrainingPlayer=g.selected
	for o in g.players:
		if o!=p:o.position=Vector3(24 if o.team==0 else -24,0,float(o.slot)*2.0)
	p.home=Vector3(0,0,10)
	p.reset_player()
	g.owner_player=p
	g.receiver=null
	g.pending.clear()
	g.ball.freeze=false
	g.ball.reset_to(Vector3(0,.12,9.52))
	await step(10)
	check(p.motion.boot_segments.size()==2,"two actual animated boot segments")
	var initial:=p.position
	var start_touches:int=g.ball.touch_count
	var max_dist:=0.0
	var max_gap:=0.0
	var min_gap:=INF
	var retained:=0
	var touch_ticks:Array[int]=[]
	var last_count:int=g.ball.touch_count
	var pos_before:Vector3=g.ball.position
	for i in range(330):
		var wish:=Vector3.FORWARD if i<120 else Vector3(.66,0,-.75).normalized() if i<195 else Vector3.RIGHT if i<255 else Vector3.ZERO
		var speed:=4.0 if i<210 else 5.85
		wish=g.carry_control(p,wish,speed)
		speed=p.carry_speed
		p.ball_focus=g.ball.global_position
		p.steer(wish,speed,1.0/60,g.owner_player==p)
		g.choose_owner(1.0/60)
		pos_before=g.ball.position
		g.dribble(1.0/60)
		if g.ball.touch_count>last_count:
			last_count=g.ball.touch_count
			touch_ticks.append(i)
			max_gap=maxf(max_gap,p.last_touch_gap)
			min_gap=minf(min_gap,p.last_touch_gap)
			if g.ball.position.distance_to(pos_before)>.001:check(false,"no teleport")
		await step(1)
		max_dist=maxf(max_dist,g.flat(g.ball.position-p.position).length())
		if g.owner_player==p:retained+=1
		if i%30==0:print("frame=",i," speed=",snappedf(p.gait_speed,.01)," dist=",snappedf(g.flat(g.ball.position-p.position).length(),.01)," count=",g.ball.touch_count," owner=",g.owner_player==p," ballv=",snappedf(g.flat(g.ball.linear_velocity).length(),.01))
	check(touch_ticks.size()>=5,"purposeful touches "+str(touch_ticks))
	check(max_gap<=.44 and min_gap<.32,"contacts near boot: "+str(min_gap)+" – "+str(max_gap))
	check(retained>270,"continuous possession "+str(retained)+"/330")
	check(max_dist<2.10,"dribble never escapes "+str(max_dist))
	check(p.position.distance_to(initial)>10,"covered real pitch distance: "+str(p.position.distance_to(initial)))
	check(g.flat(g.ball.linear_velocity).length()<.7,"stop controls rolling ball "+str(g.ball.linear_velocity))
	check(p.gait_speed<.2 and p.current_clip.begins_with("Idle"),"stopped naturally: "+p.current_clip)
	check(g.restarts!=null,"0.17 restart system retained")
	g.queue_free()
	await process_frame
	print("DRIBBLE AND POSTURE 0.18: ",checks," checks, ",failures," failures")
	quit(failures)
