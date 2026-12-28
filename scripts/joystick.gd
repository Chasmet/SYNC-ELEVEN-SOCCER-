extends Control
class_name LabJoystick

var value := Vector2.ZERO
var active := false
var finger := -1

func _ready() -> void:
	custom_minimum_size = Vector2(288,288)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var center := size*0.5
	var radius := minf(size.x,size.y)*0.43
	draw_circle(center,radius,Color("#1a392e"))
	draw_arc(center,radius,0,TAU,64,Color("#77956c"),2,true)
	draw_circle(center,radius*0.73,Color("#142c24"))
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_circle(center+d*radius*0.84,3.0,Color("#a5b88a"))
	draw_circle(center+value*radius*0.72,radius*0.36,Color("#79b477"))
	draw_circle(center+value*radius*0.72,radius*0.25,Color("#b4d99b"))

func update_value(p: Vector2) -> void:
	value = ((p-size*0.5)/(minf(size.x,size.y)*0.34)).limit_length(1.0)
	queue_redraw()

func finish() -> void:
	active = false
	finger = -1
	value = Vector2.ZERO
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not active:
			finger = event.index
			active = true
			update_value(event.position)
			accept_event()
		elif not event.pressed and event.index == finger:
			finish()
			accept_event()
	elif event is InputEventScreenDrag and event.index == finger:
		update_value(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and finger == -1:
		if event.pressed:
			active = true
			update_value(event.position)
		else:
			finish()
		accept_event()
	elif event is InputEventMouseMotion and active and finger == -1:
		update_value(event.position)
		accept_event()
