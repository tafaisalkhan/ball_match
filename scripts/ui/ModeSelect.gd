extends Control
## ModeSelect — Compact horizontal scrollable card menu centered on screen.

@onready var scroll: ScrollContainer = $VBoxContainer/ScrollContainer
@onready var hbox: HBoxContainer = $VBoxContainer/ScrollContainer/HBoxContainer

var modes = [
	{"id": "standard", "name": "Standard Sort"},
	{"id": "season", "name": "Season Sort"},
	{"id": "animal", "name": "Animal Sort"},
	{"id": "planets", "name": "Planets Sort"},
	{"id": "misc", "name": "Misc Sort"},
	{"id": "sports", "name": "Sport Ball"}
]

var _touch_start_x: float = 0.0
var _touch_start_time: int = 0
var _tapped_mode_id: String = ""
var _pending_unlock_id: String = ""
const TAP_MAX_DISTANCE := 20.0

func _ready() -> void:
	# Check if all other modes are started
	var all_completed = true
	for m in modes:
		if GameManager.saved_levels.get(m["id"], 0) == 0:
			all_completed = false
			break
	if all_completed:
		var has_arcade = false
		for m in modes:
			if m["id"] == "arcade": has_arcade = true
		if not has_arcade:
			modes.append({"id": "arcade", "name": "Arcade Mode"})

	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()
	AudioManager.play_menu_bgm()
	AdManager.rewarded_video_completed.connect(_on_reward_earned)
	AdManager.rewarded_video_failed.connect(_on_reward_failed)
	_build_menu()

func _exit_tree() -> void:
	if AdManager.rewarded_video_completed.is_connected(_on_reward_earned):
		AdManager.rewarded_video_completed.disconnect(_on_reward_earned)
	if AdManager.rewarded_video_failed.is_connected(_on_reward_failed):
		AdManager.rewarded_video_failed.disconnect(_on_reward_failed)

func _build_menu() -> void:
	for child in hbox.get_children():
		child.queue_free()

	var font = preload("res://assets/fonts/LilitaOne-Regular.ttf")

	var pad_left = Control.new()
	pad_left.custom_minimum_size = Vector2(30, 0)
	hbox.add_child(pad_left)

	for mode in modes:
		var card = Control.new()
		card.custom_minimum_size = Vector2(340, 560)
		card.mouse_filter = Control.MOUSE_FILTER_PASS

		var panel_bg = Panel.new()
		panel_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.1, 0.25, 0.85)
		style.set_corner_radius_all(24)
		style.set_content_margin_all(20)
		style.border_width_bottom = 3
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_color = Color(0.4, 0.3, 0.7, 0.4)
		panel_bg.add_theme_stylebox_override("panel", style)
		panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(panel_bg)

		var vbox = VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.set_offset(SIDE_LEFT, 20)
		vbox.set_offset(SIDE_RIGHT, -20)
		vbox.set_offset(SIDE_TOP, 25)
		vbox.set_offset(SIDE_BOTTOM, -25)
		vbox.add_theme_constant_override("separation", 20)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vbox)

		var tex_rect = TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(180, 180)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex = _get_random_texture(mode["id"])
		if tex:
			tex_rect.texture = tex
		vbox.add_child(tex_rect)

		var name_label = Label.new()
		name_label.text = mode["name"]
		name_label.add_theme_font_override("font", font)
		name_label.add_theme_font_size_override("font_size", 36)
		name_label.add_theme_color_override("font_color", Color(1, 1, 1))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(name_label)

		var saved_level = GameManager.saved_levels.get(mode["id"], 0)
		var progress_label = Label.new()
		progress_label.text = "Level %d" % (saved_level + 1)
		progress_label.add_theme_font_override("font", font)
		progress_label.add_theme_font_size_override("font_size", 24)
		progress_label.add_theme_color_override("font_color", Color(0.6, 0.75, 1.0, 0.6))
		progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(progress_label)

		var is_unlocked = mode["id"] in GameManager.unlocked_modes

		var play_label = Label.new()
		if is_unlocked:
			play_label.text = "▶  TAP TO PLAY"
			play_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3, 0.8))
		else:
			play_label.text = "🔒 WATCH AD TO UNLOCK"
			play_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4, 0.8))
			tex_rect.modulate = Color(0.5, 0.5, 0.5, 0.8)

		play_label.add_theme_font_override("font", font)
		play_label.add_theme_font_size_override("font_size", 22)
		play_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(play_label)

		card.set_meta("mode_id", mode["id"])
		hbox.add_child(card)

	var pad_right = Control.new()
	pad_right.custom_minimum_size = Vector2(30, 0)
	hbox.add_child(pad_right)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_start_x = event.position.x
			_touch_start_time = Time.get_ticks_msec()
			_tapped_mode_id = _get_mode_at(event.position)
		else:
			var dist = abs(event.position.x - _touch_start_x)
			var elapsed = Time.get_ticks_msec() - _touch_start_time
			if dist < TAP_MAX_DISTANCE and elapsed < 400 and _tapped_mode_id != "":
				_on_mode_pressed(_tapped_mode_id)
			_tapped_mode_id = ""

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_touch_start_x = event.position.x
				_touch_start_time = Time.get_ticks_msec()
				_tapped_mode_id = _get_mode_at(event.position)
			else:
				var dist = abs(event.position.x - _touch_start_x)
				var elapsed = Time.get_ticks_msec() - _touch_start_time
				if dist < TAP_MAX_DISTANCE and elapsed < 400 and _tapped_mode_id != "":
					_on_mode_pressed(_tapped_mode_id)
				_tapped_mode_id = ""

