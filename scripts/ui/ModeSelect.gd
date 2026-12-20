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
	{"id": "sports", "name": "Sport Ball"},
	{"id": "arcade", "name": "Endless Arcade"}
]

var _touch_start_x: float = 0.0
var _touch_start_time: int = 0
var _tapped_mode_id: String = ""
var _unlock_dialog: Control
const TAP_MAX_DISTANCE := 20.0

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()
	AudioManager.play_menu_bgm()
	_build_menu()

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

		var saved_level = int(GameManager.saved_levels.get(mode["id"], 200 if mode["id"] == "arcade" else 0))
		var progress_label = Label.new()
		progress_label.text = "Puzzle %d" % (saved_level - 199) if mode["id"] == "arcade" else "Level %d" % (saved_level + 1)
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
			play_label.text = "UNLOCK FOR %d COINS" % GameManager.MODE_UNLOCK_COST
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
	if theme == "standard" or theme == "arcade":
		var keys = ["red", "blue", "green", "yellow", "purple", "orange", "pink", "cyan"]
		var k = keys[randi() % keys.size()]
		path = "res://assets/balls/standard/%s.png" % k
		if not ResourceLoader.exists(path):
			path = "res://assets/balls/standard/red.png"
	else:
		var n = (randi() % 5) + 1
		if theme == "season": path = "res://assets/balls/season/season_ball%d.png" % n
		elif theme == "planets": path = "res://assets/balls/planets/plants_ball%d.png" % n
		elif theme == "misc": path = "res://assets/balls/misc/misc_ball%d.png" % n
		elif theme == "sports": path = "res://assets/balls/sports/game_ball%d.png" % n
		elif theme == "animal": path = "res://assets/balls/animals/animal_ball%d.png" % n

	if ResourceLoader.exists(path):
		return load(path)
	return load("res://assets/balls/standard/red.png")

func _on_mode_pressed(id: String) -> void:
	if id in GameManager.unlocked_modes:
		GameManager.start_theme_game(id)
		return
	if is_instance_valid(_unlock_dialog):
		return
	var needs_coins := GameManager.coins < GameManager.MODE_UNLOCK_COST
	var overlay := ColorRect.new()
	overlay.color = Color(0.03, 0.04, 0.10, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 60
	add_child(overlay)
	_unlock_dialog = overlay

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181e3a")
	style.border_color = Color("#d4af37")
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	card.add_child(vbox)

	var game_font: Font = load("res://assets/fonts/LilitaOne-Regular.ttf") as Font if ResourceLoader.exists("res://assets/fonts/LilitaOne-Regular.ttf") else null

	var title_lbl := Label.new()
	title_lbl.text = "UNLOCK MODE"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if game_font != null:
		title_lbl.add_theme_font_override("font", game_font)
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", Color("#ffe082"))
	vbox.add_child(title_lbl)

	var msg_lbl := Label.new()
	msg_lbl.text = "Unlock permanently for %d coins?\nYour balance: %d coins" % [GameManager.MODE_UNLOCK_COST, GameManager.coins]
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if game_font != null:
		msg_lbl.add_theme_font_override("font", game_font)
	msg_lbl.add_theme_font_size_override("font_size", 24)
	msg_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(msg_lbl)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	vbox.add_child(actions)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(180, 60)
	if game_font != null:
		cancel_btn.add_theme_font_override("font", game_font)
	cancel_btn.add_theme_font_size_override("font_size", 24)
	cancel_btn.pressed.connect(func():
		overlay.queue_free()
		_unlock_dialog = null
	)
	actions.add_child(cancel_btn)

	var ok_btn := Button.new()
	ok_btn.text = "Coin Store" if needs_coins else "Unlock"
	ok_btn.custom_minimum_size = Vector2(220, 60)
	if game_font != null:
		ok_btn.add_theme_font_override("font", game_font)
	ok_btn.add_theme_font_size_override("font_size", 24)
	var ok_style := StyleBoxFlat.new()
	ok_style.bg_color = Color("#714abb")
	ok_style.set_corner_radius_all(14)
	ok_btn.add_theme_stylebox_override("normal", ok_style)
	ok_btn.pressed.connect(func():
		overlay.queue_free()
		_unlock_dialog = null
		if needs_coins:
			GameManager.open_unlock_store(id)
		elif GameManager.buy_mode(id):
			GameManager.start_theme_game(id)
	)
	actions.add_child(ok_btn)

	if needs_coins and AdManager.get("_rewarded_ad") != null:
		var ad_btn := Button.new()
		ad_btn.text = "Watch Ad · +50 Coins"
		ad_btn.custom_minimum_size = Vector2(320, 56)
		if game_font != null:
			ad_btn.add_theme_font_override("font", game_font)
		ad_btn.add_theme_font_size_override("font_size", 22)
		var ad_style := StyleBoxFlat.new()
		ad_style.bg_color = Color("#1f7a5a")
		ad_style.set_corner_radius_all(14)
		ad_btn.add_theme_stylebox_override("normal", ad_style)
		ad_btn.pressed.connect(func():
			overlay.queue_free()
			_unlock_dialog = null
			if AdManager.show_rewarded_video():
				AdManager.rewarded_video_completed.connect(func():
					GameManager.add_coins(50)
					_on_mode_pressed(id)
				, CONNECT_ONE_SHOT)
		)
		vbox.add_child(ad_btn)

func _on_back_pressed() -> void:
	GameManager.go_main_menu()
