extends Node2D
## BallSortBall — Universal ball for ALL game modes.
## Loads the correct texture based on GameManager.current_ball_theme and ball_key.
class_name BallSortBall

var sprite: Sprite2D
var label:  Label

var ball_key:   String = ""  # The color or animal name from the level JSON
var ball_color: Color  = Color.WHITE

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
	if ball_key != "":
		_apply_texture()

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
		# Use a dark charcoal color so it stands out strongly against ANY background
		ball_color = Color(0.15, 0.15, 0.18, 0.95)
		if sprite:
			var q_path = "res://assets/balls/ball_question.png"
			if not ResourceLoader.exists(q_path):
				q_path = "res://assets/balls/standard/red.png" # Fallback to standard if no question mark exists
			var tex = load(q_path)
			sprite.texture = tex
			sprite.self_modulate = ball_color
			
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
