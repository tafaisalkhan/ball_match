extends Control
## MainMenu — Entry point after splash. Play, Settings, Quit.

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()

func _on_play_pressed() -> void:
	GameManager.go_mode_select()

func _on_quit_pressed() -> void:
	get_tree().quit()
