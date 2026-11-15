extends Control

const DISPLAY_FONT: Font = preload("res://assets/fonts/LilitaOne-Regular.ttf")
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WEEKDAYS := ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

var _shown_year: int
var _shown_month: int
var _month_title: Label
var _day_grid: GridContainer
var _status: Label
var _play_button: Button

func _ready() -> void:
	var today := Time.get_date_dict_from_system()
	_shown_year = int(today.year)
	_shown_month = int(today.month)
	_build_ui()
	_refresh_calendar()
	AdManager.show_banner()
	AudioManager.play_menu_bgm()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("#101839")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 110)
	margin.add_theme_constant_override("margin_bottom", 110)
	add_child(margin)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 32)
	margin.add_child(column)

	var title := _label("DAILY CHALLENGE", 68, Color.WHITE)
	column.add_child(title)
	column.add_child(_label("Complete a puzzle to mark the day", 31, Color("#bac9e9")))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("#1c2854"), Color("#617dc7"), 32))
	column.add_child(card)
	var card_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		card_margin.add_theme_constant_override("margin_" + side, 26)
	card.add_child(card_margin)
	var card_column := VBoxContainer.new()
	card_column.add_theme_constant_override("separation", 22)
	card_margin.add_child(card_column)

	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 14)
	card_column.add_child(navigation)
	var previous := _button("‹", 55, Color("#31437c"), Color("#6889d1"))
	previous.custom_minimum_size = Vector2(110, 90)
	previous.pressed.connect(func(): _change_month(-1))
	navigation.add_child(previous)
	_month_title = _label("", 44, Color.WHITE)
	_month_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(_month_title)
	var next := _button("›", 55, Color("#31437c"), Color("#6889d1"))
	next.custom_minimum_size = Vector2(110, 90)
	next.pressed.connect(func(): _change_month(1))
	navigation.add_child(next)

	var weekdays := HBoxContainer.new()
	card_column.add_child(weekdays)
	for weekday in WEEKDAYS:
		var heading := _label(weekday, 25, Color("#8eade0"))
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		weekdays.add_child(heading)

	_day_grid = GridContainer.new()
	_day_grid.columns = 7
	_day_grid.add_theme_constant_override("h_separation", 8)
	_day_grid.add_theme_constant_override("v_separation", 8)
	card_column.add_child(_day_grid)

	_status = _label("", 35, Color("#b9eaff"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	column.add_child(_label("Gold = today   •   Green = completed", 27, Color("#a7b4d4")))

	_play_button = _button("PLAY TODAY'S CHALLENGE", 43, Color("#e6a33b"), Color("#ffe4a1"))
	_play_button.custom_minimum_size.y = 112
	_play_button.pressed.connect(func(): GameManager.start_theme_game("daily"))
	column.add_child(_play_button)
	var back := _button("BACK TO MENU", 35, Color("#30406f"), Color("#647db6"))
	back.custom_minimum_size.y = 88
	back.pressed.connect(func(): GameManager.go_main_menu())
	column.add_child(back)

func _refresh_calendar() -> void:
	_month_title.text = "%s %d" % [MONTHS[_shown_month - 1], _shown_year]
	for child in _day_grid.get_children():
		child.queue_free()
	var first_date := "%04d-%02d-01T12:00:00" % [_shown_year, _shown_month]
	var first_weekday := int(Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(first_date)).weekday)
	for unused in range(first_weekday):
		var spacer := Control.new()
		spacer.custom_minimum_size.y = 108
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_day_grid.add_child(spacer)
	var today := Time.get_date_string_from_system()
	for day in range(1, _days_in_month(_shown_year, _shown_month) + 1):
		var date := "%04d-%02d-%02d" % [_shown_year, _shown_month, day]
		var completed := GameManager.get_daily_completion_count(date)
		var is_today := date == today
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(120, 108)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill := Color("#245e62") if completed > 0 else (Color("#73562a") if is_today else Color("#25335e"))
		var edge := Color("#70eac8") if completed > 0 else (Color("#ffd778") if is_today else Color("#3c4d7b"))
		tile.add_theme_stylebox_override("panel", _style(fill, edge, 16))
		_day_grid.add_child(tile)
		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		tile.add_child(content)
		content.add_child(_label(str(day), 35, Color.WHITE))
		content.add_child(_label("DONE" if completed > 0 else ("TODAY" if is_today else ""), 20, Color("#b8ffe7") if completed > 0 else Color("#ffe7a1")))
	var count := GameManager.get_daily_completed_count()
	_status.text = "Today's challenge complete! %d solved." % count if count > 0 else "Today's challenge is ready."
	_play_button.text = "PLAY ANOTHER CHALLENGE" if count > 0 else "PLAY TODAY'S CHALLENGE"

func _change_month(direction: int) -> void:
	_shown_month += direction
	if _shown_month < 1:
		_shown_month = 12
		_shown_year -= 1
	elif _shown_month > 12:
		_shown_month = 1
		_shown_year += 1
	_refresh_calendar()

func _days_in_month(year: int, month: int) -> int:
	if month == 2:
		return 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28
	return 30 if month in [4, 6, 9, 11] else 31

func _label(value: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_override("font", DISPLAY_FONT)
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result

func _button(value: String, font_size: int, fill: Color, edge: Color) -> Button:
	var result := Button.new()
	result.text = value
	result.add_theme_font_override("font", DISPLAY_FONT)
	result.add_theme_font_size_override("font_size", font_size)
	var normal := _style(fill, edge, 20)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", normal)
	result.add_theme_stylebox_override("pressed", _style(fill.darkened(0.18), edge, 20))
	return result

func _style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(3)
	result.set_corner_radius_all(radius)
	return result
