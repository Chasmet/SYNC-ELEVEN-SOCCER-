extends Button
var touch_id := -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.index == 0:
			return
		if event.pressed and touch_id == -1:
			touch_id = event.index
			button_down.emit()
			accept_event()
		elif not event.pressed and event.index == touch_id:
			touch_id = -1
			button_up.emit()
			if Rect2(Vector2.ZERO,size).has_point(event.position):
				if toggle_mode:
					button_pressed = not button_pressed
				pressed.emit()
			accept_event()
	elif event is InputEventScreenDrag and event.index == touch_id:
		accept_event()
