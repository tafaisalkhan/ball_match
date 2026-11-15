extends Node2D
## BallSortGame — Universal ball sort game. One script for ALL game modes.
## Only balls and background change per theme. All logic is identical.
## Level JSON path is determined by GameManager.current_ball_theme.

@onready var tubes_container: Node2D  = $TubesContainer
@onready var moves_label:     Label   = $CanvasLayer/UI/Header/MovesLabel
@onready var level_label:     Label   = $CanvasLayer/UI/Header/LevelLabel
@onready var win_panel:       Control = $CanvasLayer/UI/WinPanel
@onready var win_label:       Label   = $CanvasLayer/UI/WinPanel/PanelContainer/VBoxContainer/WinLabel
@onready var stars_label:     Label   = $CanvasLayer/UI/WinPanel/PanelContainer/VBoxContainer/StarsLabel
@onready var add_tube_btn:    Button  = $CanvasLayer/UI/Header/AddTubeButton

var tube_scene := preload("res://scenes/shared/ColorTube.tscn")
var ball_scene := preload("res://scenes/shared/BallSortBall.tscn")

var level_data:       Dictionary     = {}
var active_tubes:     Array[ColorTube] = []
var selected_tube:    ColorTube       = null
var total_moves:      int             = 0
var is_animating:     bool            = false
var is_game_over:     bool            = false
var history:          Array[Dictionary] = []
var extra_tube_added: bool            = false

const TUBE_SPACING := 240.0

# Map each theme to its level JSON path
func _get_level_path() -> String:
	var theme = GameManager.current_ball_theme
	if theme == "arcade" or theme == "":
		return "res://data/levels/universal_levels.json"
	var path = "res://data/levels/%s/%s_levels.json" % [theme, theme]
	if FileAccess.file_exists(path):
		return path
	return "res://data/levels/universal_levels.json"

func _ready() -> void:
	SignalHub.tube_tapped.connect(_on_tube_tapped)
	SignalHub.game_restart.connect(_restart)
	if has_node("BackgroundCanvasLayer/Background"):
		GameManager.apply_theme_background($BackgroundCanvasLayer/Background)
	win_panel.visible = false
	AdManager.show_banner()
	AudioManager.update_theme_audio()
	call_deferred("_load_and_setup")

func _load_and_setup() -> void:
	var path = _get_level_path()
	level_data = LevelLoader.get_level(path, GameManager.current_level_index)
	if level_data.is_empty():
		push_error("BallSortGame: No level data at: " + path)
		return
	_setup_level()

