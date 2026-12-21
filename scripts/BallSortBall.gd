extends Node2D
## BallSortBall — Universal ball for ALL game modes.
## Loads the correct texture based on GameManager.current_ball_theme and ball_key.
class_name BallSortBall

var sprite: Sprite2D
var label:  Label

var ball_key:   String = ""  # The color or animal name from the level JSON
var ball_color: Color  = Color.WHITE

signal bomb_timer_expired(ball: BallSortBall)

enum Emotion { NEUTRAL, ANXIOUS, HAPPY, LAUGHING }
var emotion: int = Emotion.NEUTRAL
var _face_node: Node2D = null
var _blink_timer: float = 0.0
var _is_blinking: bool = false
var _anim_phase: float = 0.0

var is_bomb: bool = false
var bomb_time_left: float = 0.0
var bomb_exploded: bool = false
var _bomb_label: Label = null

var is_chained: bool = false
var chain_moves_left: int = 0
var is_sleeping: bool = false
var sleep_moves_left: int = 0

# ── Number index map for themed folders (season_ball1, plants_ball1, etc.) ────
static var INDEX_MAP: Dictionary = {
	"red": 1, "green": 2, "yellow": 3, "blue": 4,
	"purple": 5, "orange": 6, "pink": 7, "cyan": 8,
	"lava": 9, "rainbow": 10, "galaxy": 11, "gold": 12,
	"deepblue": 13, "candy": 14, "crystal": 15, "black": 16,
	"lime": 17, "water": 18, "silver": 19,
	# Animal keys
	"lion": 1, "deer": 2, "tiger": 3, "elephant": 4, "grass": 5
}

# Standard folder typos map
static var STANDARD_FILE_MAP: Dictionary = {
	"yellow": "yallow.png"
}

# Color tints for fallback rendering
static var COLOR_MAP: Dictionary = {
	"red": Color(1.0, 0.15, 0.15), "green": Color(0.15, 0.85, 0.15),
	"blue": Color(0.15, 0.45, 1.0), "yellow": Color(1.0, 0.85, 0.0),
	"purple": Color(0.65, 0.15, 0.95), "orange": Color(1.0, 0.55, 0.0),
	"pink": Color(1.0, 0.4, 0.7), "cyan": Color(0.0, 0.85, 0.95),
	"lava": Color(0.85, 0.25, 0.05), "rainbow": Color(1.0, 1.0, 1.0),
	"galaxy": Color(0.35, 0.15, 0.65), "gold": Color(0.9, 0.75, 0.15),
	"deepblue": Color(0.05, 0.15, 0.55), "candy": Color(0.95, 0.35, 0.55),
	"crystal": Color(0.75, 0.9, 1.0), "black": Color(0.15, 0.15, 0.18),
	"lime": Color(0.55, 0.85, 0.05), "water": Color(0.25, 0.55, 0.85),
	"silver": Color(0.75, 0.75, 0.8),
	"lion": Color(1.0, 0.75, 0.1), "deer": Color(0.65, 0.38, 0.12),
	"tiger": Color(1.0, 0.45, 0.0), "elephant": Color(0.55, 0.55, 0.65),
	"grass": Color(0.2, 0.75, 0.15)
}

func _ready() -> void:
	sprite = get_node_or_null("Sprite2D") as Sprite2D
	label  = get_node_or_null("Label") as Label
	if label:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
	_anim_phase = randf() * TAU
	_blink_timer = randf_range(1.5, 4.0)
	_ensure_face_node()
	if ball_key != "":
		_apply_texture()

func _process(delta: float) -> void:
	if _face_node == null or not _face_node.visible:
		return
	_anim_phase += delta * (7.0 if emotion == Emotion.LAUGHING else (5.0 if emotion == Emotion.ANXIOUS else 2.2))
	_blink_timer -= delta
	if _is_blinking:
		if _blink_timer <= 0.0:
			_is_blinking = false
			_blink_timer = randf_range(2.2, 4.8)
			_face_node.queue_redraw()
	else:
		if _blink_timer <= 0.0:
			_is_blinking = true
			_blink_timer = 0.13
			_face_node.queue_redraw()
	if emotion == Emotion.LAUGHING or emotion == Emotion.ANXIOUS or is_bomb:
		_face_node.queue_redraw()
	if is_bomb and not bomb_exploded and not is_mystery:
		bomb_time_left = maxf(0.0, bomb_time_left - delta)
		_update_bomb_label()
		if bomb_time_left <= 0.0:
			bomb_exploded = true
			bomb_timer_expired.emit(self)

