extends Area2D
## ColorTube — Tube for Color Sort mode. Accepts balls of matching color.
class_name ColorTube

@onready var front_sprite: Sprite2D        = $FrontSprite
@onready var back_sprite:  Sprite2D        = $BackSprite
@onready var collision:    CollisionShape2D = $CollisionShape2D

var balls:        Array = []
var max_capacity: int   = 4
var ball_spacing: float = 215.0
var bottom_offset: float = 285.0
var hover_offset:  float = 450.0
var ball_scale:    Vector2 = Vector2(0.80, 0.80)

func setup_capacity(cap: int) -> void:
	max_capacity = cap
	if cap > 4:
		ball_spacing = 215.0
		ball_scale = Vector2(0.80, 0.80)
		bottom_offset = 500.0
	else:
		ball_spacing = 215.0
		ball_scale = Vector2(0.80, 0.80)
		bottom_offset = 285.0
	if is_node_ready():
		_apply_tube_height()

var is_selected:         bool  = false
var is_paint_filled:     bool  = false
var paint_color:         Color = Color.WHITE
var paint_alpha:         float = 1.0
var _vanish_tween:       Tween
var _pulse_tween:        Tween
var _resting_scale:      Vector2 = Vector2.ONE
var _front_rest_scale:   Vector2 = Vector2.ONE
var _back_rest_scale:    Vector2 = Vector2.ONE
var _last_press_msec: int = -1000

const SPRITE_SCALE := Vector2(1.0, 1.0)

func _ready() -> void:
	_apply_tube_height()
	_front_rest_scale = front_sprite.scale
	_back_rest_scale = back_sprite.scale
	input_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(func(): _hover(true))
	mouse_exited.connect(func():  _hover(false))

func _apply_tube_height() -> void:
	var height_scale := 1.5 if max_capacity > 4 else 1.0
	front_sprite.scale.x = 1.12
	front_sprite.scale.y = height_scale
	back_sprite.scale.x = 1.12
	back_sprite.scale.y = height_scale
	collision.scale.x = 1.12
	collision.scale.y = height_scale

func _on_input_event(_v, event: InputEvent, _s) -> void:
	if is_paint_filled:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var now := Time.get_ticks_msec()
		if now - _last_press_msec < 90:
			return
		_last_press_msec = now
		print("[ColorTube] _on_input_event: Tapped tube ", name)
		SignalHub.tube_tapped.emit(self)

func _hover(on: bool) -> void:
	if is_paint_filled:
		return
	var col: Color = Color(0.85, 0.95, 1.0, 1.0) if on else Color.WHITE
	var tween := create_tween()
	tween.tween_property(front_sprite, "self_modulate", col, 0.12)

# ─── Stack helpers ────────────────────────────────────────────────────────────
func get_ball_stack_position(index: int) -> Vector2:
	return Vector2(0, bottom_offset - index * ball_spacing)

func get_hover_position() -> Vector2:
	return Vector2(0, -hover_offset)

func is_full()  -> bool: return balls.size() >= max_capacity
func is_empty() -> bool: return balls.size() == 0

func get_top_ball() -> Node:
	return balls[-1] if not is_empty() else null

func can_accept(ball: Node) -> bool:
	if is_full():   return false
	if is_empty():  return true
	var tb = get_top_ball() as BallSortBall
	var b = ball as BallSortBall
	return tb.ball_key == b.ball_key

func add_ball(ball: Node, animate: bool = true, snap: bool = true) -> void:
	var old_global = ball.global_position if ball.is_inside_tree() else Vector2.ZERO
	if ball.get_parent():
		ball.get_parent().remove_child(ball)
	add_child(ball)
	if old_global != Vector2.ZERO:
		ball.global_position = old_global
	balls.append(ball)
	ball.scale = ball_scale
	if front_sprite:
		move_child(front_sprite, get_child_count() - 1)
	var target := get_ball_stack_position(balls.size() - 1)
	if animate:
		if ball.has_method("animate_to"):
			ball.animate_to(target)
	elif snap:
		ball.position = target
	update_ball_emotions()

