extends SceneTree

var failures := 0
func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:
		failures += 1

func frames(n:int) -> void:
	for i in range(n):
		await physics_frame

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var lab = load("res://Main.tscn").instantiate()
	root.add_child(lab)
	await frames(20)
	var p: LabPlayer = lab.player
	var b: LabFootball = lab.ball
	check(p.animation_names().size() == 37,"37 imported animation clips")
	check(p.is_on_floor(),"player grounded")
	check(is_equal_approx(b.mass,0.43) and b.continuous_cd,"ball independent rigid body, 0.43 kg, CCD")
	check(b.position.distance_to(p.position) > 0.40 and b.get_parent() == lab.world,"separate ball and player")
	# Test actual synchronized shot, starting close to ball.
	lab.place_ball()
	await frames(4)
	var start_z := b.position.z
	p.queue_action("Tir_Droit",20.0,2.0,2.0,"Test tir")
	await frames(25)
	check(absf(b.linear_velocity.z) < 1.0,"no impulse before animation contact")
	await frames(40)
	check(b.linear_velocity.z < -12.0 and b.position.z < start_z-0.8,"animation contact generates actual physical shot")
	check(b.last_contact_position.distance_to(Vector3(-1.47,0.11,start_z)) < 0.24,"shot triggered at a boot contact")
	lab.reset_all()
	await frames(8)
	b.reset_to(p.position+Vector3(0,0.12,-4))
	await frames(5)
	var distant := b.position
	p.queue_action("Tir_Droit",20,2,2,"Distant kick")
	await frames(75)
	check(b.position.distance_to(distant) < 0.04,"distant shot cannot move ball")
	# Ball rolls down the pitch, net should contain it, goal registers.
	lab.reset_all()
	await frames(4)
	b.reset_to(Vector3(0,0.14,-42))
	await frames(4)
	b.launch(Vector3(0,0,-1),17.0,0.1,0,"Test but")
	await frames(100)
	check(lab.goal_count >= 1,"goal detected when ball crosses line")
	check(b.position.z > -55.1,"net stops ball")
	# Drop and verify gravity and bounce independently of the player.
	b.reset_to(Vector3(3,3,-20))
	await frames(4)
	await frames(20)
	check(b.position.y < 3.0 and b.linear_velocity.y < -1.0,"gravity accelerates falling ball")
	var bounced := false
	for i in range(100):
		await physics_frame
		if b.linear_velocity.y > 0.4 and b.position.y > 0.15:
			bounced = true
	check(bounced,"ball bounces with ground collisions")
	# Movement via virtual joystick input
	lab.reset_all()
	await frames(5)
	b.reset_to(p.position+Vector3(0,0.12,-6))
	await frames(4)
	var before := p.position
	lab.joystick.value = Vector2(-1,0)
	await frames(40)
	lab.joystick.value = Vector2.ZERO
	check(p.position.x < before.x-1.0,"virtual joystick changes player position")
	# Import from runtime GLTF document, not editor only
	check(lab.import_glb(ProjectSettings.globalize_path("res://team/players/CHK-Nohan-Sorel-Kit-V1.1.glb")),"runtime GLB import succeeds")
	check(p.animation_names().size() == 37,"runtime import preserves 37 animations")
	p.preview("Centre_Gauche")
	await frames(10)
	check(p.current_clip == "Centre_Gauche" and p.anim.is_playing(),"selected animation preview actually plays")
	print("FAILED TESTS: ",failures)
	quit(failures)
