extends Control

func _ready() -> void:
	get_window().size = Vector2i(1080, 1920)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var popup := preload("res://scenes/ui/ResultPopup.tscn").instantiate() as ResultPopup
	add_child(popup)
	var target := Control.new()
	target.position = Vector2(50, 190)
	target.size = Vector2(48, 48)
	add_child(target)
	await get_tree().process_frame
	popup.show_complete(3, 5, 75, 125, target)
	await get_tree().create_timer(3.0).timeout
	if popup._coins_landed != 5 or popup._balance_value.text != "125":
		push_error("Reward flight failed: %d coins landed; balance %s" % [popup._coins_landed, popup._balance_value.text])
		get_tree().quit(1)
		return
	print("Reward flight passed: 5 coins landed and balance reached 125")
	get_tree().quit(0)