func set_bomb(seconds: float) -> void:
	is_bomb = true
	bomb_exploded = false
	bomb_time_left = maxf(5.0, seconds)
	_ensure_bomb_label()
	_update_bomb_label()
	if _face_node != null:
		_face_node.queue_redraw()

func defuse_bomb() -> void:
	if not is_bomb:
		return
	is_bomb = false
	bomb_exploded = false
	bomb_time_left = 0.0
	if _bomb_label != null and is_instance_valid(_bomb_label):
		_bomb_label.visible = false
	if _face_node != null:
		_face_node.queue_redraw()

func set_chained(moves: int = 2) -> void:
	is_chained = true
	chain_moves_left = maxi(1, moves)
	if _face_node != null:
		_face_node.queue_redraw()

func unlock_chain() -> void:
	if not is_chained:
		return
	is_chained = false
	chain_moves_left = 0
	if _face_node != null:
		_face_node.queue_redraw()

func set_sleeping(moves: int = 2) -> void:
	is_sleeping = true
	sleep_moves_left = maxi(1, moves)
	if _face_node != null:
		_face_node.queue_redraw()

func wake_up() -> void:
	if not is_sleeping:
		return
	is_sleeping = false
	sleep_moves_left = 0
	if _face_node != null:
		_face_node.queue_redraw()

func is_locked_obstacle() -> bool:
	return is_chained or is_sleeping

func _ensure_bomb_label() -> void:
	if _bomb_label != null and is_instance_valid(_bomb_label):
		_bomb_label.visible = true
		return
	_bomb_label = Label.new()
	_bomb_label.name = "BombTimerLabel"
	_bomb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bomb_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bomb_label.position = Vector2(-70, -135)
	_bomb_label.size = Vector2(140, 64)
	_bomb_label.z_index = 12
	_bomb_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bomb_label.add_theme_font_size_override("font_size", 52)
	_bomb_label.add_theme_color_override("font_color", Color.WHITE)
	_bomb_label.add_theme_color_override("font_outline_color", Color(0.75, 0.05, 0.05))
	_bomb_label.add_theme_constant_override("outline_size", 14)
	add_child(_bomb_label)

func _update_bomb_label() -> void:
	if _bomb_label == null or not is_instance_valid(_bomb_label):
		return
	_bomb_label.visible = is_bomb and not is_mystery
	var secs := int(ceil(bomb_time_left))
	_bomb_label.text = "%ds" % secs
	var urgent := bomb_time_left <= 6.0
	_bomb_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.2) if urgent and int(bomb_time_left * 6.0) % 2 == 0 else Color.WHITE)

func set_emotion(new_emotion: int) -> void:
	if emotion == new_emotion:
		return
	emotion = new_emotion
	_ensure_face_node()
	if _face_node != null:
		_face_node.queue_redraw()

func _ensure_face_node() -> void:
	if _face_node != null and is_instance_valid(_face_node):
		return
	_face_node = _BallFaceOverlay.new(self)
	_face_node.name = "BallFaceOverlay"
	_face_node.z_index = 5
	add_child(_face_node)

func apply_texture(key: String) -> void:
	ball_key   = key
	ball_color = COLOR_MAP.get(key, Color.WHITE)
	if sprite == null: sprite = get_node_or_null("Sprite2D") as Sprite2D
	if label  == null: label  = get_node_or_null("Label") as Label
	_apply_texture()

var is_mystery: bool = false
var has_been_revealed: bool = false

func set_mystery(state: bool) -> void:
	if state == false:
		has_been_revealed = true
		
	# If the ball was already revealed to the player, it should never turn back into a '?'
	if has_been_revealed and state == true:
		return
		
	if is_mystery == state: return
	is_mystery = state
	
	_apply_texture()

