extends Area2D
## ColorTube — Tube for Color Sort mode. Accepts balls of matching color.
class_name ColorTube

@onready var front_sprite: Sprite2D        = $FrontSprite
@onready var back_sprite:  Sprite2D        = $BackSprite
@onready var collision:    CollisionShape2D = $CollisionShape2D

var balls:        Array = []
var max_capacity: int   = 4
var ball_spacing: float = 185.0
var bottom_offset: float = 260.0
var hover_offset:  float = 450.0
var ball_scale:    Vector2 = Vector2(0.80, 0.80)

func setup_capacity(cap: int) -> void:
	max_capacity = cap
	if cap > 4:
		var ratio = 4.0 / float(cap)
		ball_spacing = 185.0 * ratio
		ball_scale = Vector2(0.80 * ratio, 0.80 * ratio)

var is_selected:         bool  = false
var is_paint_filled:     bool  = false
var paint_color:         Color = Color.WHITE

const SPRITE_SCALE := Vector2(1.0, 1.0)

func _ready() -> void:
	input_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(func(): _hover(true))
	mouse_exited.connect(func():  _hover(false))

func _on_input_event(_v, event: InputEvent, _s) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		print("[ColorTube] _on_input_event: Tapped tube ", name)
		SignalHub.tube_tapped.emit(self)

func _hover(on: bool) -> void:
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

func remove_top_ball() -> Node:
	if is_empty(): return null
	return balls.pop_back()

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
func trigger_paint_fill() -> void:
	if is_paint_filled: return
	is_paint_filled = true
	var top := get_top_ball()
	paint_color = top.get("ball_color") if top else Color.WHITE
	for b in balls: b.visible = false
	front_sprite.self_modulate = paint_color
	if back_sprite: back_sprite.self_modulate = paint_color
	queue_redraw()
	_spawn_particles()

func _spawn_particles() -> void:
	var drops := CPUParticles2D.new()
	drops.amount = 50; drops.lifetime = 1.0; drops.one_shot = true
	drops.explosiveness = 0.6; drops.direction = Vector2(0,-1); drops.spread = 35.0
	drops.gravity = Vector2(0,800); drops.initial_velocity_min = 250; drops.initial_velocity_max = 450
	drops.scale_amount_min = 6; drops.scale_amount_max = 14; drops.color = paint_color
	drops.position = Vector2(0,-340); add_child(drops); drops.emitting = true

	var sparks := CPUParticles2D.new()
	sparks.amount = 30; sparks.lifetime = 1.4; sparks.one_shot = true
	sparks.explosiveness = 0.4; sparks.direction = Vector2(0,-1); sparks.spread = 60.0
	sparks.gravity = Vector2(0,150); sparks.initial_velocity_min = 120; sparks.initial_velocity_max = 240
	sparks.angle_min = 0; sparks.angle_max = 360; sparks.angular_velocity_min = 90; sparks.angular_velocity_max = 270
	sparks.scale_amount_min = 4; sparks.scale_amount_max = 8; sparks.color = Color.WHITE
	sparks.position = Vector2(0,-340); add_child(sparks); sparks.emitting = true

func _draw() -> void:
	if is_paint_filled:
		var rect := Rect2(Vector2(-90,-340), Vector2(180,680))
		var sb := StyleBoxFlat.new()
		sb.bg_color = paint_color
		sb.corner_radius_bottom_left = 90; sb.corner_radius_bottom_right = 90
		sb.corner_radius_top_left = 5; sb.corner_radius_top_right = 5
		draw_style_box(sb, rect)
		draw_ellipse(Vector2(0,-340), 92, 28, Color(paint_color.r,paint_color.g,paint_color.b,0.4), true)
		draw_ellipse(Vector2(0,-340), 88, 24, paint_color, true)

func reset() -> void:
	is_paint_filled = false; balls.clear()
	front_sprite.self_modulate = Color.WHITE
	if back_sprite: back_sprite.self_modulate = Color.WHITE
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
