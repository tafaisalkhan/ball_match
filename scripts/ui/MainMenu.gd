extends Control

@onready var settings_panel = $SettingsPanel
@onready var music_btn = $SettingsPanel/CenterContainer/VBox/MusicButton
@onready var sfx_btn = $SettingsPanel/CenterContainer/VBox/SFXButton
@onready var remove_ads_btn = $SettingsPanel/CenterContainer/VBox/RemoveAdsButton
@onready var daily_btn: Button = $CenterContainer/VBoxContainer/DailyButton

var _billing = null
var _remove_ads_price: String = ""

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()
	AudioManager.play_menu_bgm()
	_update_settings_ui()
	var completed_today := GameManager.get_daily_completed_count()
	daily_btn.text = "✓ DAILY COMPLETE (%d)" % completed_today if completed_today > 0 else "★ DAILY CHALLENGE"
	
	if Engine.has_singleton("PlayBilling"):
		_billing = Engine.get_singleton("PlayBilling")
		_billing.connect("product_info", Callable(self, "_on_product_info"))
		_billing.connect("purchase_completed", Callable(self, "_on_purchase_completed"))
		_billing.connect("ownership_checked", Callable(self, "_on_ownership_checked"))
		_billing.connect("purchase_pending", Callable(self, "_on_purchase_pending"))
		_billing.connect("purchase_failed", Callable(self, "_on_purchase_failed"))
		_billing.call("startConnection")
	_update_settings_ui()

func _on_play_pressed() -> void:
	GameManager.go_mode_select()

func _on_daily_pressed() -> void:
	GameManager.go_daily_calendar()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_settings_pressed() -> void:
	settings_panel.show()

func _on_close_settings_pressed() -> void:
	settings_panel.hide()

func _update_settings_ui() -> void:
	if GameManager.music_on:
		music_btn.text = "Music: ON"
	else:
		music_btn.text = "Music: OFF"
		
	if GameManager.sfx_on:
		sfx_btn.text = "Sound: ON"
	else:
		sfx_btn.text = "Sound: OFF"
		
	if GameManager.ads_removed:
		remove_ads_btn.text = "Ads Removed (Purchased)"
		remove_ads_btn.disabled = true
	elif _billing == null:
		remove_ads_btn.text = "Remove Ads (Google Play only)"
		remove_ads_btn.disabled = true
	elif _remove_ads_price.is_empty():
		remove_ads_btn.text = "Remove Ads (loading...)"
		remove_ads_btn.disabled = true
	else:
		remove_ads_btn.text = "⭐ Remove Ads (%s)" % _remove_ads_price
		remove_ads_btn.disabled = false

func _on_music_toggled() -> void:
	AudioManager.set_music(not GameManager.music_on)
	_update_settings_ui()

func _on_sfx_toggled() -> void:
	AudioManager.set_sfx(not GameManager.sfx_on)
	_update_settings_ui()

func _on_remove_ads_pressed() -> void:
	if _billing == null or GameManager.ads_removed or _remove_ads_price.is_empty():
		return
	remove_ads_btn.disabled = true
	_billing.call("purchaseRemoveAds")

func _on_product_info(price: String) -> void:
	_remove_ads_price = price
	_update_settings_ui()

func _on_purchase_completed() -> void:
	_set_ads_removed(true)

func _on_ownership_checked(owned: bool) -> void:
	_set_ads_removed(owned)

func _set_ads_removed(owned: bool) -> void:
	if GameManager.ads_removed != owned:
		GameManager.ads_removed = owned
		GameManager.save_progress()
	if owned:
		AdManager.hide_banner()
	else:
		AdManager.show_banner()
	_update_settings_ui()

func _on_purchase_pending() -> void:
	remove_ads_btn.text = "Purchase pending in Google Play"
	remove_ads_btn.disabled = true

func _on_purchase_failed(message: String) -> void:
	remove_ads_btn.text = message
	remove_ads_btn.disabled = true
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree():
		_update_settings_ui()


