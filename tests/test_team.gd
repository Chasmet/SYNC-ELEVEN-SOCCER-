extends SceneTree

var game: TeamTraining
var failures:=0
func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ")+msg)
	if not cond: failures+=1

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func run() -> void:
	game=load("res://team/Training.tscn").instantiate()
	root.add_child(game)
	await frames(9)
	check(game.players.size()==12,"12 players loaded")
	var names: Array[String]=[]
	for p in game.players:
		check(p.animation!=null,"animated model "+str(p.data.name))
		names.append(str(p.data.name))
	check(names.size()==12 and game.players[0].team==0 and game.players[11].team==1,"two teams")
	check(game.owner_player==game.selected,"starting control")
	var player:=game.selected
	game.user_pass()
	await frames(20)
	check(game.ball.last_hit_kind=="Passe" and game.ball.last_hit_speed>5,"user pass launches physical ball")
	check(game.selected!=player,"pass switches selected player")
	await frames(160)
	print("INFO after pass owner=", game.owner_player.data.name if game.owner_player else "free", " passes=",game.passes," interceptions=",game.interceptions," ball=",game.ball.position)
	check(game.passes[0]+game.interceptions[1]>0,"pass resolved by reception or interception")
	game.reset_match()
	await frames(5)
	var passer:=game.selected
	var intended:=game.players[5]
	intended.position=Vector3(0,0,-6)
	for enemy in game.players:
		if enemy.team==1: enemy.position.x+=20
	game.opposition_pressing=false
	check(game.queue_kick(passer,intended.position,8.5,0.10,"Passe",intended),"unblocked pass queued")
	await frames(110)
	print("INFO clean pass stats=", game.passes," ball=", game.ball.position)
	check(game.passes[0]>0,"completed pass counted")
	game.reset_match()
	game.opposition_pressing=true
	await frames(5)
	game.user_shoot()
	await frames(20)
	check(game.ball.last_hit_kind=="Tir","shot launches physical ball")
	game.ball.reset_to(Vector3(0,0.12,-53.0))
	await frames(5)
	check(game.score[0]==1,"goal register")
	await frames(110)
	check(game.owner_player!=null and game.owner_player.team==1,"opponent kickoff")
	game.reset_match()
	await frames(300)
	check(game.players.size()==12,"stable simulation")
	print("TEAM TEST: ",failures," failures")
	quit(1 if failures else 0)
