extends Node2D
## BallSortGame — Universal ball sort game. One script for ALL game modes.
## Only balls and background change per theme. All logic is identical.
## Level JSON path is determined by GameManager.current_ball_theme.

@onready var tubes_container: Node2D  = $TubesContainer
@onready var moves_label:     Label   = $CanvasLayer/UI/Header/MovesLabel
@onready var level_label:     Label   = $CanvasLayer/UI/Header/LevelLabel
@onready var win_panel:       Control = $CanvasLayer/UI/WinPanel
@onready var result_popup:    ResultPopup = $CanvasLayer/UI/ResultPopup
@onready var add_tube_btn:    Button  = $CanvasLayer/UI/Header/AddTubeButton
@onready var restart_btn:     Button  = $CanvasLayer/UI/Header/RestartButton

var coin_balance_label: Label
var coin_header_icon: TextureRect

var tube_scene := preload("res://scenes/shared/ColorTube.tscn")
var ball_scene := preload("res://scenes/shared/BallSortBall.tscn")

var level_data:       Dictionary     = {}
var manual_sort := false
var active_tubes:     Array[ColorTube] = []
var selected_tube:    ColorTube       = null
var total_moves:      int             = 0
var is_animating:     bool            = false
var is_game_over:     bool            = false
var history:          Array[Dictionary] = []
var extra_tube_added: bool            = false
var pending_taps: Array[ColorTube] = []
var moving_balls: Array[BallSortBall] = []
var active_move_count: int = 0

const TUBE_SPACING := 240.0
const GENERATED_LEVEL_START := 200
const RETRY_COST := 20
const EXTRA_TUBE_COST := 50

var _pending_reward_action: String = ""

# Map each theme to its level JSON path
func _get_level_path() -> String:
	var theme = GameManager.current_ball_theme
	if theme == "arcade" or theme == "daily" or theme == "":
		return "res://data/levels/universal_levels.json"
	var path = "res://data/levels/%s/%s_levels.json" % [theme, theme]
	if FileAccess.file_exists(path):
		return path
	return "res://data/levels/universal_levels.json"

func _ready() -> void:
	GameManager.home_popup_pending = true
	SignalHub.tube_tapped.connect(_on_tube_tapped)
	SignalHub.game_restart.connect(_restart)
	SignalHub.level_failed.connect(_show_failure)
	AdManager.rewarded_video_completed.connect(_on_rewarded_video_completed)
	AdManager.rewarded_video_failed.connect(_on_rewarded_video_failed)
	result_popup.next_requested.connect(_on_next_pressed)
	result_popup.retry_requested.connect(_request_retry)
	result_popup.menu_requested.connect(_on_menu_pressed)
	result_popup.balance_display_changed.connect(_set_coin_header_display)
	result_popup.move_to_front()
	_create_coin_header()
	if has_node("BackgroundCanvasLayer/Background"):
		GameManager.apply_theme_background($BackgroundCanvasLayer/Background)
	win_panel.visible = false
	result_popup.hide()
	AdManager.hide_banner()
	AudioManager.update_theme_audio()
	call_deferred("_load_and_setup")

func _load_and_setup() -> void:
	var path = _get_level_path()
	manual_sort = GameManager.current_level_index >= GENERATED_LEVEL_START
	level_data = LevelLoader.get_level(path, GameManager.current_level_index)
	if level_data.is_empty():
		push_error("BallSortGame: No level data at: " + path)
		return
	_setup_level()

