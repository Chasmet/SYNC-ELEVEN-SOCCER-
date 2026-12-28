extends SceneTree
var failures:=0
func _initialize()->void:
	call_deferred("run_test")
func check(ok:bool,msg:String)->void:
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok: failures+=1
func run_test()->void:
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	for dims in [Vector2i(720,1560),Vector2i(720,1440),Vector2i(720,1280)]:
		root.content_scale_size=dims
		var lab=load("res://Main.tscn").instantiate()
		root.add_child(lab)
		await process_frame
		await process_frame
		var play:Rect2=lab.viewport.get_parent().get_global_rect()
		var joy:Rect2=lab.joystick.get_global_rect()
		var sprint:Rect2=lab.sprint_button.get_global_rect()
		check(play.size.y>=dims.y*0.50 and play.end.y<joy.position.y,"portrait gameplay "+str(dims))
		check(joy.end.y<=dims.y+1 and sprint.end.x<=dims.x+1,"controls fit "+str(dims))
		lab.toggle_menu()
		await process_frame
		await process_frame
		var menu:Rect2=lab.menu_panel.get_global_rect()
		check(menu.position.x>=0 and menu.position.y>=0 and menu.end.x<=dims.x and menu.end.y<=dims.y,"settings panel fits "+str(dims)+" "+str(menu))
		lab.queue_free()
		await process_frame
	print("FAILED TESTS: ",failures)
	quit(failures)
