extends Control

signal pause_requested

var move_vector: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var run_pressed: bool = false
var jump_requested: bool = false
var interact_requested: bool = false
var down_pressed: bool = false
var joystick_touch: int = -1
var joystick_origin: Vector2 = Vector2.ZERO
var camera_touches: Dictionary = {}
var button_touches: Dictionary = {}
var joystick_radius: float = 76.0
var _viewport_size: Vector2 = Vector2(1280, 720)
var status_message: String = ""
var status_time: float = 0.0
var interaction_hint: String = ""
var paused: bool = false
var ending: bool = false
var ending_title: String = "THE STILL HOUR"
var ending_detail: String = "The hour remains 9:00 PM."
var zone_title: String = "AWAKENING POOL"
var memory_count: int = 0
var intro_fade_left: float = 2.55
var intro_fade_total: float = 2.55

func _ready() -> void:
	name = "MobileControls"
	add_to_group("mobile_controls")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_viewport_size = get_viewport_rect().size
	queue_redraw()

func _process(delta: float) -> void:
	if intro_fade_left > 0.0:
		intro_fade_left = maxf(0.0, intro_fade_left - delta)
		queue_redraw()
	if status_time > 0.0:
		status_time = maxf(0.0, status_time - delta)
		if status_time == 0.0:
			status_message = ""
			queue_redraw()
	var current_size := get_viewport_rect().size
	if current_size != _viewport_size:
		_viewport_size = current_size
		queue_redraw()

func get_move_vector() -> Vector2:
	return move_vector

func take_look_delta() -> Vector2:
	var result := look_delta
	look_delta = Vector2.ZERO
	return result

func consume_action(action_name: String) -> bool:
	if action_name == "jump" and jump_requested:
		jump_requested = false
		return true
	if action_name == "interact" and interact_requested:
		interact_requested = false
		return true
	return false

func is_run_pressed() -> bool:
	return run_pressed

func is_down_pressed() -> bool:
	return down_pressed