func remove_top_ball() -> Node:
	if is_empty(): return null
	if is_paint_filled:
		_clear_paint_fill()
	var popped = balls.pop_back()
	update_ball_emotions()
	return popped

func update_ball_emotions() -> void:
	if balls.is_empty():
		return
	if is_filled_and_sorted():
		for node in balls:
			var b := node as BallSortBall
			if b != null:
				b.defuse_bomb()
				b.set_emotion(BallSortBall.Emotion.LAUGHING)
		return
	for i in range(balls.size()):
		var b := balls[i] as BallSortBall
		if b == null:
			continue
		var has_diff_above := false
		for j in range(i + 1, balls.size()):
			var above := balls[j] as BallSortBall
			if above != null and above.ball_key != b.ball_key:
				has_diff_above = true
				break
		var has_diff_below := i > 0 and (balls[i - 1] as BallSortBall) != null and (balls[i - 1] as BallSortBall).ball_key != b.ball_key
		var has_same_neighbor := (i > 0 and (balls[i - 1] as BallSortBall) != null and (balls[i - 1] as BallSortBall).ball_key == b.ball_key) or (i + 1 < balls.size() and (balls[i + 1] as BallSortBall) != null and (balls[i + 1] as BallSortBall).ball_key == b.ball_key)
		if has_diff_above or has_diff_below:
			b.set_emotion(BallSortBall.Emotion.ANXIOUS)
		elif has_same_neighbor:
			b.set_emotion(BallSortBall.Emotion.HAPPY)
		else:
			b.set_emotion(BallSortBall.Emotion.NEUTRAL)

# ==================== Win check ====================
func is_complete() -> bool:
	if is_empty(): return true
	if balls.size() < max_capacity: return false
	var first_ball = balls[0] as BallSortBall
	var first = first_ball.ball_key
	for node in balls:
		var b = node as BallSortBall
		if b.ball_key != first: return false
	return true

func is_filled_and_sorted() -> bool:
	if balls.size() != max_capacity: return false
	var first_ball = balls[0] as BallSortBall
	var first = first_ball.ball_key
	for node in balls:
		var b = node as BallSortBall
		if b.ball_key != first: return false
	return true

# ─── Paint fill effect ────────────────────────────────────────────────────────
func break_tube_explosion(explosion_pos: Vector2) -> void:
	# Dramatic glass crack & explosion burst when a bomb ball detonates
	var crack := _TubeCrackOverlay.new()
	crack.z_index = 25
	add_child(crack)
	var tw := create_tween()
	var orig_pos := position
	for i in range(6):
		var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
		tw.tween_property(self, "position", orig_pos + offset, 0.045)
	tw.tween_property(self, "position", orig_pos, 0.06)
	modulate = Color(1.0, 0.45, 0.35, 0.92)


class _TubeCrackOverlay extends Node2D:
	func _draw() -> void:
		var glow := Color(1.0, 0.32, 0.08, 0.75)
		draw_circle(Vector2.ZERO, 95.0, glow)
		draw_circle(Vector2.ZERO, 55.0, Color(1.0, 0.85, 0.25, 0.9))
		var crack_col := Color(0.95, 0.98, 1.0, 0.95)
		draw_polyline(PackedVector2Array([Vector2(-48, -140), Vector2(-12, -55), Vector2(22, -10), Vector2(-18, 65), Vector2(36, 150)]), crack_col, 5.0, true)
		draw_polyline(PackedVector2Array([Vector2(45, -110), Vector2(10, -20), Vector2(-38, 25)]), crack_col, 4.0, true)
		draw_polyline(PackedVector2Array([Vector2(-12, -55), Vector2(46, 35)]), crack_col, 3.5, true)