func _apply_texture() -> void:
	if is_mystery:
		# Solid opaque slate-charcoal mystery ball so underlying color is never visible
		ball_color = Color(0.24, 0.26, 0.34, 1.0)
		if sprite:
			var q_path = "res://assets/balls/standard/red.png"
			if not ResourceLoader.exists(q_path):
				q_path = "res://assets/balls/ball_question.png"
			var tex = load(q_path)
			sprite.texture = tex
			sprite.self_modulate = ball_color
			sprite.modulate = Color.WHITE
			
			if tex != null:
				var tex_size = tex.get_size()
				if tex_size.x > 0:
					var scale_factor = 259.0 / tex_size.x
					sprite.scale = Vector2(scale_factor, scale_factor)
		if label:
			label.visible = true
			label.text = "?"
			label.add_theme_color_override("font_color", Color.WHITE)
			label.add_theme_color_override("font_outline_color", Color.BLACK)
			label.add_theme_constant_override("outline_size", 24) # Thick black outline for perfect visibility
			label.add_theme_font_size_override("font_size", 140)  # Make it slightly bigger
		if _face_node != null:
			_face_node.visible = false
		return

	ball_color = COLOR_MAP.get(ball_key, Color.WHITE)
	var theme  = GameManager.current_ball_theme
	var path   = _resolve_path(theme, ball_key)

	if sprite:
		var tex: Texture2D = null
		if path != "" and ResourceLoader.exists(path):
			tex = load(path)
			sprite.self_modulate = Color.WHITE
		else:
			var fallback = _resolve_path("standard", ball_key)
			if fallback != "" and ResourceLoader.exists(fallback):
				tex = load(fallback)
				sprite.self_modulate = Color.WHITE
			else:
				# Emergency fallback - load the red ball and tint it!
				tex = load("res://assets/balls/standard/red.png")
				sprite.self_modulate = ball_color
				
		sprite.texture = tex
		if tex != null:
			# Normalize scale so all balls match the standard 259x251 size visually
			var tex_size = tex.get_size()
			if tex_size.x > 0:
				var scale_factor = 259.0 / tex_size.x
				sprite.scale = Vector2(scale_factor, scale_factor)
	if label:
		label.visible = false
	_ensure_face_node()
	if _face_node != null:
		_face_node.visible = true
		_face_node.queue_redraw()

func _resolve_path(theme: String, key: String) -> String:
	match theme:
		"standard":
			var file = STANDARD_FILE_MAP.get(key, key + ".png")
			return "res://assets/balls/standard/%s" % file
		"season":
			var n = INDEX_MAP.get(key, 1)
			return "res://assets/balls/season/season_ball%d.png" % n
		"planets":
			var n = INDEX_MAP.get(key, 1)
			return "res://assets/balls/planets/plants_ball%d.png" % n
		"misc":
			var n = INDEX_MAP.get(key, 1)
			return "res://assets/balls/misc/misc_ball%d.png" % n
		"sports":
			var n = INDEX_MAP.get(key, 1)
			return "res://assets/balls/sports/game_ball%d.png" % n
		"animal":
			var n = INDEX_MAP.get(key, 1)
			return "res://assets/balls/animals/animal_ball%d.png" % n
		_:
			return "res://assets/balls/standard/%s.png" % key

func animate_to(target_pos: Vector2, duration: float = 0.25) -> Tween:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", target_pos, duration)
	return tween


