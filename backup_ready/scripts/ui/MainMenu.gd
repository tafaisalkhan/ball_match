extends Control

@onready var settings_panel = $SettingsPanel
@onready var music_btn = $SettingsPanel/CenterContainer/VBox/MusicButton
@onready var sfx_btn = $SettingsPanel/CenterContainer/VBox/SFXButton
@onready var remove_ads_btn = $SettingsPanel/CenterContainer/VBox/RemoveAdsButton

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()
	AudioManager.play_menu_bgm()
	_update_settings_ui()
	
	if Engine.has_singleton("GodotGooglePlayBilling"):
		var billing = Engine.get_singleton("GodotGooglePlayBilling")
		if not billing.is_connected("purchases_updated", _on_purchases_updated):
			billing.connect("purchases_updated", _on_purchases_updated)
		if not billing.is_connected("connected", _on_billing_connected):
			billing.connect("connected", _on_billing_connected)
		billing.startConnection()

func _on_play_pressed() -> void:
	GameManager.go_mode_select()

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
	else:
		remove_ads_btn.text = "⭐ Remove Ads ($4.99)"
		remove_ads_btn.disabled = false

func _on_music_toggled() -> void:
	AudioManager.set_music(not GameManager.music_on)
	_update_settings_ui()

func _on_sfx_toggled() -> void:
	AudioManager.set_sfx(not GameManager.sfx_on)
	_update_settings_ui()

func _on_remove_ads_pressed() -> void:
	if Engine.has_singleton("GodotGooglePlayBilling"):
		var billing = Engine.get_singleton("GodotGooglePlayBilling")
		billing.purchase("remove_ads")
	else:
		# Fallback for testing on PC
		GameManager.ads_removed = true
		GameManager.save_progress()
		AdManager.hide_banner()
		_update_settings_ui()
		print("[IAP] Simulated remove_ads purchase!")

func _on_billing_connected() -> void:
	var billing = Engine.get_singleton("GodotGooglePlayBilling")
	billing.queryPurchases("inapp")

func _on_purchases_updated(purchases: Array) -> void:
	for purchase in purchases:
		if purchase.get("sku", "") == "remove_ads" or purchase.get("product_id", "") == "remove_ads":
			if purchase.get("purchase_state", 0) == 1: # PURCHASED
				GameManager.ads_removed = true
				GameManager.save_progress()
				AdManager.hide_banner()
				_update_settings_ui()
				var billing = Engine.get_singleton("GodotGooglePlayBilling")
				if not purchase.get("is_acknowledged", false):
					billing.acknowledgePurchase(purchase.get("purchase_token"))