func trigger_paint_fill() -> void:
	if is_paint_filled: return
	is_paint_filled = true
	update_ball_emotions()
	paint_alpha = 1.0
	_resting_scale = scale
	input_pickable = false
	collision.set_deferred("disabled", true)
	var top := get_top_ball()
	paint_color = top.get("ball_color") if top else Color.WHITE
	for b in balls: b.visible = false
	front_sprite.self_modulate = paint_color
	if back_sprite: back_sprite.self_modulate = paint_color
	_ensure_celebration_overlay()
	queue_redraw()
	_spawn_particles()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", _resting_scale * 1.13, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(self, "scale", _resting_scale, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _set_paint_alpha(value: float) -> void:
	paint_alpha = value
	queue_redraw()

func _spawn_particles() -> void:
	var tube_top := -510.0 if max_capacity > 4 else -340.0
	var drops := CPUParticles2D.new()
	drops.amount = 50; drops.lifetime = 1.0; drops.one_shot = true
	drops.explosiveness = 0.6; drops.direction = Vector2(0,-1); drops.spread = 35.0
	drops.gravity = Vector2(0,800); drops.initial_velocity_min = 250; drops.initial_velocity_max = 450
	drops.scale_amount_min = 6; drops.scale_amount_max = 14; drops.color = paint_color
	drops.position = Vector2(0,tube_top); add_child(drops); drops.emitting = true
	drops.z_index = 2
	drops.finished.connect(drops.queue_free)

	var sparks := CPUParticles2D.new()
	sparks.amount = 30; sparks.lifetime = 1.4; sparks.one_shot = true
	sparks.explosiveness = 0.4; sparks.direction = Vector2(0,-1); sparks.spread = 60.0
	sparks.gravity = Vector2(0,150); sparks.initial_velocity_min = 120; sparks.initial_velocity_max = 240
	sparks.angle_min = 0; sparks.angle_max = 360; sparks.angular_velocity_min = 90; sparks.angular_velocity_max = 270
	sparks.scale_amount_min = 4; sparks.scale_amount_max = 8; sparks.color = Color.WHITE
	sparks.position = Vector2(0,tube_top); add_child(sparks); sparks.emitting = true
	sparks.z_index = 2
	sparks.finished.connect(sparks.queue_free)

	var stars := CPUParticles2D.new()
	stars.texture = preload("res://assets/ui/victory-star.png")
	stars.amount = 16
	stars.lifetime = 1.2
	stars.one_shot = true
	stars.explosiveness = 1.0
	stars.direction = Vector2.UP
	stars.spread = 75.0
	stars.gravity = Vector2(0, 480)
	stars.initial_velocity_min = 220
	stars.initial_velocity_max = 430
	stars.scale_amount_min = 0.1
	stars.scale_amount_max = 0.18
	stars.position = Vector2(0, tube_top + 80.0)
	stars.z_index = 3
	add_child(stars)
	stars.emitting = true
	stars.finished.connect(stars.queue_free)

func _clear_paint_fill() -> void:
	if _vanish_tween and _vanish_tween.is_running():
		_vanish_tween.kill()
	if _pulse_tween and _pulse_tween.is_running():
		_pulse_tween.kill()
	is_paint_filled = false
	paint_alpha = 1.0
	scale = _resting_scale
	input_pickable = true
	collision.set_deferred("disabled", false)
	front_sprite.self_modulate = Color.WHITE
	front_sprite.scale = _front_rest_scale
	if back_sprite: back_sprite.self_modulate = Color.WHITE
	if back_sprite: back_sprite.scale = _back_rest_scale
	for ball in balls: ball.visible = true
	for child in get_children():
		if child is CPUParticles2D: child.queue_free()
	queue_redraw()

