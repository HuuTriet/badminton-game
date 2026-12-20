class_name TouchJoystick
extends Control

var value: Vector2 = Vector2.ZERO
var is_pressed: bool = false
var _touch_id: int = -1
var _max_r: float = 64.0
var _used_touch: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _input(event: InputEvent) -> void:
	if not is_pressed:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if not ev.pressed and ev.index == _touch_id:
			_reset()
	elif event is InputEventScreenDrag:
		var dg := event as InputEventScreenDrag
		if dg.index == _touch_id:
			var local_p := get_global_transform_with_canvas().affine_inverse() * dg.position
			_update_knob(local_p)
	elif not _used_touch and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_reset()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_used_touch = true
		var ev := event as InputEventScreenTouch
		if ev.pressed and _touch_id == -1:
			_touch_id = ev.index
			is_pressed = true
			_update_knob(ev.position)
			accept_event()
		elif not ev.pressed and ev.index == _touch_id:
			_reset()
			accept_event()
	elif event is InputEventScreenDrag:
		var dg := event as InputEventScreenDrag
		if dg.index == _touch_id:
			_update_knob(dg.position)
			accept_event()
	elif not _used_touch and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				is_pressed = true
				_update_knob(mb.position)
			else:
				_reset()
			accept_event()
	elif not _used_touch and event is InputEventMouseMotion and is_pressed:
		_update_knob((event as InputEventMouseMotion).position)
		accept_event()


func _update_knob(pos: Vector2) -> void:
	var delta := pos - size * 0.5
	if delta.length() > _max_r:
		delta = delta.normalized() * _max_r
	value = delta / _max_r
	queue_redraw()


func _reset() -> void:
	_touch_id = -1
	is_pressed = false
	value = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, _max_r + 3.0, Color(0.06, 0.08, 0.12, 0.65))
	draw_circle(c, _max_r, Color(0.14, 0.20, 0.28, 0.42))
	var knob := c + value * _max_r
	draw_circle(knob, 27.0, Color(0.06, 0.08, 0.12, 0.90))
	draw_circle(knob, 24.0, Color(0.20, 0.88, 0.98, 0.92))