func _setup_level() -> void:
	total_moves = 0; is_game_over = false; is_animating = false
	selected_tube = null
	history.clear()
	pending_taps.clear()
	moving_balls.clear()
	active_move_count = 0
	extra_tube_added = false
	if add_tube_btn: add_tube_btn.disabled = false
	win_panel.visible = false
	result_popup.hide()
	_update_coin_header()
	_refresh_purchase_buttons()
	for c in tubes_container.get_children(): c.queue_free()
	active_tubes.clear()
	_update_moves_label()
	if manual_sort:
		moves_label.text = "Tap a source, then a tube"

	# Apply themed background
	if has_node("BackgroundCanvasLayer/Background"):
		GameManager.apply_theme_background($BackgroundCanvasLayer/Background)

	if level_label:
		if GameManager.current_ball_theme == "daily":
			level_label.text = "Daily Challenge"
			level_label.add_theme_font_size_override("font_size", 48)
		elif GameManager.current_ball_theme == "arcade":
			level_label.text = "Arcade %d" % (GameManager.current_level_index - 199)
		else:
			level_label.text = "Level %d" % (GameManager.current_level_index + 1)

	var ball_names:  Array = level_data.get("colors", ["red", "blue", "green"])
	var num_colors:  int   = ball_names.size()
	var num_empty:   int   = level_data.get("empty", level_data.get("empty_tubes", 2))
	var capacity:    int   = level_data.get("capacity", 4)
	
	# Every 5th level (indices 4, 9, 14, 19...), trigger "Tall Tube" Mode!
	# The user requested 4 tall tubes with 1 empty, so 3 full + 1 empty = 4 total.
	if (GameManager.current_level_index + 1) % 5 == 0 and (GameManager.current_ball_theme != "daily" or GameManager.current_level_index >= 10):
		num_colors = 3
		num_empty = 1
		capacity = 6
		# We must use the theme's colors from the JSON to avoid breaking themes
		var available_colors = level_data.get("colors", ["red", "blue", "green", "yellow", "purple"]).duplicate()
		if GameManager.current_ball_theme == "daily":
			var color_rng := RandomNumberGenerator.new()
			color_rng.seed = GameManager.get_daily_seed()
			for i in range(available_colors.size() - 1, 0, -1):
				var j := color_rng.randi_range(0, i)
				var color = available_colors[i]
				available_colors[i] = available_colors[j]
				available_colors[j] = color
		else:
			var color_rng := RandomNumberGenerator.new()
			color_rng.seed = hash("%s:%d" % [GameManager.current_ball_theme, GameManager.current_level_index])
			for i in range(available_colors.size() - 1, 0, -1):
				var j := color_rng.randi_range(0, i)
				var color = available_colors[i]
				available_colors[i] = available_colors[j]
				available_colors[j] = color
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
			
		var shuffle_moves = 50 + int(mini(GameManager.current_level_index, GENERATED_LEVEL_START) / 3) * 20
		shuffle_moves = min(shuffle_moves, 250) # Cap complexity to prevent infinite generation time
		
		var daily_rng := RandomNumberGenerator.new()
		daily_rng.seed = GameManager.get_daily_seed() if GameManager.current_ball_theme == "daily" else hash("%s:%d" % [GameManager.current_ball_theme, GameManager.current_level_index])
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
							if manual_sort and t_to.size() == capacity - 1 and t_to.count(t_from[-1]) == t_to.size():
								continue
							valid_moves.append({"from": from_idx, "to": to_idx})
							
			if valid_moves.size() > 0:
				var move = valid_moves[daily_rng.randi_range(0, valid_moves.size() - 1)]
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
	_arm_bomb_obstacle()
	if AdManager != null and AdManager.has_method("set_gameplay_active"):
		AdManager.set_gameplay_active(true)
	_update_shelves(active_tubes.size())
	_update_mystery_tubes()
	_update_mystery_tubes()

func _get_row_metrics(count: int, max_w: float) -> Dictionary:
	var min_gap := 24.0
	var base_width := 378.0 * 1.12
	if count <= 0: return {"scale": 0.48, "spacing": 0.0, "total_w": 0.0, "shelf_w": 0.0}
	
	var ideal_width = (max_w - float(count - 1) * min_gap) / float(count)
	var difficulty := _board_difficulty()
	var preferred_scale := lerpf(0.48, 0.30, difficulty)
	var scale_factor := minf(preferred_scale, ideal_width / base_width)
	
	var physical_w = base_width * scale_factor
	var max_possible_spacing = 0.0
	if count > 1:
		max_possible_spacing = (max_w - physical_w) / float(count - 1)
		
	var compact_spacing := minf(TUBE_SPACING, max_possible_spacing)
	var spacing := lerpf(compact_spacing, max_possible_spacing, difficulty)
	var total_w = float(count - 1) * spacing
	var shelf_w = total_w + physical_w + 60.0
	
	return {"scale": scale_factor, "spacing": spacing, "total_w": total_w, "shelf_w": shelf_w}

func _board_rows(tube_count: int) -> Array[int]:
	var row_count := 1 if tube_count <= 4 else (2 if tube_count <= 8 else 3)
	var rows: Array[int] = []
	for row in range(row_count):
		rows.append(int(tube_count / row_count) + (1 if row < tube_count % row_count else 0))
	return rows