func _input(event: InputEvent) -> void:
	var size := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_touch_start(touch.index, touch.position, size)
		else:
			_handle_touch_end(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_touch_drag(drag.index, drag.position, drag.relative, size)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look_delta += (event as InputEventMouseMotion).relative

func _handle_touch_start(index: int, position: Vector2, size: Vector2) -> void:
	if ending:
		return
	if paused:
		if position.distance_to(Vector2(size.x * 0.5, size.y * 0.56)) < minf(size.x, size.y) * 0.24:
			pause_requested.emit()
		return
	if position.x < size.x * 0.40 and position.y > size.y * 0.48 and joystick_touch == -1:
		joystick_touch = index
		joystick_origin = position
		move_vector = Vector2.ZERO
		queue_redraw()
		return
	if position.y < 94.0 and position.x > size.x - 105.0:
		pause_requested.emit()
		return
	var jump_center := Vector2(size.x - 105.0, size.y - 112.0)
	var interact_center := Vector2(size.x - 235.0, size.y - 112.0)
	var run_center := Vector2(size.x - 110.0, size.y - 245.0)
	var down_center := Vector2(size.x - 235.0, size.y - 245.0)
	if position.distance_to(jump_center) < 66.0:
		jump_requested = true
		button_touches[index] = "jump"
	elif position.distance_to(interact_center) < 66.0:
		interact_requested = true
		button_touches[index] = "interact"
	elif position.distance_to(run_center) < 66.0:
		run_pressed = true
		button_touches[index] = "run"
	elif position.distance_to(down_center) < 66.0:
		down_pressed = true
		button_touches[index] = "down"
	else:
		camera_touches[index] = true

func _handle_touch_drag(index: int, position: Vector2, relative: Vector2, size: Vector2) -> void:
	if index == joystick_touch:
		var offset := position - joystick_origin
		move_vector = (offset / joystick_radius).limit_length(1.0)
		queue_redraw()
	elif camera_touches.has(index):
		look_delta += relative

func _handle_touch_end(index: int) -> void:
	if index == joystick_touch:
		joystick_touch = -1
		move_vector = Vector2.ZERO
		queue_redraw()
	camera_touches.erase(index)
	if button_touches.has(index):
		if button_touches[index] == "run":
			run_pressed = false
		elif button_touches[index] == "down":
			down_pressed = false
		button_touches.erase(index)

func _draw() -> void:
	var size := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var joystick_center := joystick_origin if joystick_touch != -1 else Vector2(128.0, size.y - 132.0)
	draw_circle(joystick_center, 72.0, Color(0.72, 0.86, 0.88, 0.11))
	draw_arc(joystick_center, 72.0, 0.0, TAU, 48, Color(0.82, 0.92, 0.94, 0.30), 2.0)
	var knob := joystick_center + move_vector * 42.0
	draw_circle(knob, 30.0, Color(0.78, 0.91, 0.92, 0.28))
	draw_string(font, joystick_center + Vector2(-23, 104), "MOVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.87, 0.94, 0.95, 0.55))
	_draw_button(Vector2(size.x - 105.0, size.y - 112.0), "JUMP", Color(0.58, 0.82, 0.84, 0.24), 52.0)
	_draw_button(Vector2(size.x - 235.0, size.y - 112.0), "USE", Color(0.74, 0.78, 0.73, 0.22), 52.0)
	_draw_button(Vector2(size.x - 110.0, size.y - 245.0), "RUN", Color(0.72, 0.79, 0.82, 0.18), 46.0)
	_draw_button(Vector2(size.x - 235.0, size.y - 245.0), "DIVE", Color(0.46, 0.70, 0.80, 0.18), 46.0)
	draw_circle(Vector2(size.x - 42.0, 42.0), 24.0, Color(0.8, 0.9, 0.9, 0.16))
	draw_string(font, Vector2(size.x - 50.0, 48.0), "Ⅱ", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.92, 0.96, 0.96, 0.85))
	draw_string(font, Vector2(34.0, 45.0), "THE STILL HOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.93, 0.91, 0.78))
	draw_string(font, Vector2(34.0, 72.0), "9:00 PM", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.54, 0.72, 0.72, 0.75))
	draw_string(font, Vector2(34.0, 94.0), zone_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.70, 0.81, 0.79, 0.72))
	draw_string(font, Vector2(34.0, 113.0), "MEMORIES  %d / 6" % memory_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.76, 0.74, 0.62))
	if interaction_hint != "":
		var hint_width := font.get_string_size(interaction_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, Vector2(size.x * 0.5 - hint_width * 0.5, size.y * 0.74), interaction_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.96, 0.93, 0.95))
	if status_message != "":
		var lines := status_message.split("\n")
		var y := size.y * 0.19
		for line in lines:
			var line_width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(font, Vector2(size.x * 0.5 - line_width * 0.5, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.86, 0.94, 0.92, 0.9))
			y += 27.0
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.005, 0.012, 0.018, 0.78), true)
		draw_string(font, Vector2(size.x * 0.5 - 75.0, size.y * 0.43), "PAUSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.91, 0.96, 0.94))
		draw_string(font, Vector2(size.x * 0.5 - 118.0, size.y * 0.56), "TAP HERE TO CONTINUE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.72, 0.86, 0.84))
	if ending:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.012, 0.018, 0.72), true)
		var title_width := font.get_string_size(ending_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		draw_string(font, Vector2(size.x * 0.5 - title_width * 0.5, size.y * 0.42), ending_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(0.9, 0.96, 0.93))
		var detail_width := font.get_string_size(ending_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(size.x * 0.5 - detail_width * 0.5, size.y * 0.50), ending_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.72, 0.86, 0.84))
	if intro_fade_left > 0.0:
		var fade_alpha := intro_fade_left / intro_fade_total
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.008, 0.012, fade_alpha), true)

func _draw_button(center: Vector2, text: String, color: Color, radius: float) -> void:
	draw_circle(center, radius, color)
	draw_arc(center, radius, 0.0, TAU, 36, Color(0.86, 0.94, 0.95, 0.34), 2.0)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, center + Vector2(-width * 0.5, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.94, 0.98, 0.98, 0.88))


func set_status(message: String, duration: float = 3.0) -> void:
	status_message = message
	status_time = duration
	queue_redraw()

func set_hint(message: String) -> void:
	if interaction_hint != message:
		interaction_hint = message
		queue_redraw()

func set_paused(value: bool) -> void:
	paused = value
	queue_redraw()

func set_zone_title(value: String, found_memories: int) -> void:
	zone_title = value
	memory_count = clampi(found_memories, 0, 6)
	queue_redraw()

func show_ending(title: String = "THE STILL HOUR", detail: String = "The hour remains 9:00 PM.") -> void:
	ending = true
	ending_title = title
	ending_detail = detail
	queue_redraw()