func _setup_level() -> void:
	total_moves = 0; is_game_over = false; is_animating = false
	selected_tube = null
	history.clear()
	extra_tube_added = false
	if add_tube_btn: add_tube_btn.disabled = false
	win_panel.visible = false
	for c in tubes_container.get_children(): c.queue_free()
	active_tubes.clear()
	_update_moves_label()

	# Apply themed background
	if has_node("BackgroundCanvasLayer/Background"):
		GameManager.apply_theme_background($BackgroundCanvasLayer/Background)

	if level_label:
		if GameManager.current_ball_theme == "arcade":
			level_label.text = "Arcade Mode"
		else:
			level_label.text = "Level %d" % (GameManager.current_level_index + 1)

	var ball_names:  Array = level_data.get("colors", ["red", "blue", "green"])
	var num_colors:  int   = ball_names.size()
	var num_empty:   int   = level_data.get("empty", level_data.get("empty_tubes", 2))
	var capacity:    int   = level_data.get("capacity", 4)
	
	# Every 5th level (indices 4, 9, 14, 19...), trigger "Tall Tube" Mode!
	# The user requested 4 tall tubes with 1 empty, so 3 full + 1 empty = 4 total.
	if (GameManager.current_level_index + 1) % 5 == 0:
		num_colors = 3
		num_empty = 1
		capacity = 6
		# We must use the theme's colors from the JSON to avoid breaking themes
		var available_colors = level_data.get("colors", ["red", "blue", "green", "yellow", "purple"]).duplicate()
		available_colors.shuffle()
		# Ensure we have at least 3
		if available_colors.size() < 3:
			available_colors.append_array(["red", "blue", "green"])
		ball_names = available_colors.slice(0, num_colors)

	var num_tubes:   int   = num_colors + num_empty

	# --- GENERATE 100% SOLVABLE PUZZLE VIA REVERSE SHUFFLE ---
	var tubes_state = []
	
	# If we are restarting the level, we should replay the EXACT SAME puzzle instead of generating a new one
	if "saved_puzzle_layout" in GameManager and GameManager.saved_puzzle_layout.size() == num_tubes:
		tubes_state = GameManager.saved_puzzle_layout.duplicate(true)
	else:
		for i in range(num_tubes):
			var t_arr = []
			if i < num_colors:
				for j in range(capacity):
					t_arr.append(ball_names[i])
			tubes_state.append(t_arr)
			
		var shuffle_moves = 50 + int(GameManager.current_level_index / 3) * 20
		shuffle_moves = min(shuffle_moves, 250) # Cap complexity to prevent infinite generation time
		
		randomize()
		for _m in range(shuffle_moves):
			# Find all valid reverse moves
			var valid_moves = []
			for from_idx in range(num_tubes):
				var t_from = tubes_state[from_idx]
				if t_from.size() == 0: continue
				
				# Reverse move rule: source tube must have size 1 OR top two balls must match.
				if t_from.size() == 1 or t_from[-1] == t_from[-2]:
					# Can move to any tube that is not full and not the same tube
					for to_idx in range(num_tubes):
						if from_idx == to_idx: continue
						var t_to = tubes_state[to_idx]
						if t_to.size() < capacity:
							valid_moves.append({"from": from_idx, "to": to_idx})
							
			if valid_moves.size() > 0:
				var move = valid_moves.pick_random()
				var ball = tubes_state[move["from"]].pop_back()
				tubes_state[move["to"]].append(ball)
				
		# Save this specific layout so if they hit Restart they get to try again
		if "saved_puzzle_layout" in GameManager:
			GameManager.saved_puzzle_layout = tubes_state.duplicate(true)

	# Spawn tubes and fill with the mathematically generated solvable state
	for i in range(num_tubes):
		var tube := tube_scene.instantiate() as ColorTube
		if tube.has_method("setup_capacity"):
			tube.setup_capacity(capacity)
		else:
			tube.max_capacity = capacity
		tubes_container.add_child(tube)
		active_tubes.append(tube)
		for ball_color in tubes_state[i]:
			var ball = ball_scene.instantiate()
			ball.set("ball_key", ball_color)
			tube.add_ball(ball, false)
			ball.call_deferred("apply_texture", ball_color)

	# Position tubes — 1 row for ≤5, else 2 rows
	_position_tubes()
	_update_shelves(active_tubes.size())
	_update_mystery_tubes()
	_update_mystery_tubes()

func _get_row_metrics(count: int, max_w: float) -> Dictionary:
	var min_gap := 20.0
	var base_width := 240.0
	if count <= 0: return {"scale": 0.48, "spacing": 0.0, "total_w": 0.0, "shelf_w": 0.0}
	
	var ideal_width = (max_w - float(count - 1) * min_gap) / float(count)
	var scale_factor = min(0.48, ideal_width / base_width)
	
	var physical_w = base_width * scale_factor
	var max_possible_spacing = 0.0
	if count > 1:
		max_possible_spacing = (max_w - physical_w) / float(count - 1)
		
	var spacing = min(TUBE_SPACING, max_possible_spacing)
	var total_w = float(count - 1) * spacing
	var shelf_w = total_w + physical_w + 60.0
	
	return {"scale": scale_factor, "spacing": spacing, "total_w": total_w, "shelf_w": shelf_w}

func _position_tubes() -> void:
	var num_tubes := active_tubes.size()
	var max_row_width := 850.0

	if num_tubes <= 4:
		var m = _get_row_metrics(num_tubes, max_row_width)
		var start_x: float = -m.total_w * 0.5
		for i in range(num_tubes):
			active_tubes[i].scale = Vector2(m.scale, m.scale)
			active_tubes[i].position = Vector2(start_x + float(i) * m.spacing, 0.0)
	else:
		var top_count := int(ceil(float(num_tubes) / 2.0))
		var bot_count := num_tubes - top_count
		
		var mt = _get_row_metrics(top_count, max_row_width)
		var top_sx: float = -mt.total_w * 0.5
		for i in range(top_count):
			active_tubes[i].scale = Vector2(mt.scale, mt.scale)
			active_tubes[i].position = Vector2(top_sx + float(i) * mt.spacing, -280.0)
			
		var mb = _get_row_metrics(bot_count, max_row_width)
		var bot_sx: float = -mb.total_w * 0.5
		for i in range(bot_count):
			active_tubes[top_count + i].scale = Vector2(mb.scale, mb.scale)
			active_tubes[top_count + i].position = Vector2(bot_sx + float(i) * mb.spacing, 280.0)