func _board_difficulty() -> float:
	return clampf(float(GameManager.current_level_index) / 100.0, 0.0, 1.0)

func _row_y(index: int, row_count: int) -> float:
	var compact_gap := 475.0 if row_count == 3 else 560.0
	var spread_gap := 530.0 if row_count == 3 else 700.0
	var gap := lerpf(compact_gap, spread_gap, _board_difficulty())
	return (float(index) - (row_count - 1) * 0.5) * gap

func _position_tubes() -> void:
	var rows := _board_rows(active_tubes.size())
	var tube_index := 0
	tubes_container.position.y = 210.0 if rows.size() == 3 else 330.0
	for row_index in range(rows.size()):
		var metrics := _get_row_metrics(rows[row_index], 950.0)
		for column in range(rows[row_index]):
			var tube := active_tubes[tube_index]
			tube.scale = Vector2.ONE * float(metrics.scale)
			tube.position = Vector2(-float(metrics.total_w) * 0.5 + column * float(metrics.spacing), _row_y(row_index, rows.size()))
			tube_index += 1

func _manual_target(tapped: ColorTube) -> ColorTube:
	if is_animating:
		return null
	if selected_tube == tapped:
		selected_tube.modulate = Color.WHITE
		selected_tube = null
		return null
	if selected_tube != null and not tapped.is_full():
		var source_ball := selected_tube.balls[-1] as BallSortBall
		if tapped.is_empty() or (tapped.balls[-1] as BallSortBall).ball_key == source_ball.ball_key:
			return tapped
	if not tapped.is_empty() and not tapped.is_paint_filled:
		if selected_tube != null:
			selected_tube.modulate = Color.WHITE
		selected_tube = tapped
		selected_tube.modulate = Color(1.22, 1.22, 0.75)
		AudioManager.play_sfx_tap()
	return null

