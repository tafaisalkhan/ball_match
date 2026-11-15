extends Control
## BallSortSelect — Sub-menu for choosing Color Sort vs Number Sort and selecting ball themes.

@onready var std_btn: Button = $CenterContainer/VBoxContainer/ThemeSelection/ThemeGrid/ThemeStandardBtn
@onready var season_btn: Button = $CenterContainer/VBoxContainer/ThemeSelection/ThemeGrid/ThemeSeasonBtn
@onready var planets_btn: Button = $CenterContainer/VBoxContainer/ThemeSelection/ThemeGrid/ThemePlanetsBtn
@onready var misc_btn: Button = $CenterContainer/VBoxContainer/ThemeSelection/ThemeGrid/ThemeMiscBtn
@onready var sports_btn: Button = $CenterContainer/VBoxContainer/ThemeSelection/ThemeGrid/ThemeSportsBtn

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()

	# Select correct toggle button on load
	_select_theme_button(GameManager.current_ball_theme)
	
	# Connect signals
	std_btn.pressed.connect(func(): _on_theme_selected("standard"))
	season_btn.pressed.connect(func(): _on_theme_selected("season"))
	planets_btn.pressed.connect(func(): _on_theme_selected("planets"))
	misc_btn.pressed.connect(func(): _on_theme_selected("misc"))
	sports_btn.pressed.connect(func(): _on_theme_selected("sports"))

func _on_theme_selected(theme_name: String) -> void:
	GameManager.current_ball_theme = theme_name
	_select_theme_button(theme_name)
	AudioManager.play_sfx_tap()
	
	# Start color game immediately
	GameManager.current_level_index = 0
	GameManager.show_numbers = false
	GameManager.start_color_game(0)

func _select_theme_button(theme_name: String) -> void:
	std_btn.button_pressed = (theme_name == "standard")
	season_btn.button_pressed = (theme_name == "season")
	planets_btn.button_pressed = (theme_name == "planets")
	misc_btn.button_pressed = (theme_name == "misc")
	sports_btn.button_pressed = (theme_name == "sports")

func _on_number_sort_pressed() -> void:
	GameManager.current_level_index = 0
	GameManager.show_numbers = true
	GameManager.start_color_game(0)

func _on_back_pressed() -> void:
	GameManager.go_mode_select()