class _BallFaceOverlay extends Node2D:
	var owner_ball: BallSortBall

	func _init(p_owner: BallSortBall) -> void:
		owner_ball = p_owner

	func _draw() -> void:
		if owner_ball == null or owner_ball.is_mystery:
			return
		var emo: int = owner_ball.emotion
		var phase: float = owner_ball._anim_phase
		var blinking: bool = owner_ball._is_blinking
		var bounce_y: float = sin(phase) * 5.0 if emo == BallSortBall.Emotion.LAUGHING else 0.0
		var shake_x: float = sin(phase * 3.0) * 3.0 if emo == BallSortBall.Emotion.ANXIOUS else 0.0

		var left_eye := Vector2(-42.0 + shake_x, -18.0 + bounce_y)
		var right_eye := Vector2(42.0 + shake_x, -18.0 + bounce_y)
		var mouth_center := Vector2(shake_x, 34.0 + bounce_y)
		var dark := Color(0.08, 0.08, 0.12, 0.96)
		# Soft outer color glow + glossy top-left highlight (like glowing emoji orbs)
		var glow_col := owner_ball.ball_color
		glow_col.a = 0.28
		draw_arc(Vector2.ZERO, 126.0, 0.0, TAU, 36, glow_col, 14.0, true)
		draw_arc(Vector2.ZERO, 108.0, PI * 1.12, PI * 1.48, 16, Color(1.0, 1.0, 1.0, 0.35), 10.0, true)
		if owner_ball.is_bomb and not owner_ball.bomb_exploded:
			var pulse := 0.5 + 0.5 * sin(phase * (4.0 if owner_ball.bomb_time_left <= 6.0 else 1.8))
			var ring_col := Color(1.0, 0.15, 0.1, 0.45 + 0.45 * pulse)
			draw_arc(Vector2.ZERO, 124.0, 0.0, TAU, 36, ring_col, 12.0, true)
			# Burning fuse spark at top
			draw_line(Vector2(0, -118), Vector2(14, -142), Color(0.25, 0.18, 0.12), 8.0, true)
			draw_circle(Vector2(14, -142), 11.0 + 4.0 * pulse, Color(1.0, 0.65, 0.1, 0.95))
			draw_circle(Vector2(14, -142), 5.0, Color(1.0, 0.98, 0.7, 1.0))
		var cheek := Color(1.0, 0.42, 0.56, 0.45)

		if emo == BallSortBall.Emotion.LAUGHING:
			# Rosy cheeks
			draw_circle(Vector2(-68.0, 14.0 + bounce_y), 18.0, cheek)
			draw_circle(Vector2(68.0, 14.0 + bounce_y), 18.0, cheek)
			# Happy curved ^ ^ laughing eyes
			draw_arc(left_eye + Vector2(0, 8), 22.0, PI * 1.15, PI * 1.85, 16, dark, 10.0, true)
			draw_arc(right_eye + Vector2(0, 8), 22.0, PI * 1.15, PI * 1.85, 16, dark, 10.0, true)
			# Big laughing open mouth
			var pts := PackedVector2Array()
			pts.append(mouth_center + Vector2(-42, -6))
			pts.append(mouth_center + Vector2(42, -6))
			for i in range(13):
				var a := float(i) / 12.0 * PI
				pts.append(mouth_center + Vector2(cos(a) * 42.0, -6.0 + sin(a) * 44.0))
			draw_colored_polygon(pts, dark)
			# Cute pink tongue
			draw_circle(mouth_center + Vector2(0, 22), 16.0, Color(1.0, 0.45, 0.55, 0.95))
			draw_line(mouth_center + Vector2(-42, -6), mouth_center + Vector2(42, -6), dark, 6.0, true)

		elif emo == BallSortBall.Emotion.HAPPY:
			# Rosy cheeks
			draw_circle(Vector2(-66.0, 16.0), 15.0, cheek)
			draw_circle(Vector2(66.0, 16.0), 15.0, cheek)
			# Bright sparkling eyes
			_draw_round_eye(left_eye, 21.0, 11.0, blinking, dark, true)
			_draw_round_eye(right_eye, 21.0, 11.0, blinking, dark, true)
			# Big happy smile
			draw_arc(mouth_center + Vector2(0, -10), 34.0, PI * 0.15, PI * 0.85, 18, dark, 9.0, true)

		elif emo == BallSortBall.Emotion.ANXIOUS:
			# Wide nervous eyes with small pupils
			_draw_round_eye(left_eye, 23.0, 7.5, blinking, dark, false)
			_draw_round_eye(right_eye, 23.0, 7.5, blinking, dark, false)
			# Worried tilted eyebrows
			draw_line(left_eye + Vector2(-22, -24), left_eye + Vector2(18, -36), dark, 7.0, true)
			draw_line(right_eye + Vector2(-18, -36), right_eye + Vector2(22, -24), dark, 7.0, true)
			# Wavy anxious mouth
			var wpts := PackedVector2Array([
				mouth_center + Vector2(-34, 8),
				mouth_center + Vector2(-18, -4),
				mouth_center + Vector2(0, 8),
				mouth_center + Vector2(18, -4),
				mouth_center + Vector2(34, 8)
			])
			draw_polyline(wpts, dark, 8.0, true)
			# Cute blue sweat drop
			var drop := Vector2(76.0, -48.0 + sin(phase * 1.5) * 4.0)
			draw_circle(drop + Vector2(0, 8), 9.0, Color(0.45, 0.82, 1.0, 0.92))
			draw_colored_polygon(PackedVector2Array([
				drop + Vector2(0, -10),
				drop + Vector2(-8, 6),
				drop + Vector2(8, 6)
			]), Color(0.45, 0.82, 1.0, 0.92))

		else:
			# NEUTRAL: cute round sparkling eyes + gentle brows + warm smile
			draw_circle(Vector2(-64.0, 16.0), 12.0, Color(1.0, 0.42, 0.56, 0.28))
			draw_circle(Vector2(64.0, 16.0), 12.0, Color(1.0, 0.42, 0.56, 0.28))
			_draw_round_eye(left_eye, 20.0, 10.5, blinking, dark, true)
			_draw_round_eye(right_eye, 20.0, 10.5, blinking, dark, true)
			draw_arc(left_eye + Vector2(0, -18), 16.0, PI * 1.2, PI * 1.8, 10, dark, 5.5, true)
			draw_arc(right_eye + Vector2(0, -18), 16.0, PI * 1.2, PI * 1.8, 10, dark, 5.5, true)
			draw_arc(mouth_center + Vector2(0, -10), 24.0, PI * 0.2, PI * 0.8, 14, dark, 8.0, true)

		if owner_ball.is_sleeping:
			# Sleepy closed eyes + zZz overlay
			draw_arc(left_eye + Vector2(0, 4), 18.0, PI * 0.15, PI * 0.85, 10, dark, 7.0, true)
			draw_arc(right_eye + Vector2(0, 4), 18.0, PI * 0.15, PI * 0.85, 10, dark, 7.0, true)
			draw_circle(Vector2(74.0, -76.0), 18.0, Color(0.25, 0.45, 0.95, 0.88))
			draw_line(Vector2(65.0, -82.0), Vector2(83.0, -82.0), Color.WHITE, 4.0, true)
			draw_line(Vector2(83.0, -82.0), Vector2(65.0, -70.0), Color.WHITE, 4.0, true)
			draw_line(Vector2(65.0, -70.0), Vector2(83.0, -70.0), Color.WHITE, 4.0, true)

		if owner_ball.is_chained:
			# Metallic cross-chain overlay
			var chain_col := Color(0.75, 0.80, 0.88, 0.92)
			var chain_dark := Color(0.28, 0.32, 0.38, 0.95)
			draw_line(Vector2(-92, -92), Vector2(92, 92), chain_dark, 18.0, true)
			draw_line(Vector2(-92, -92), Vector2(92, 92), chain_col, 10.0, true)
			draw_line(Vector2(92, -92), Vector2(-92, 92), chain_dark, 18.0, true)
			draw_line(Vector2(92, -92), Vector2(-92, 92), chain_col, 10.0, true)
			draw_circle(Vector2.ZERO, 24.0, chain_dark)
			draw_circle(Vector2.ZERO, 16.0, Color(0.95, 0.78, 0.25, 0.98))

	func _draw_round_eye(center: Vector2, radius: float, pupil_r: float, blinking: bool, dark: Color, sparkle: bool) -> void:
		if blinking:
			draw_line(center + Vector2(-radius * 0.8, 0), center + Vector2(radius * 0.8, 0), dark, 8.0, true)
			return
		draw_circle(center, radius, Color.WHITE)
		draw_arc(center, radius, 0.0, TAU, 24, dark, 5.0, true)
		draw_circle(center + Vector2(0, 2), pupil_r, dark)
		if sparkle:
			draw_circle(center + Vector2(-pupil_r * 0.45, -pupil_r * 0.45), pupil_r * 0.44, Color.WHITE)
			draw_circle(center + Vector2(pupil_r * 0.38, pupil_r * 0.35), pupil_r * 0.20, Color(1.0, 1.0, 1.0, 0.85))
