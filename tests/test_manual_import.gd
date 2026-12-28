extends SceneTree
func _initialize() -> void:
	call_deferred("run_test")
func run_test() -> void:
	var lab = load("res://Main.tscn").instantiate()
	root.add_child(lab)
	await process_frame
	var external := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ProjectSettings.globalize_path("res://team/players/CHK-Nohan-Sorel-Kit-V1.1.glb")
	lab.on_manual_file(external)
	await process_frame
	var cfg := ConfigFile.new()
	var result := cfg.load("user://football_lab.cfg")
	var path: String = cfg.get_value("models","last","")
	if result != OK or path.is_empty() or not FileAccess.file_exists(path) or not lab.player.model:
		push_error("Manual GLB persistence failed")
		quit(1)
		return
	print("MANUAL_IMPORT_OK ",path, " clips=",lab.player.animation_names().size())
	var h1 := FileAccess.get_sha256(external)
	var h2 := FileAccess.get_sha256(path)
	if h1 != h2:
		push_error("Imported GLB bytes differ")
		quit(1)
		return
	print("SAVED_GLB_BYTES_MATCH")
	lab.queue_free()
	await process_frame
	var lab2 = load("res://Main.tscn").instantiate()
	root.add_child(lab2)
	await process_frame
	if lab2.models_dropdown.selected < 1:
		push_error("Autorestore failed")
		quit(1)
		return
	print("GLB_RESTORED_ON_RESTART")
	lab2.select_saved_model(0)
	if lab2.player.animation_names().size() != 37:
		push_error("Default avatar restore failed")
		quit(1)
		return
	print("DEFAULT_AVATAR_RESTORED")
	DirAccess.remove_absolute(path)
	quit()
