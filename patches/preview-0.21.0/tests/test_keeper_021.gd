extends SceneTree
var failures:=0
var g:TeamTraining
const DT:=1.0/60
func check(ok:bool,msg:String)->void:
	print(("OK " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func step(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func prepare(p:TrainingPlayer)->void:
	p.home=Vector3(0,0,-47.8 if p.team==1 else 47.8)
	p.reset_player()
	p.look_target=p.position+p.heading*10
	g.keeper_holding=null
	g.keeper_contact_lock=0
	g.keeper_hold_age=0
	g.owner_player=null
	g.pending.clear()
	g.ball.freeze=true
	g.ball.position=Vector3(20,.12,0)
	await step(3)
func run()->void:
	root.size=Vector2i(1280,720)
	root.get_node("Career").friendly("C01","C02",1)
	g=load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(18)
	g.set_physics_process(false)
	g.set_process(false)
	g.at_kickoff=false
	for other in g.players:
		if not other.keeper:other.position=Vector3(26 if other.team==0 else -26,0,other.slot*1.1)
	for p:TrainingPlayer in [g.players[0],g.players[g.roster_size]]:
		var label:="team "+str(p.team)
		check(p.animation.has_animation("gardien/Plongeon_Droite_Haut"),label+" corrected high dive clip present")
		for test in [[-1.6,.38,"Plongeon_Gauche_Bas"],[1.6,1.58,"Plongeon_Droite_Haut"],[0.0,.22,"Arret_Bas"],[0.0,1.47,"Arret_Haut"],[0.0,2.0,"Sortie_Aerienne"],[0.0,.95,"Captation_Poitrine"]]:
			await prepare(p)
			var origin:Vector3=p.position
			var right:Vector3=p.heading.cross(Vector3.UP)
			var dest:Vector3=origin+right*float(test[0])+p.heading*.25
			p.begin_keeper_save(dest,float(test[1]))
			check(p.current_clip.ends_with(test[2]),label+" "+str(test[2])+" selected")
			var min_y:=999.0
			var max_root:=0.0
			var max_step:=0.0
			var last:Vector3=p.position
			var min_head:=999.0
			for i in range(99):
				p.steer(Vector3.ZERO,0,DT,false)
				for b in ["hand.L","hand.R","toe.L","toe.R","foot.L","foot.R","head"]:
					var point:Vector3=p.keeper_hand(b)
					min_y=minf(min_y,point.y-p.position.y)
				min_head=minf(min_head,p.keeper_hand("head").y-p.position.y)
				max_root=maxf(max_root,g.flat(p.position-origin).length())
				max_step=maxf(max_step,g.flat(p.position-last).length())
				last=p.position
				await step(1)
			print(label," ",test[2]," min bone y ",min_y," root ",max_root," step ",max_step," head min ",min_head)
			check(min_y>-.025,label+" "+str(test[2])+" no skeleton penetration")
			check(max_root<1.6 and max_step<.13,label+" "+str(test[2])+" no doubled root or jump")
			if absf(float(test[0]))>1:check(min_head<1.0 and (p.position-origin).dot(right)*signf(float(test[0]))>.7,label+" lateral fall and correct direction")
			check(p.current_clip.ends_with("Position_Gardien") and p.action_remaining<=0,label+" returns to ready pose")
		await prepare(p)
		g.ball.position=p.position+p.heading*.50+Vector3.UP*.90
		g.catch_keeper(p,.90)
		for i in range(80):
			p.steer(Vector3.ZERO,0,DT,true)
			g.update_keeper_ball(DT)
			await step(1)
		check(g.keeper_holding==p and g.ball.freeze and p.current_clip.ends_with("Maintien_Ballon"),label+" catch and hold pose")
		var separation:float=p.keeper_hand("hand.L").distance_to(p.keeper_hand("hand.R"))
		var anchor_error:=g.ball.position.distance_to(p.keeper_ball_anchor())
		print(label," grip separation ",separation," anchor error ",anchor_error)
		check(separation<.42 and anchor_error<.06,label+" ball centred in gloves")
		var target:Vector3=p.position+p.heading*14
		check(g.queue_kick(p,target,13.0,.3,"Passe"),label+" throw queued")
		var release_tick:=-1
		for i in range(65):
			p.steer(Vector3.ZERO,0,DT,g.keeper_holding==p)
			g.handle_kick(DT)
			g.update_keeper_ball(DT)
			if not g.ball.freeze and release_tick<0:release_tick=i
			await step(1)
		check(release_tick>=22 and release_tick<=30 and g.keeper_holding==null,label+" release synchronized after arm windup")
		print(label," release tick ",release_tick)
	g.queue_free()
	await process_frame
	print("KEEPER 0.21.0 failures=",failures)
	quit(failures)
