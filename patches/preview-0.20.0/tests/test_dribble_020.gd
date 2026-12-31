extends SceneTree
var failures:=0
func check(ok:bool,what:String)->void:
	print(("OK " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func step(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func run()->void:
	root.size=Vector2i(1560,720)
	root.get_node("Career").friendly("C04","C05",1)
	var g:TeamTraining=load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(18)
	g.set_physics_process(false)
	g.set_process(false)
	g.camera_director.auto_replay=false
	g.at_kickoff=false
	var p:TrainingPlayer=g.selected
	for o in g.players:
		if o!=p:o.position=Vector3(26 if o.team==0 else -26,0,float(o.slot)*1.5)
	p.home=Vector3(0,0,13)
	p.reset_player()
	g.owner_player=p
	g.receiver=null
	g.pending.clear()
	g.ball.freeze=false
	g.ball.reset_to(p.position+Vector3(0,.12,-.49))
	await step(8)
	var max_gap:=0.0
	var retained:=0
	var ticks:=0
	for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3.ZERO]:
		for i in range(75):
			var speed:=7.8 if ticks>=300 else 4.25
			var wish:=g.carry_control(p,direction,speed)
			p.ball_focus=g.ball.global_position
			p.steer(wish,p.carry_speed,1.0/60,g.owner_player==p)
			g.choose_owner(1.0/60)
			var before:=g.ball.position
			g.dribble(1.0/60)
			if g.ball.position.distance_to(before)>.001:check(false,"ball teleported")
			await step(1)
			ticks+=1
			if g.owner_player==p:retained+=1
			max_gap=maxf(max_gap,g.flat(g.ball.position-p.position).length())
		check(g.owner_player==p,"keeps ball on direction "+str(direction))
	print("Max distance: ",max_gap,"; retained ",retained,"/",ticks)
	check(retained==ticks and max_gap<1.38,"continuous control, including turbo and 180 degree turns")
	check(g.flat(g.ball.linear_velocity).length()<.35,"ball stops with joystick")
	check(p.gait_speed<.2,"player stops with joystick")
	g.ball.launch(Vector3.FORWARD,20.0,1.0,0.0,"Regression shot")
	g.owner_player=null
	g.dribble(1.0/60)
	await step(10)
	check(g.ball.linear_velocity.length()>12.0 and not g.ball.controlled,"shot remains free after release")
	check(g.ball.get_parent()==g.world,"independent rigid ball")
	g.queue_free()
	await process_frame
	print("DRIBBLE 0.20.0 failures=",failures)
	quit(failures)
