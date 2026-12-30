extends SceneTree
var g: TeamTraining
var checks := 0
var fails := 0
func check(ok: bool, label_: String) -> void:
	checks += 1
	if not ok: fails += 1
	print(("OK " if ok else "FAIL ") + label_)
func _initialize() -> void: call_deferred("run")
func step(n: int) -> void:
	for i in n: await physics_frame
func set_up() -> void:
	g.pad.reset_inputs()
	g.pending.clear()
	g.clear_buffer()
	g.paused = false
	g.restart_timer = 0.0
	g.foul_pause = 0.0
	g.replay_active = false
	g.match_over = false
	g.at_kickoff = false
	g.set_selected(g.players[8])
	g.owner_player = g.selected
	g.receiver = null
	g.keeper_holding = null
	g.selected.cooldown = 0.0
	g.selected.action_remaining = 0.0
	g.selected.position = Vector3(15, 0, -30)
	g.selected.brain.energy = 1.0
	g.ball.freeze = false
	g.ball.position = g.selected.position + Vector3(0, .12, -.45)
	g.ball.linear_velocity = Vector3.ZERO
	g.ball.angular_velocity = Vector3.ZERO
	g.players[7].position = Vector3(-5, 0, -43)
	g.players[9].position = Vector3(4, 0, -42)
	g.players[10].position = Vector3(11, 0, -36)
	g.pad.previous_attack = true
func tap(index:int, duration:=0.055) -> void:
	g.pad.down(1, g.pad.center(index))
	g.pad.advance_gestures(duration)
	g.pad.up(1)
func double(index:int) -> void:
	tap(index)
	g.pad.advance_gestures(0.10)
	tap(index)
func variant(index: int, typ: String, kind: String) -> bool:
	return not g.pending.is_empty() and g.pending.get("variant") == typ and g.pending.get("kind") == kind
func run() -> void:
	root.size = Vector2i(1560,720)
	root.get_node("Career").friendly("C01","C02",1)
	g = load("res://team/Training.tscn").instantiate()
	root.add_child(g)
	await step(20)
	g.set_physics_process(false)
	g.set_process(false)
	g.camera_director.auto_replay = false
	set_up()
	tap(1)
	check(g.pending.is_empty(),"first shot tap waits for possible double")
	g.pad.advance_gestures(.25)
	check(variant(1,"simple","Tir"),"single tap is normal shot")
	var normal_speed:float = g.pending.get("speed",0.0)
	set_up()
	double(1)
	check(variant(1,"double","Tir") and g.pending.lift <= .05,"double shot is a low strike")
	var low_speed:float = g.pending.get("speed",0.0)
	g.handle_kick(.20)
	await step(1)
	check(g.ball.last_hit_kind == "Tir" and g.ball.last_hit_speed > 17.0,"low strike launches actual ball and counts as shot")
	check(absf(g.ball.linear_velocity.y) < .6,"low strike vertical motion near ground")
	set_up()
	tap(1,.70)
	check(variant(1,"long","Tir") and g.pending.speed > normal_speed + 3.0,"held shot has higher power")
	print("Shot speeds normal=",normal_speed," low=",low_speed," charged=",g.pending.get("speed",0.0))
	set_up()
	tap(3)
	g.pad.advance_gestures(.25)
	check(variant(3,"simple","Centre") and g.pending.lift > 3.0,"single cross uses aerial delivery")
	set_up()
	double(3)
	check(variant(3,"double","Centre") and g.pending.lift < .15 and g.pending.rec != null,"double cross is low and targeted")
	set_up()
	tap(3,.45)
	check(variant(3,"long","Centre") and g.pending.lift > 4.0,"held cross seeks far post")
	set_up()
	tap(0)
	g.pad.advance_gestures(.25)
	check(variant(0,"simple","Passe"),"single pass preserved")
	var pass_speed:float = g.pending.get("speed",0.0)
	set_up()
	double(0)
	check(variant(0,"double","Passe"),"double pass queues a one-two")
	var runner: TrainingPlayer = g.selected
	g.handle_kick(.20)
	check(g.combination_runner == runner and g.combination_time > 2.0,"passer starts a run after the pass")
	set_up()
	tap(0,.45)
	check(variant(0,"long","Passe") and g.pending.speed > pass_speed,"held pass is driven")
	set_up()
	double(2)
	check(variant(2,"double","Profondeur") and g.pending.lift >= 4.0,"double through pass is lofted")
	set_up()
	tap(2,.5)
	check(variant(2,"long","Profondeur"),"held through pass is driven")
	set_up()
	g.pad.down(1,g.pad.center(4))
	check(g.pad.sprinting() and not g.pad.boosted(),"first sprint is normal hold")
	g.pad.advance_gestures(.05)
	g.pad.up(1)
	g.pad.advance_gestures(.08)
	g.pad.down(1,g.pad.center(4))
	check(g.pad.boosted() and g.pad.burst_remaining > 1,"second sprint starts timed turbo")
	g.pad.up(1)
	check(g.pad.sprinting(),"turbo survives second release")
	g.pad.advance_gestures(1.40)
	check(not g.pad.boosted(),"turbo expires automatically")
	double(4)
	check(not g.pad.boosted(),"cooldown blocks turbo spam")
	set_up()
	tap(1)
	g.owner_player = g.players[12]
	g.pad.advance_gestures(.3)
	check(g.pending.is_empty() and g.pad.tap_pending.is_empty(),"possession loss clears delayed shot")
	set_up()
	tap(1)
	g.paused = true
	g.pad.advance_gestures(.3)
	check(g.pending.is_empty() and g.pad.tap_pending.is_empty(),"pause clears delayed action")
	set_up()
	g.pad.down(1,g.pad.center(1))
	g.pad.advance_gestures(.1)
	g.pad.up(1,true)
	g.pad.advance_gestures(.3)
	check(g.pending.is_empty(),"cancelled touch never shoots")
	set_up()
	g.owner_player = null
	g.receiver = g.selected
	g.last_kicker = g.players[7]
	g.flight_seconds = .1
	g.request_attack(1,.23,"double")
	check(g.buffer_action == 1 and g.buffer_variant == "double","queued reception stores gesture variant")
	g.owner_player = g.selected
	g.receiver = null
	var cached:=g.buffer_variant
	g.clear_buffer()
	g.request_attack(1,.23,cached)
	check(variant(1,"double","Tir"),"buffered kickoff retains low shot variant")
	print("GESTURES 0.19: ",checks," checks, ",fails," failures")
	g.queue_free()
	await process_frame
	quit(fails)
