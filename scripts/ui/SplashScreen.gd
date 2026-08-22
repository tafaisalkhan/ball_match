extends Control
## SplashScreen — Shows logo for 2 seconds then fades to MainMenu.

@onready var logo_label: Label       = $CenterContainer/VBoxContainer/LogoLabel
@onready var sub_label:  Label       = $CenterContainer/VBoxContainer/SubLabel
@onready var anim:       AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
		
	modulate = Color(1,1,1,0)
	var fade_in := create_tween()
	fade_in.tween_property(self, "modulate", Color.WHITE, 0.8)
	await fade_in.finished
	await get_tree().create_timer(1.5).timeout
	var fade_out := create_tween()
	fade_out.tween_property(self, "modulate", Color(1,1,1,0), 0.6)
	await fade_out.finished
	GameManager.go_main_menu()
