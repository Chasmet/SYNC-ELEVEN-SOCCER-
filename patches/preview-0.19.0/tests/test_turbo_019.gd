extends SceneTree
var g:TeamTraining
var failures:=0
func check(ok:bool,msg:String)->void:
	print(("OK " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func step(n:int)->void:
	for i in n:await physics_frame
func scenario(turbo:bool,carrying:bool)->Dictionary:
	g.pad.reset_inputs()
	g.tactics.reset()
	g.camera_director.auto_replay=false
	g.opposition_pressing=false
	g.at_kickoff=false
	g.pending.clear()
	g.clear_buffer()
	g.receiver=null
	g.keeper_holding=null
	g.restart_timer=0.0
	g.foul_pause=0.0
	g.match_over=false
	g.selected.cooldown=0.0
	g.set_selected(g.players[8])
	var p:=g.selected
	for o in g.players:
		if o!=p:o.position=Vector3(26 if o.team==0 else -26,0,float(o.slot)*1.5)
	p.home=Vector3(0,0,13)
	p.reset_player()
	p.heading=Vector3.FORWARD
	g.owner_player=p if carrying else g.players[13]
	var dir:=Vector3.FORWARD
	if not carrying:
		g.ball.reset_to(g.owner_player.position+Vector3(0,.12,.3))
	else:
		g.ball.reset_to(p.position+Vector3(0,.12,-.49))
	g.ball.freeze=false
	await step(5)
	g.switch_delay=5.0
	g.joystick.value=Vector2.UP
	# The simulated stick points forward for the isolated sprint, in pitch coordinates.
	g.pad.down(1,g.pad.center(4))
	if turbo:
		g.pad.advance_gestures(.04);g.pad.up(1);g.pad.advance_gestures(.08);g.pad.down(1,g.pad.center(4))
	var travel:=0.0
	var max_speed:=0.0
	var max_gap:=0.0
	var retained:=0
	var start:=p.position
	for i in 76:
		# Replicates the main pad-selected running-speed calculation, but isolates the
		# ball and legs from opponents so the speed comparison is deterministic.
		var speed:=lerpf(5.5,7.85,float(p.data.stats.vitesse)*.01)
		if g.pad.boosted():speed*=1.23
		if carrying:
			speed*=lerpf(.78,.89,float(p.brain.traits.touch))
			if g.pad.boosted():speed=minf(speed,7.8)
		var wish:=dir
		if carrying:
			wish=g.carry_control(p,wish,speed)
			speed=p.carry_speed
		p.ball_focus=g.ball.position if carrying else Vector3.INF
		p.steer(wish,speed,1.0/60,carrying)
		if carrying:
			g.choose_owner(1.0/60)
			g.dribble(1.0/60)
			if g.owner_player==p:retained+=1
			max_gap=maxf(max_gap,g.flat(g.ball.position-p.position).length())
		g.pad.advance_gestures(1.0/60)
		max_speed=maxf(max_speed,g.flat(p.velocity).length())
		await step(1)
	travel=p.position.distance_to(start)
	g.pad.up(1)
	return {"distance":travel,"speed":max_speed,"gap":max_gap,"retained":retained}
func run()->void:
	root.size=Vector2i(1560,720)
	root.get_node("Career").friendly("C01","C02",1)
	g=load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(18)
	g.set_physics_process(false);g.set_process(false)
	var normal=await scenario(false,false)
	var boost=await scenario(true,false)
	var carrying=await scenario(false,true)
	var carrying_boost=await scenario(true,true)
	print("No ball normal=",normal," turbo=",boost)
	print("With ball normal=",carrying," turbo=",carrying_boost)
	check(boost.speed>normal.speed*1.12,"turbo produces faster actual running speed")
	check(boost.distance>normal.distance*1.10,"turbo covers more pitch")
	check(carrying_boost.speed>carrying.speed*1.05,"turbo accelerates with ball")
	check(carrying_boost.retained>=70 and carrying_boost.gap<2.05,"turbo preserves dribble possession")
	g.queue_free();await process_frame
	print("TURBO failures=",failures)
	quit(failures)