func _on_tube_tapped(tube: Node) -> void:
	print("[BallSortGame] Tapped tube: ", tube.name, " is_animating: ", is_animating)
	if is_game_over: return
	var ct := tube as ColorTube
	if ct == null or ct not in active_tubes: return
	var chosen_target: ColorTube
	if manual_sort:
		chosen_target = _manual_target(ct)
		if chosen_target == null:
			return
		ct = selected_tube
		selected_tube.modulate = Color.WHITE
		selected_tube = null
	elif ct.is_paint_filled or ct.is_empty():
		return

	var top_ball = ct.balls[-1] as BallSortBall
	if top_ball != null and top_ball.is_locked_obstacle():
		AudioManager.play_sfx_collide()
		return
	if top_ball in moving_balls:
		if pending_taps.size() < 8:
			pending_taps.append(ct)
		return
	var top_key: String = top_ball.ball_key
	
	# Find best target tube: prioritize matching color, then empty tube
	var target_tube: ColorTube = chosen_target
	var empty_tube: ColorTube = null

	for other in active_tubes:
		if chosen_target != null: break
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
		AudioManager.play_sfx_invalid()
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
	var move_count := mini(balls_to_move.size(), available_space)
	if manual_sort:
		move_count = mini(1, move_count)
	if move_count == 0:
		ct.shake()
		AudioManager.play_sfx_invalid()
		return
	AudioManager.play_sfx_tap()
	
	print("[BallSortGame] Auto-moving ", move_count, " balls to ", target_tube.name)
	active_move_count += 1
	is_animating = true
	
	var last_tween: Tween = null
	var moved_balls_arr: Array[Node] = []
	
	for i in range(move_count):
		var current_ball = balls_to_move[i] as BallSortBall
		moved_balls_arr.append(current_ball)
		moving_balls.append(current_ball)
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
		if i > 0:
			tween.tween_interval(float(i) * 0.25)
		
		# 1. Straight UP out of original tube + gentle tube tilt toward target
		var rest_scale: Vector2 = current_ball.scale
		var tilt_dir := 1.0 if target_tube.global_position.x >= ct.global_position.x else -1.0
		if i == 0:
			var tilt_tween := get_tree().create_tween().bind_node(ct)
			tilt_tween.tween_property(ct, "rotation", tilt_dir * 0.22, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tilt_tween.tween_interval(0.28)
			tilt_tween.tween_property(ct, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(current_ball, "position", hover_old_local, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(current_ball, "scale", rest_scale * Vector2(1.14, 0.88), 0.12)
		tween.tween_callback(AudioManager.play_sfx_move)
		# 2. Straight ACROSS to target tube head (smooth move)
		tween.tween_property(current_ball, "position", hover_new_local, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(current_ball, "scale", rest_scale * Vector2(0.92, 1.12), 0.15)
		# 3. Straight DOWN into target tube (accelerates as it falls + settle bounce)
		tween.tween_property(current_ball, "position", drop_target, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_property(current_ball, "scale", rest_scale * Vector2(1.12, 0.88), 0.06)
		tween.tween_property(current_ball, "scale", rest_scale, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
		last_tween = tween

	history.append({"from": ct, "to": target_tube, "balls": moved_balls_arr, "key": top_key})
	total_moves += 1
	_update_moves_label()

	# Update mystery tubes INSTANTLY so the newly exposed ball reveals itself while the top balls are animating!
	_update_mystery_tubes()

	if last_tween:
		await last_tween.finished

	for ball in moved_balls_arr:
		moving_balls.erase(ball)
	active_move_count -= 1
	is_animating = active_move_count > 0
	# Check if the target tube is now complete
	if target_tube.is_filled_and_sorted():
		for b in target_tube.balls:
			if b is BallSortBall and b.is_bomb:
				b.defuse_bomb()
		target_tube.trigger_paint_fill()
		AudioManager.play_sfx_success()
	else:
		AudioManager.play_sfx_collide()

	# Tick obstacle timers (Sleep & exposed Chain balls)
	for t in active_tubes:
		if t.balls.is_empty():
			continue
		for b in t.balls:
			if b is BallSortBall and b.is_sleeping:
				b.sleep_moves_left -= 1
				if b.sleep_moves_left <= 0:
					b.wake_up()
		var exposed := t.balls[-1] as BallSortBall
		if exposed != null and exposed.is_chained:
			exposed.chain_moves_left -= 1
			if exposed.chain_moves_left <= 0:
				exposed.unlock_chain()

	_update_mystery_tubes()
	_drain_pending_taps()
	if not is_animating:
		_check_win()
		if not is_game_over:
			_check_deadlock()

func _drain_pending_taps() -> void:
	var queued_count := pending_taps.size()
	for i in range(queued_count):
		var tube: ColorTube = pending_taps.pop_front()
		if is_instance_valid(tube) and tube in active_tubes:
			_on_tube_tapped(tube)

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
	var is_daily := GameManager.current_ball_theme == "daily"
	var first_daily_completion := true
	if is_daily:
		first_daily_completion = GameManager.complete_daily_challenge()
		GameManager.record_stars("daily:%s:%d" % [GameManager.daily_challenge_date, GameManager.daily_challenge_number], stars)
	else:
		var level_key := "%s:%d" % [GameManager.current_ball_theme, GameManager.current_level_index]
		first_daily_completion = not GameManager.level_stars.has(level_key)
		GameManager.record_stars(level_key, stars)
	if first_daily_completion:
		GameManager.add_score(stars * 100)
	var reward := stars * 25 if first_daily_completion else 0
	var old_balance := GameManager.coins
	if reward > 0:
		GameManager.add_coins(reward)
	_set_coin_header_display(old_balance)
	_refresh_purchase_buttons()
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree():
		AudioManager.play_sfx_win()
		result_popup.show_complete(stars, total_moves, reward, GameManager.coins, coin_header_icon, is_daily)

func _check_deadlock() -> void:
	for source in active_tubes:
		if source.is_empty() or source.is_paint_filled:
			continue
		var source_key: String = (source.balls[-1] as BallSortBall).ball_key
		for target in active_tubes:
			if target == source or target.is_full():
				continue
			if target.is_empty() or (target.balls[-1] as BallSortBall).ball_key == source_key:
				return
	SignalHub.level_failed.emit()

func _show_failure() -> void:
	if is_game_over:
		return
	is_game_over = true
	if AdManager != null and AdManager.has_method("set_gameplay_active"):
		AdManager.set_gameplay_active(false)
	AudioManager.play_sfx_fail()
	result_popup.show_failed(total_moves, GameManager.coins, RETRY_COST)

func _arm_bomb_obstacle() -> void:
	if GameManager.current_level_index < 2:
		return
	var candidates: Array[BallSortBall] = []
	for tube in active_tubes:
		var ct := tube as ColorTube
		if ct == null or ct.is_empty() or ct.is_filled_and_sorted():
			continue
		for node in ct.balls:
			var b := node as BallSortBall
			if b != null and not b.is_mystery:
				candidates.append(b)
	if candidates.is_empty():
		return
	var chosen := candidates[0]
	var seconds := clampf(35.0 - float(GameManager.current_level_index) * 0.5, 18.0, 35.0)
	chosen.set_bomb(seconds)
	if not chosen.bomb_timer_expired.is_connected(_on_bomb_exploded):
		chosen.bomb_timer_expired.connect(_on_bomb_exploded)

func _on_bomb_exploded(ball: BallSortBall) -> void:
	if is_game_over:
		return
	is_game_over = true
	if AdManager != null and AdManager.has_method("set_gameplay_active"):
		AdManager.set_gameplay_active(false)
	AudioManager.play_sfx_fail()
	var parent_tube := ball.get_parent() as ColorTube
	if parent_tube != null and parent_tube.has_method("break_tube_explosion"):
		parent_tube.break_tube_explosion(ball.global_position)
	await get_tree().create_timer(0.75).timeout
	if is_inside_tree():
		result_popup.show_failed(total_moves, GameManager.coins, RETRY_COST)

func _create_coin_header() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(34, 177)
	panel.custom_minimum_size = Vector2(176, 68)
	panel.z_index = 10
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#212955")
	style.border_color = Color("#e6ac48")
	style.set_border_width_all(4)
	style.set_corner_radius_all(24)
	panel.add_theme_stylebox_override("panel", style)
	$CanvasLayer/UI/Header.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	coin_header_icon = TextureRect.new()
	coin_header_icon.texture = preload("res://assets/ui/reward-coin.png")
	coin_header_icon.custom_minimum_size = Vector2(48, 48)
	coin_header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(coin_header_icon)
	coin_balance_label = Label.new()
	coin_balance_label.add_theme_font_override("font", preload("res://assets/fonts/LilitaOne-Regular.ttf"))
	coin_balance_label.add_theme_font_size_override("font_size", 31)
	coin_balance_label.add_theme_color_override("font_color", Color("#ffe4a1"))
	row.add_child(coin_balance_label)
	_update_coin_header()

func _update_coin_header() -> void:
	_set_coin_header_display(GameManager.coins)

func _set_coin_header_display(value: int) -> void:
	if coin_balance_label:
		coin_balance_label.text = str(value)

func _refresh_purchase_buttons() -> void:
	if restart_btn:
		restart_btn.text = "RETRY: %d" % RETRY_COST if GameManager.coins >= RETRY_COST else ("RETRY: AD" if AdManager.ADS_ENABLED else "RETRY")
	if add_tube_btn:
		add_tube_btn.visible = AdManager.ADS_ENABLED or GameManager.coins >= EXTRA_TUBE_COST or extra_tube_added
		if extra_tube_added:
			add_tube_btn.text = "EXTRA TUBE ADDED"
			add_tube_btn.disabled = true
		else:
			add_tube_btn.text = "ADD TUBE: %d COINS" % EXTRA_TUBE_COST if GameManager.coins >= EXTRA_TUBE_COST else "WATCH AD: +1 TUBE"

func _request_retry() -> void:
	if is_animating or _pending_reward_action != "":
		return
	if GameManager.coins >= RETRY_COST:
		GameManager.add_coins(-RETRY_COST)
		_update_coin_header()
		_restart()
		return
	if not AdManager.ADS_ENABLED:
		_restart()
		return
	_pending_reward_action = "retry"
	if not AdManager.show_rewarded_video():
		_pending_reward_action = ""
		if result_popup.visible:
			result_popup.show_notice("Ad not ready. Try again shortly.")
		else:
			restart_btn.text = "AD NOT READY"

func _on_rewarded_video_completed() -> void:
	var action := _pending_reward_action
	_pending_reward_action = ""
	if action == "retry":
		_restart()
	elif action == "tube":
		_grant_extra_tube()

func _on_rewarded_video_failed() -> void:
	var action := _pending_reward_action
	_pending_reward_action = ""
	if action == "retry":
		if result_popup.visible:
			result_popup.show_notice("Ad not completed. Try again.")
		else:
			restart_btn.text = "AD NOT COMPLETED"
	elif action == "tube":
		add_tube_btn.text = "AD NOT COMPLETED • RETRY"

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
	if GameManager.current_ball_theme == "daily":
		GameManager.start_next_daily_challenge()
		return

	var next_num := (GameManager.current_level_index - 198 if GameManager.current_ball_theme == "arcade" else GameManager.current_level_index + 2)
	var needs_coins := GameManager.coins < GameManager.LEVEL_UNLOCK_COST
	var overlay := ColorRect.new()
	overlay.color = Color(0.02, 0.03, 0.08, 0.72)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	$CanvasLayer/UI.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.24, 0.98)
	sb.border_color = Color(0.35, 0.78, 0.98, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	var game_font: Font = preload("res://assets/fonts/LilitaOne-Regular.ttf")
	var title_lbl := Label.new()
	title_lbl.text = "UNLOCK NEXT LEVEL"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", game_font)
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(title_lbl)

	var body_lbl := Label.new()
	body_lbl.text = "Unlock Level %d for %d coins?\nYou have %d coins." % [next_num, GameManager.LEVEL_UNLOCK_COST, GameManager.coins]
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_override("font", game_font)
	body_lbl.add_theme_font_size_override("font_size", 30)
	body_lbl.add_theme_color_override("font_color", Color(0.85, 0.90, 1.0))
	vbox.add_child(body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.custom_minimum_size = Vector2(220, 72)
	cancel_btn.add_theme_font_override("font", game_font)
	cancel_btn.add_theme_font_size_override("font_size", 34)
	var cancel_sb := StyleBoxFlat.new()
	cancel_sb.bg_color = Color(0.22, 0.26, 0.44)
	cancel_sb.set_corner_radius_all(14)
	cancel_btn.add_theme_stylebox_override("normal", cancel_sb)
	cancel_btn.pressed.connect(overlay.queue_free)
	btn_row.add_child(cancel_btn)

	var ok_btn := Button.new()
	ok_btn.text = "COIN STORE" if needs_coins else "UNLOCK"
	ok_btn.custom_minimum_size = Vector2(240, 72)
	ok_btn.add_theme_font_override("font", game_font)
	ok_btn.add_theme_font_size_override("font_size", 34)
	var ok_sb := StyleBoxFlat.new()
	ok_sb.bg_color = Color(0.98, 0.72, 0.20)
	ok_sb.set_corner_radius_all(14)
	ok_btn.add_theme_stylebox_override("normal", ok_sb)
	ok_btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.14))
	ok_btn.pressed.connect(func():
		overlay.queue_free()
		if needs_coins:
			GameManager.open_unlock_store()
		elif GameManager.advance_level():
			SignalHub.change_scene_requested.emit(GameManager.SCENE_BALL_SORT_GAME, {})
		else:
			result_popup.show_notice("Could not save your unlock. Try again.")
	)
	btn_row.add_child(ok_btn)

func _on_menu_pressed() -> void:
	GameManager.go_mode_select()

func _on_restart_pressed() -> void:
	_request_retry()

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
	if is_game_over or is_animating or extra_tube_added or _pending_reward_action != "": return
	if GameManager.coins >= EXTRA_TUBE_COST:
		GameManager.add_coins(-EXTRA_TUBE_COST)
		_update_coin_header()
		_grant_extra_tube()
		return
	if not AdManager.ADS_ENABLED:
		return
	_pending_reward_action = "tube"
	if not AdManager.show_rewarded_video():
		_pending_reward_action = ""
		add_tube_btn.text = "AD NOT READY • TRY LATER"

func _grant_extra_tube() -> void:
	if is_game_over or extra_tube_added: return
	extra_tube_added = true
	var tube := tube_scene.instantiate() as ColorTube
	tube.setup_capacity(active_tubes[0].max_capacity if not active_tubes.is_empty() else int(level_data.get("capacity", 4)))
	tubes_container.add_child(tube)
	active_tubes.append(tube)
	_position_tubes()
	_update_shelves(active_tubes.size())
	_update_mystery_tubes()
	_update_mystery_tubes()
	AudioManager.play_sfx_collide()
	_refresh_purchase_buttons()

func _update_shelves(num_tubes: int) -> void:
	for child in tubes_container.get_children():
		if child.name.begins_with("Shelf"):
			child.queue_free()
	var rows := _board_rows(num_tubes)
	for index in range(rows.size()):
		var metrics := _get_row_metrics(rows[index], 950.0)
		_create_shelf(metrics.shelf_w, _row_y(index, rows.size()))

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