func _get_mode_at(screen_pos: Vector2) -> String:
	for child in hbox.get_children():
		if not child.has_meta("mode_id"):
			continue
		var rect = child.get_global_rect()
		if rect.has_point(screen_pos):
			return child.get_meta("mode_id")
	return ""

func _get_random_texture(theme: String) -> Texture2D:
	var path = ""
	if theme == "standard":
		var keys = ["red", "blue", "green", "yellow", "purple", "orange", "pink", "cyan"]
		var k = keys[randi() % keys.size()]
		path = "res://assets/balls/standard/%s.png" % k
		if not ResourceLoader.exists(path):
			path = "res://assets/balls/ball.png"
	else:
		var n = (randi() % 5) + 1
		if theme == "season": path = "res://assets/balls/season/season_ball%d.png" % n
		elif theme == "planets": path = "res://assets/balls/planets/plants_ball%d.png" % n
		elif theme == "misc": path = "res://assets/balls/misc/misc_ball%d.png" % n
		elif theme == "sports": path = "res://assets/balls/sports/game_ball%d.png" % n
		elif theme == "animal": path = "res://assets/balls/animals/animal_ball%d.png" % n

	if ResourceLoader.exists(path):
		return load(path)
	return load("res://assets/balls/ball.png")

func _on_reward_earned() -> void:
	if _pending_unlock_id != "":
		GameManager.unlock_mode(_pending_unlock_id)
		var unlocked_id = _pending_unlock_id
		_pending_unlock_id = ""
		_build_menu()
		GameManager.start_theme_game(unlocked_id)

func _on_reward_failed() -> void:
	_pending_unlock_id = ""
	_show_ad_unavailable()

func _show_ad_unavailable() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Ad unavailable"
	dialog.dialog_text = "The reward ad is not ready. Please try again later."
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func _on_mode_pressed(id: String) -> void:
	if id in GameManager.unlocked_modes:
		GameManager.start_theme_game(id)
	else:
		if _pending_unlock_id != "":
			return
		_pending_unlock_id = id
		if not AdManager.show_rewarded_video():
			_pending_unlock_id = ""
			_show_ad_unavailable()

func _on_back_pressed() -> void:
	GameManager.go_main_menu()





