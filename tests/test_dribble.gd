extends SceneTree
# Regression: assisted possession must survive movement without an opponent.
var failures := 0

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func frames(n: int) -> void:
	for i in range(n): await physics_frame

func gap(player: Node3D, ball: LabFootball) -> float:
	var d := player.global_position-ball.global_position
	return Vector2(d.x,d.z).length()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var lab = load("res://Individual.tscn").instantiate()
	root.add_child(lab)
	await frames(24)
	var p: LabPlayer = lab.player
	var b: LabFootball = lab.ball
	check(p.possession,"individual initial possession")
	var max_gap := 0.0
	var movement_start := p.position
	for direction in [Vector2(0,-1),Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(1,0),Vector2(0,-1)]:
		lab.joystick.value = direction
		for i in range(75):
			await physics_frame
			max_gap = maxf(max_gap,gap(p,b))
		check(p.possession,"individual keeps possession after turn "+str(direction))
	print("Individual normal maximum gap ",max_gap)
	check(max_gap < 1.25,"individual ball remains within reach")
	check(p.position.distance_to(movement_start)>1.0,"individual player actually moves")
	lab.sprint_button.button_pressed=true
	for i in range(100):
		await physics_frame
		max_gap=maxf(max_gap,gap(p,b))
	check(p.possession and max_gap<1.35,"individual sprint max gap "+str(max_gap))
	lab.joystick.value=Vector2.ZERO
	lab.sprint_button.button_pressed=false
	await frames(90)
	check(gap(p,b)<0.85 and b.linear_velocity.length()<0.35,"individual stop controls ball")
	# The authored strike must still release after the ball is settled.
	lab.place_ball()
	await frames(5)
	p.queue_action("Tir_Droit",20.0,2.0,0.0,"Regression shot",p.direction)
	var shot_released := false
	for i in range(100):
		await physics_frame
		if b.last_hit_kind=="Regression shot" and not p.possession and b.linear_velocity.length()>9.0:
			shot_released=true
	check(shot_released,"individual animated shot releases ball")
	lab.dribble_button.button_pressed=false
	await frames(5)
	check(not p.possession and not b.controlled,"individual manual physics is independent")
	lab.queue_free()
	await frames(3)

	var game: TeamTraining = load("res://team/Training.tscn").instantiate()
	root.add_child(game)
	await frames(20)
	# Isolate dribbling from defenders; do not disable ball/body physics.
	game.opposition_pressing=false
	for other in game.players:
		if other != game.selected:
			other.position.x=30.0 if other.team==1 else -30.0
			other.home=other.position
	var selected := game.selected
	check(game.owner_player==selected,"collective initial possession")
	max_gap=0.0
	for direction in [Vector2(0,-1),Vector2(1,0),Vector2(0,1),Vector2(-1,0),Vector2(1,0),Vector2(0,-1)]:
		game.joystick.value=direction
		for i in range(75):
			await physics_frame
			max_gap=maxf(max_gap,gap(selected,game.ball))
		check(game.owner_player==selected,"collective keeps possession after turn "+str(direction))
	print("Collective normal maximum gap ",max_gap)
	check(max_gap<1.25,"collective ball stays within reach")
	game.sprint.button_pressed=true
	for i in range(100):
		await physics_frame
		max_gap=maxf(max_gap,gap(selected,game.ball))
	check(game.owner_player==selected and max_gap<1.35,"collective sprint max gap "+str(max_gap))
	game.joystick.value=Vector2.ZERO
	game.sprint.button_pressed=false
	await frames(70)
	check(game.owner_player==selected and gap(selected,game.ball)<0.85 and game.ball.linear_velocity.length()<0.35,"collective stop controls ball")
	game.user_shoot()
	await frames(18)
	check(game.ball.last_hit_kind=="Tir" and game.owner_player!=selected and game.ball.linear_velocity.length()>8,"shot releases ball")
	check(game.ball.get_parent()==game.world,"ball remains independent")
	print("DRIBBLE REGRESSION: ",failures," failures")
	quit(1 if failures else 0)
