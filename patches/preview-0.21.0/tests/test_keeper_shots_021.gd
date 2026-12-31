extends SceneTree
var g:TeamTraining
var fails:=0
const DT:=1.0/60
func _initialize():call_deferred("run")
func step(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok:bool,msg:String)->void:
	print(("OK " if ok else "FAIL ")+msg)
	if not ok:fails+=1
func run()->void:
	root.size=Vector2i(1280,720)
	root.get_node("Career").friendly("C01","C02",1)
	g=load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(16)
	g.set_physics_process(false)
	g.set_process(false)
	g.at_kickoff=false
	for p in g.players:
		if not p.keeper:p.position=Vector3(26 if p.team==0 else -26,0,p.slot*1.1)
	var p:TrainingPlayer=g.players[g.roster_size]
	# Normal RigidBody3D shots: grounded, chest, high, lateral, hard parry, wide miss.
	var saves:=0
	for shot in [[0.0,.13,15.0,0.0],[0.0,.95,17.0,1.8],[0.0,1.45,17.0,2.4],[1.3,1.05,19.0,1.8],[-1.3,1.05,19.0,1.8],[0.0,1.10,32.0,1.0],[5.3,.13,20.0,0.0]]:
		p.home=Vector3(0,0,-48)
		p.reset_player()
		p.look_target=p.position+p.heading*10
		g.keeper_holding=null
		g.keeper_hold_age=0
		g.keeper_contact_lock=0
		g.owner_player=null
		g.pending.clear()
		g.ball.freeze=false
		var point:=Vector3(float(shot[0]),float(shot[1]),-40.0)
		g.ball.reset_to(point)
		await step(3)
		g.ball.launch(Vector3(0,0,-1),float(shot[2]),float(shot[3]),0,"Tir")
		var caught:=false
		var parried:=false
		var actions:=[]
		for i in range(63):
			p.look_target=g.ball.position
			p.steer(Vector3.ZERO,0,DT,false)
			g.update_keeper_ball(DT)
			if not p.current_clip in actions:actions.append(p.current_clip)
			if g.keeper_holding==p:caught=true
			if g.ball.last_hit_kind=="Parade":parried=true
			if caught or parried:break
			await step(1)
		print("SHOT ",shot," caught=",caught," parried=",parried," clips=",actions," pos=",g.ball.position)
		if absf(float(shot[0]))<4:
			if caught or parried:saves+=1
		else:check(not caught and not parried,"wide ball not magnetized")
	check(saves>=4,"real on-target saves >=4/6, actual "+str(saves))
	g.queue_free()
	await process_frame
	print("SHOTS failures=",fails)
	quit(fails)
