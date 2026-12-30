extends SceneTree
var game:TeamTraining
var fails:=0
func check(cond:bool,msg:String)->void:
	print(("OK " if cond else "FAIL ")+msg)
	if not cond:fails+=1
func _initialize()->void:call_deferred("run")
func step(n:int)->void:
	for i in n:await physics_frame
func finger(id:int,pos:Vector2,pressed:bool,cancel:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	e.canceled=cancel
	root.push_input(e,true)
func press(idx:int,id:=1)->void:finger(id,game.pad.center(idx),true)
func lift(idx:int,id:=1)->void:finger(id,game.pad.center(idx),false)
func drag(id:int,to:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=to
	root.push_input(e,true)
func wait_gesture() -> void:
	# Short taps deliberately wait up to 240 ms for a possible second tap.
	for i in 22:
		if not game.pending.is_empty(): return
		await physics_frame
func run()->void:
	root.size=Vector2i(1560,720)
	root.content_scale_size=Vector2i(1560,720)
	await process_frame
	root.get_node("Career").friendly("C01","C02",0)
	game=load("res://team/Training.tscn").instantiate()
	root.add_child(game)
	await step(10)
	var pad:=game.pad
	print("Field ",game.view.size," Pad ",pad.size, " window ",root.size)
	check(pad.caption(0)=="Passe" and pad.caption(1)=="Tir","attacking controls")
	for dims in [Vector2i(1280,720),Vector2i(1560,720),Vector2i(720,1560),Vector2i(1024,768),Vector2i(2140,1080)]:
		root.size=dims
		await step(3)
		var fits:=true
		for i in 5:
			var r:float=pad.RADIUS[i]*pad.scale_pad
			fits=fits and Rect2(Vector2.ZERO,pad.size).encloses(Rect2(pad.center(i)-Vector2.ONE*r,Vector2.ONE*r*2))
			for j in i:
				fits=fits and (pad.center(j)-pad.center(i)).length()>=r+pad.RADIUS[j]*pad.scale_pad
		check(fits,"action controls fit "+str(dims))
	root.size=Vector2i(1560,720)
	await step(3)
	game.opposition_pressing=false
	var origin:=pad.anchor_stick()
	finger(0,origin,true)
	drag(0,origin+Vector2.RIGHT*76)
	press(4)
	await step(25)
	var p:=game.selected
	check(pad.held(4) and game.joystick.value.x>.9 and p.velocity.z< -5.3,"two fingers: joystick + sprint with ball "+str(p.velocity))
	var retained:=true
	var reach:=0.0
	for dir in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
		drag(0,origin+dir*76)
		for j in 35:
			await physics_frame
			reach=maxf(reach,game.flat(p.position-game.ball.position).length())
			if game.owner_player!=p:retained=false
	check(retained,"sprint, four sharp turns, distance "+str(reach))
	lift(4)
	finger(0,origin,false)
	await step(18)
	check(game.joystick.value==Vector2.ZERO and not pad.held(4) and game.owner_player==game.selected,"release brakes and retains possession")
	game.reset_match()
	await step(4)
	press(4)
	drag(1,pad.center(0))
	lift(0)
	await wait_gesture()
	check(game.pending.get("kind")=="Passe" and not pad.held(4),"slide sprint thumb onto pass")
	game.reset_match()
	await step(4)
	press(0,0)
	lift(0,0)
	await wait_gesture()
	check(game.pending.get("kind")=="Passe","first finger pass registered once")
	await step(13)
	check(game.receiver==game.selected and game.attack_phase() and pad.caption(0)=="Passe","no attack/defence flicker during pass")
	for k in 130:
		if game.receiver and game.ball.position.distance_to(game.receiver.position)<3.0:
			press(0)
			lift(0)
			break
		await physics_frame
	await step(22)
	check(game.passes[0]>0 and (game.receiver!=null or not game.pending.is_empty() or game.passes[0]>1),"buffered one-touch pass")
	game.reset_match()
	await step(5)
	press(1)
	await step(5)
	finger(1,pad.center(1),false,true)
	check(game.pending.is_empty(),"cancelled shot cannot fire")
	press(1)
	await step(6)
	lift(1)
	await wait_gesture()
	var weak:float=game.pending.get("speed",0.0)
	check(weak>0 and game.pending.kind=="Tir","tap shot")
	game.reset_match()
	await step(5)
	press(1)
	await step(31)
	lift(1)
	check(game.pending.get("speed",0.0)>weak+2,"charge increases power")
	game.reset_match()
	await step(3)
	press(1)
	game.players[19].position=game.ball.position+Vector3(0,-.11,-.5)
	game.owner_player=game.players[19]
	await step(2)
	check(not game.attack_phase(),"turnover still active on release")
	lift(1)
	check(game.duels.actor==null and game.pending.is_empty(),"release after turnover never triggers a tackle")
	game.kickoff(1)
	await step(3)
	check(pad.caption(0)=="Tacle\ndebout" and pad.caption(1)=="Tacle\nglissé" and pad.caption(2)=="Changer" and pad.caption(3)=="Presser","defending controls")
	var prev:=game.selected
	press(2)
	lift(2)
	check(game.selected!=prev and not game.selected.keeper,"switch outfield defender")
	press(3)
	await step(3)
	check(game.pressure,"press and hold")
	lift(3)
	check(not game.pressure,"released pressure")
	for i in 2:
		game.kickoff(1)
		await step(2)
		game.selected.position=Vector3(0,0,1.04 if i==0 else 2.25)
		var count:=game.interceptions[0]
		press(i)
		lift(i)
		check(game.duels.actor==game.selected and game.duels.sliding==(i==1),"correct tackle for button "+str(i))
		await step(25)
		check(game.owner_player==game.selected and game.interceptions[0]==count+1,"won at contact, once "+str(i))
	game.kickoff(1)
	await step(4)
	press(1)
	lift(1)
	await step(30)
	check(game.owner_player!=game.selected,"out-of-reach slide cannot steal")
	game.reset_match()
	await step(3)
	press(3)
	lift(3)
	await wait_gesture()
	check(game.pending.get("kind")=="Centre" and game.pending.get("lift",0)>3.0,"lofted cross")
	game.reset_match()
	await step(3)
	press(2)
	lift(2)
	await wait_gesture()
	check(game.pending.get("kind")=="Profondeur","through pass")
	press(4)
	game.open_camera_settings()
	await step(3)
	check(not pad.held(4) and game.paused and game.ball.freeze,"pause cancels held input")
	game.close_camera_settings()
	game.at_kickoff=false
	game.match_time=299.99
	await step(4)
	check(game.match_over and game.finish_button.visible,"end-of-match exit")
	game.queue_free()
	await process_frame
	check(root.content_scale_size==Vector2i(1560,720),"menu canvas restored")
	print("PLAYABILITY failures=",fails)
	quit(fails)
