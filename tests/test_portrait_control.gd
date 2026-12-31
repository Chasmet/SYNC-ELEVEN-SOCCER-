extends SceneTree
var failures := 0

func frames(n:int) -> void:
	for i in range(n):
		await physics_frame

func check(ok:bool, message:String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	failures += 0 if ok else 1

func distance(p: LabPlayer,b: LabFootball) -> float:
	return Vector2(p.position.x-b.position.x,p.position.z-b.position.z).length()

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(720,1560)
	var lab = load("res://Individual.tscn").instantiate()
	root.add_child(lab)
	await frames(25)
	var p:LabPlayer = lab.player
	var b:LabFootball = lab.ball
	check(lab.size.y > lab.size.x,"portrait logical canvas")
	print("Logical canvas ",lab.size," // game viewport ",lab.viewport.size, " joystick ",lab.joystick.size)
	check(lab.viewport.size.y > lab.size.y*0.52,"game viewport takes most of portrait screen")
	var jr:Rect2=lab.joystick.get_global_rect()
	check(jr.position.y >= lab.viewport.size.y and jr.end.y <= lab.size.y and jr.end.x <= lab.size.x,"joystick entirely below game, within screen")
	check(p.possession,"nearby ball is within playing reach")
	var max_dist := 0.0
	for dir in [Vector2(0,-1),Vector2(-1,0),Vector2(0,1),Vector2(1,0),Vector2(0,-1)]:
		lab.joystick.value = dir
		for i in range(85):
			await physics_frame
			max_dist = maxf(max_dist,distance(p,b))
	print("Max dribble distance on four turns: ",max_dist)
	check(b.touch_count >= 4,"dribble uses bounded control impulses")
	check(p.possession and max_dist < 1.65,"assisted control survives four sharp changes of direction")
	lab.sprint_button.button_pressed = true
	await frames(100)
	check(p.possession and distance(p,b)<1.65,"sprint dribble stays within reach")
	lab.sprint_button.button_pressed = false
	lab.joystick.value = Vector2.ZERO
	await frames(50)
	check(distance(p,b)<1.45 and b.linear_velocity.length()<2.0,"stopping traps ball near the feet")
	lab.place_ball()
	await frames(5)
	p.queue_action("Tir_Droit",20,2,0,"Test tir",p.direction)
	var launched := false
	for i in range(90):
		await physics_frame
		if b.last_hit_kind == "Test tir" and not p.possession and b.linear_velocity.length() > 9.0:
			launched = true
	check(launched,"shot releases independent ball before any goal/net collision")
	# Place the ball five metres away and verify recovery is actual locomotion.
	lab.reset_all()
	await frames(10)
	b.reset_to(p.position+Vector3(4,0.14,-3))
	await frames(8)
	var before := p.position
	p.request_recovery()
	await frames(160)
	check(p.position.distance_to(before)>2 and p.possession and not p.auto_chase,"recover button runs toward ball and controls it")
	lab.dribble_button.button_pressed = false
	await frames(10)
	check(not p.possession and not b.controlled,"physics-only mode disables assistance")
	check(b.get_parent()==lab.world,"ball is still independent in the scene")
	check(lab.updater.valid_manifest({"package":"com.sync30.footballlab","version_code":5,"sha256":"a".repeat(64),"apk_url":"https://example.com/update.apk"}),"updater accepts valid future HTTPS manifest")
	check(not lab.updater.valid_manifest({"package":"com.sync30.footballlab","version_code":2,"sha256":"a".repeat(64),"apk_url":"https://example.com/update.apk"}),"updater rejects rollback")
	check(not lab.updater.valid_manifest({"package":"foreign.app","version_code":5,"sha256":"a".repeat(64),"apk_url":"https://example.com/update.apk"}),"updater rejects foreign package")
	print("FAILED TESTS: ",failures)
	quit(failures)