func _on_tube_tapped(tube: Node) -> void:
	print("[BallSortGame] Tapped tube: ", tube.name, " is_animating: ", is_animating)
	if is_game_over or is_animating: return
	var ct := tube as ColorTube
	if ct == null or ct not in active_tubes: return

	if ct.is_empty(): return

	var top_ball = ct.balls[-1] as BallSortBall
	var top_key: String = top_ball.ball_key
	
	# Find best target tube: prioritize matching color, then empty tube
	var target_tube: ColorTube = null
	var empty_tube: ColorTube = null

	for other in active_tubes:
		if other == ct: continue
		if other.is_full(): continue

		if other.is_empty():
			if empty_tube == null:
				empty_tube = other
		else:
			var other_top = other.balls[-1] as BallSortBall
			if other_top.ball_key == top_key:
				target_tube = other
				break

	if target_tube == null:
		target_tube = empty_tube

	if target_tube == null:
		# No valid move available
		print("[BallSortGame] No valid move, shaking")
		ct.shake()
		AudioManager.play_sfx_fail()
		return

	# Count contiguous matching balls in source
	var balls_to_move: Array[Node] = []
	for i in range(ct.balls.size() - 1, -1, -1):
		var b = ct.balls[i] as BallSortBall
		# A ball can only be grabbed if it matches the color AND is completely visible (not a mystery '?')
		if b.ball_key == top_key and not b.is_mystery:
			balls_to_move.append(b)
		else:
			break
			
	var available_space = target_tube.max_capacity - target_tube.balls.size()
	var move_count = min(balls_to_move.size(), available_space)
	
	print("[BallSortGame] Auto-moving ", move_count, " balls to ", target_tube.name)
	AudioManager.play_sfx_tap()
	is_animating = true
	
	var last_tween: Tween = null
	var moved_balls_arr: Array[Node] = []
	
	for i in range(move_count):
		var current_ball = balls_to_move[i] as BallSortBall
		moved_balls_arr.append(current_ball)
		ct.remove_top_ball()
		
		var start_global = current_ball.global_position
		var higher_hover := Vector2(0, -850)
		var hover_old_global = ct.to_global(higher_hover)
		
		target_tube.add_ball(current_ball, false, false)
		current_ball.global_position = start_global

		var hover_old_local = target_tube.to_local(hover_old_global)
		var hover_new_local = higher_hover
		var drop_target = target_tube.get_ball_stack_position(target_tube.balls.size() - 1)

		var tween := get_tree().create_tween().bind_node(current_ball)
		
		# 1. Straight UP out of original tube (slows down at the top)
		tween.tween_property(current_ball, "position", hover_old_local, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		# 2. Straight ACROSS to target tube head (smooth move)
		tween.tween_property(current_ball, "position", hover_new_local, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# 3. Straight DOWN into target tube (accelerates as it falls)
		tween.tween_property(current_ball, "position", drop_target, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		
		last_tween = tween
		if i < move_count - 1:
			await get_tree().create_timer(0.25).timeout

	# Update mystery tubes INSTANTLY so the newly exposed ball reveals itself while the top balls are animating!
	_update_mystery_tubes()

	if last_tween:
		await last_tween.finished

	history.append({"from": ct, "to": target_tube, "balls": moved_balls_arr, "key": top_key})
	total_moves += 1
	is_animating = false
	_update_moves_label()
	AudioManager.play_sfx_collide()
	
	# Check if the target tube is now complete
	if target_tube.is_filled_and_sorted():
		target_tube.trigger_paint_fill()
		AudioManager.play_sfx_success()

	_update_mystery_tubes()
	_check_win()

func _update_mystery_tubes() -> void:
	# Enable mystery mode if level >= 10
	var is_mystery_mode = (GameManager.current_level_index >= 10)
	if not is_mystery_mode: return
	
	for tube in active_tubes:
		for i in range(tube.balls.size()):
			var b = tube.balls[i] as BallSortBall
			# Top ball is always visible (index size-1). Others are hidden.
			var is_top = (i == tube.balls.size() - 1)
			if b.has_method("set_mystery"):
				b.set_mystery(not is_top)

func _check_win() -> void:
	for tube in active_tubes:
		if tube.is_empty(): continue
		if tube.balls.size() < tube.max_capacity: return
		var first_ball = tube.balls[0] as BallSortBall
		var first_key: String = first_ball.ball_key
		for node in tube.balls:
			var b = node as BallSortBall
			if b.ball_key != first_key: return
	is_game_over = true
	var stars := _calculate_stars()
	GameManager.record_stars(str(level_data.get("id", "?")), stars)
	GameManager.add_score(stars * 100)
	AudioManager.play_sfx_win()
	AdManager.show_interstitial()
	await get_tree().create_timer(0.7).timeout
	win_label.text  = "🎉 Level Complete!\n%d moves" % total_moves
	stars_label.text = "⭐".repeat(stars)
	win_panel.visible = true

func _calculate_stars() -> int:
	var par: int = level_data.get("par_moves", 999)
	if total_moves <= par:       return 3
	if total_moves <= par * 1.5: return 2
	return 1

func _update_moves_label() -> void:
	if moves_label: moves_label.text = "Moves: %d" % total_moves

func _restart() -> void:
	_load_and_setup()

func _on_next_pressed() -> void:
	GameManager.advance_level()
	SignalHub.change_scene_requested.emit(GameManager.SCENE_BALL_SORT_GAME, {})

func _on_menu_pressed() -> void:
	GameManager.go_mode_select()

func _on_restart_pressed() -> void:
	_restart()

func _on_undo_pressed() -> void:
	if is_game_over or is_animating or history.is_empty(): return
	var last       = history.pop_back()
	var from_tube: ColorTube = last.get("from")
	var to_tube:   ColorTube = last.get("to")
	
	if not from_tube or not to_tube: return
	
	var balls: Array = []
	if last.has("balls"):
		balls = last.get("balls")
	elif last.has("ball"):
		balls.append(last.get("ball"))
		
	var key: String = last.get("key")
	
	AudioManager.play_sfx_tap()
	is_animating = true
	var last_tween: Tween = null
	
	# Undo in reverse order
	for i in range(balls.size() - 1, -1, -1):
		var b = balls[i]
		to_tube.remove_top_ball()
		
		var start_global = b.global_position
		var higher_hover := Vector2(0, -850)
		var hover_old_global = to_tube.to_global(higher_hover)
		
		from_tube.add_ball(b, false, false)
		b.global_position = start_global
		b.call_deferred("apply_texture", key)
		
		var hover_old_local = from_tube.to_local(hover_old_global)
		var hover_new_local = higher_hover
		var drop_target = from_tube.get_ball_stack_position(from_tube.balls.size() - 1)

		var tween := get_tree().create_tween().bind_node(b)
		tween.tween_property(b, "position", hover_old_local, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(b, "position", hover_new_local, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(b, "position", drop_target, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		
		last_tween = tween
		if i > 0:
			await get_tree().create_timer(0.25).timeout
			
	if last_tween:
		await last_tween.finished
		
	total_moves = max(0, total_moves - 1)
	_update_moves_label()
	is_animating = false
	_update_mystery_tubes()
	_update_mystery_tubes()

func _on_add_tube_pressed() -> void:
	if is_game_over: return
	
	# Request Rewarded Ad before giving the reward
	AdManager.show_rewarded_video()
	await AdManager.rewarded_video_completed
	
	var tube := tube_scene.instantiate() as ColorTube
	tube.max_capacity = level_data.get("capacity", 4)
	tubes_container.add_child(tube)
	active_tubes.append(tube)
	_position_tubes()
	_update_shelves(active_tubes.size())
	_update_mystery_tubes()
	_update_mystery_tubes()
	AudioManager.play_sfx_collide()

func _update_shelves(num_tubes: int) -> void:
	for c in tubes_container.get_children():
		if c.name.begins_with("Shelf"):
			c.queue_free()
	var max_row_width := 850.0
	
	if num_tubes <= 4:
		var m = _get_row_metrics(num_tubes, max_row_width)
		_create_shelf(m.shelf_w, 0.0)
	else:
		var top_count := int(ceil(float(num_tubes) / 2.0))
		var bot_count := num_tubes - top_count
		
		var mt = _get_row_metrics(top_count, max_row_width)
		_create_shelf(mt.shelf_w, -280.0)
		
		var mb = _get_row_metrics(bot_count, max_row_width)
		_create_shelf(mb.shelf_w, 280.0)

func _create_shelf(width: float, center_y: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color            = Color(0.12, 0.15, 0.28, 0.95)
	style.border_width_top    = 4
	style.border_color        = Color(0.45, 0.55, 0.95)
	style.corner_radius_top_left = 8; style.corner_radius_top_right  = 8
	style.corner_radius_bottom_left = 8; style.corner_radius_bottom_right = 8
	style.shadow_size = 12; style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_offset = Vector2(0, 6)
	var shelf := Panel.new()
	shelf.name = "Shelf"
	shelf.add_theme_stylebox_override("panel", style)
	shelf.size = Vector2(width, 24)
	shelf.position = Vector2(-width / 2.0, center_y + 155)
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tubes_container.add_child(shelf)
	tubes_container.move_child(shelf, 0)