func _draw() -> void:
	if is_paint_filled:
		var half_height := 510.0 if max_capacity > 4 else 340.0
		var rect := Rect2(Vector2(-90,-half_height), Vector2(180,half_height * 2.0))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(paint_color.r, paint_color.g, paint_color.b, paint_alpha)
		sb.corner_radius_bottom_left = 90; sb.corner_radius_bottom_right = 90
		sb.corner_radius_top_left = 5; sb.corner_radius_top_right = 5
		draw_style_box(sb, rect)
		draw_ellipse(Vector2(0,-half_height), 92, 28, Color(paint_color.r,paint_color.g,paint_color.b,0.4 * paint_alpha), true)
		draw_ellipse(Vector2(0,-half_height), 88, 24, Color(paint_color.r,paint_color.g,paint_color.b,paint_alpha), true)
		if paint_alpha > 0.05:
			var cork_col := Color(0.72, 0.48, 0.28, paint_alpha)
			var cork_dark := Color(0.55, 0.34, 0.18, paint_alpha)
			draw_rect(Rect2(-52.0, -half_height - 48.0, 104.0, 52.0), cork_col, true)
			draw_rect(Rect2(-52.0, -half_height - 48.0, 104.0, 52.0), cork_dark, false, 4.0)
			var face_y := -half_height * 0.52
			var eye_col := Color(0.12, 0.12, 0.18, paint_alpha)
			draw_circle(Vector2(-26.0, face_y), 11.0, Color(1.0, 1.0, 1.0, paint_alpha))
			draw_circle(Vector2(26.0, face_y), 11.0, Color(1.0, 1.0, 1.0, paint_alpha))
			draw_circle(Vector2(-26.0, face_y), 5.5, eye_col)
			draw_circle(Vector2(26.0, face_y), 5.5, eye_col)
			draw_arc(Vector2(0.0, face_y + 22.0), 18.0, PI * 0.15, PI * 0.85, 12, eye_col, 5.0, true)

func _ensure_celebration_overlay() -> void:
	var existing := get_node_or_null("CelebrationOverlay")
	if existing != null:
		existing.queue_free()
	var overlay := _TubeCelebrationOverlay.new()
	overlay.name = "CelebrationOverlay"
	overlay.z_index = 10
	overlay.tube_top = -510.0 if max_capacity > 4 else -340.0
	add_child(overlay)

class _TubeCelebrationOverlay extends Node2D:
	var tube_top: float = -340.0
	func _draw() -> void:
		var cork_col := Color(0.72, 0.48, 0.28, 1.0)
		var cork_dark := Color(0.55, 0.34, 0.18, 1.0)
		draw_rect(Rect2(-52.0, tube_top - 48.0, 104.0, 52.0), cork_col, true)
		draw_rect(Rect2(-52.0, tube_top - 48.0, 104.0, 52.0), cork_dark, false, 4.0)
		var face_y := tube_top * 0.52
		var eye_col := Color(0.12, 0.12, 0.18, 1.0)
		draw_circle(Vector2(-26.0, face_y), 13.0, Color.WHITE)
		draw_circle(Vector2(26.0, face_y), 13.0, Color.WHITE)
		draw_circle(Vector2(-26.0, face_y), 6.5, eye_col)
		draw_circle(Vector2(26.0, face_y), 6.5, eye_col)
		draw_arc(Vector2(0.0, face_y + 24.0), 20.0, PI * 0.15, PI * 0.85, 14, eye_col, 6.0, true)

func reset() -> void:
	var existing := get_node_or_null("CelebrationOverlay")
	if existing != null:
		existing.queue_free()
	_clear_paint_fill()
	balls.clear()
	for child in get_children():
		if child is CPUParticles2D: child.queue_free()
	queue_redraw()

func shake() -> void:
	var tween := create_tween().bind_node(self).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var orig_pos := position
	var duration := 0.04
	var amp := 15.0
	tween.tween_property(self, "position", Vector2(orig_pos.x - amp, orig_pos.y), duration)
	tween.tween_property(self, "position", Vector2(orig_pos.x + amp, orig_pos.y), duration * 2.0)
	tween.tween_property(self, "position", Vector2(orig_pos.x - amp * 0.6, orig_pos.y), duration * 2.0)
	tween.tween_property(self, "position", Vector2(orig_pos.x + amp * 0.3, orig_pos.y), duration * 2.0)
	tween.tween_property(self, "position", orig_pos, duration)
