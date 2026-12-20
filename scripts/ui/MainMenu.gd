extends Control

@onready var settings_panel = $SettingsPanel
@onready var music_btn = $SettingsPanel/CenterContainer/VBox/MusicButton
@onready var sfx_btn = $SettingsPanel/CenterContainer/VBox/SFXButton
@onready var remove_ads_btn = $SettingsPanel/CenterContainer/VBox/RemoveAdsButton
@onready var daily_btn: Button = $CenterContainer/VBoxContainer/DailyButton

const MENU_FONT := preload("res://assets/fonts/LilitaOne-Regular.ttf")
const PLAY_URL := "https://play.google.com/store/apps/details?id=com.ballsort"
const CATALOG := {"coins_1000": ["1,000 Coins", "$0.99"], "coins_2000": ["2,000 Coins", "$1.29"], "coins_3000": ["3,000 Coins", "$1.99"], "cofee": ["Buy a Coffee", "$1.99"]}
static var _update_prompt_shown := false
var _confirmation: ColorRect
var _prices: Dictionary = {}
var _wallet: Label
var _reward: Button
var _store: ColorRect
var _store_buttons: Dictionary = {}
var _store_status: Label
var _store_unlock: Button
var _billing = null
var _remove_ads_price: String = ""

func _ready() -> void:
	if has_node("Background"):
		GameManager.apply_theme_background($Background, true)
	AdManager.show_banner()
	AudioManager.play_menu_bgm()
	_build_menu_extras()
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
		_billing.catalog_price.connect(_on_catalog_price)
		_billing.call("startConnection")
		_billing.app_update_fallback.connect(_open_play_listing)
		if not _update_prompt_shown:
			_billing.app_update_available.connect(_offer_update, CONNECT_ONE_SHOT)
			_billing.checkForUpdate()
	_update_settings_ui()
	if GameManager.pending_store_level or not GameManager.pending_store_mode.is_empty():
		_show_store()
	else:
		_offer_support_prompt.call_deferred()

func _on_play_pressed() -> void:
	GameManager.go_mode_select()

func _on_daily_pressed() -> void:
	_confirm("Daily Challenge", "Play today's sorting challenge and track your completions.", "Play", GameManager.go_daily_calendar)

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
		
	remove_ads_btn.visible = AdManager.ADS_ENABLED
	if GameManager.ads_removed:
		remove_ads_btn.text = "Ads Removed (Purchased)"
		remove_ads_btn.disabled = true
	elif _billing == null:
		remove_ads_btn.text = "Remove Ads ($4.99)"
		remove_ads_btn.disabled = true
	elif _remove_ads_price.is_empty():
		remove_ads_btn.text = "Remove Ads ($4.99)"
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
	_confirm("Remove Ads", "Permanently remove ads for %s." % _remove_ads_price, "Continue", func():
		remove_ads_btn.disabled = true
		_billing.purchaseRemoveAds()
	)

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
	if is_instance_valid(_store_status) and _store.visible:
		_store_status.text = message
		return
	remove_ads_btn.text = message
	remove_ads_btn.disabled = true
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree():
		_update_settings_ui()



func _build_menu_extras() -> void:
	var menu: VBoxContainer = $CenterContainer/VBoxContainer
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	row.position = Vector2(42, 36)
	_style_store_button(_menu_button(row, "Store", _show_store), Color("#453099"))
	_reward = _menu_button(row, "Daily Reward", _offer_daily_reward)
	_style_store_button(_reward, Color("#975321"))
	var settings: VBoxContainer = remove_ads_btn.get_parent()
	var support := HBoxContainer.new()
	support.alignment = BoxContainer.ALIGNMENT_CENTER
	support.add_theme_constant_override("separation", 10)
	settings.add_child(support)
	settings.move_child(support, settings.get_child_count() - 2)
	_style_store_button(_menu_button(support, "Rate", _offer_rate), Color("#423296"))
	_style_store_button(_menu_button(support, "Share", _offer_share), Color("#423296"))
	_style_store_button(_menu_button(support, "Coffee", _offer_coffee), Color("#423296"))
	if not AdManager.ADS_ENABLED:
		_style_store_button(_menu_button(support, "No Ads", _show_no_ads), Color("#26345e"))
	_wallet = Label.new()
	_wallet.add_theme_font_override("font", MENU_FONT)
	_wallet.add_theme_font_size_override("font_size", 35)
	_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_wallet)
	_wallet.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_wallet.offset_left = -390
	_wallet.offset_right = -55
	_wallet.offset_top = 55
	SignalHub.coins_changed.connect(_refresh_wallet)
	_refresh_wallet(GameManager.coins)
	var version := Label.new()
	version.text = "Version %s" % ProjectSettings.get_setting("application/config/version", "")
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_override("font", MENU_FONT)
	version.add_theme_font_size_override("font_size", 26)
	menu.add_child(version)
	_reward.disabled = not GameManager.can_claim_daily_reward()
	if _reward.disabled:
		_reward.text = "Reward Claimed"
	var restore := _menu_button(remove_ads_btn.get_parent(), "Restore Purchases", _restore_purchases)
	remove_ads_btn.get_parent().move_child(restore, remove_ads_btn.get_index() + 1)

func _menu_button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(185, 65)
	button.add_theme_font_override("font", MENU_FONT)
	button.add_theme_font_size_override("font_size", 29)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _refresh_wallet(balance: int) -> void:
	_wallet.text = "%d Coins" % balance
	_refresh_store_unlock()

func _confirm(title: String, detail: String, action_title: String, action: Callable) -> void:
	_close_confirmation()
	_confirmation = ColorRect.new()
	_confirmation.z_index = 80
	var items := _popup_items(_confirmation, 650)
	_add_popup_title(items, title)
	var message := Label.new()
	message.text = detail
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 29)
	items.add_child(message)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	items.add_child(actions)
	var primary := _menu_button(actions, action_title, func():
		_close_confirmation()
		action.call()
	)
	_style_store_button(primary, Color("#714abb"))
	if action_title != "OK":
		_style_store_button(_menu_button(actions, "Later", _close_confirmation), Color("#26345e"))
	primary.grab_focus()

func _close_confirmation() -> void:
	if is_instance_valid(_confirmation):
		_confirmation.hide()
		_confirmation.queue_free()
		_confirmation = null

func _offer_rate() -> void:
	_confirm("Rate the Game", "Leave a review on Google Play.", "Rate", func():
		AdManager.mark_app_rated()
		_open_play_listing()
	)

func _offer_share() -> void:
	_confirm("Share the Game", "Send the Google Play link to a friend.", "Share", _share_game)

func _offer_coffee() -> void:
	_confirm("Buy a Coffee", "Support the game for %s." % _price_for("cofee"), "Continue", func():
		AdManager.mark_coffee_purchased()
		_purchase_product("cofee")
	)

func _show_no_ads() -> void:
	_confirm("Ad-Free Day Unlocked!", "Thanks for playing 4 days in a row! Enjoy 24 hours with no banner or interstitial ads.", "Awesome!", _dismiss_notice)

func _offer_support_prompt() -> void:
	if is_instance_valid(_confirmation):
		return
	if AdManager.pending_streak_ad_free_notice:
		AdManager.pending_streak_ad_free_notice = false
		_show_no_ads()
		return
	if not GameManager.home_popup_pending:
		return
	GameManager.home_popup_pending = false
	var prompts: Array[Callable] = [_offer_share]
	if not AdManager.app_rated:
		prompts.append(_offer_rate)
	if not AdManager.coffee_bought:
		prompts.append(_offer_coffee)
	prompts.pick_random().call()

func _offer_daily_reward() -> void:
	_confirm("Daily Reward", "Claim today's %d coins." % GameManager.DAILY_REWARD_COINS, "Claim", func():
		if GameManager.claim_daily_reward():
			_reward.disabled = true
			_reward.text = "Reward Claimed"
			_animate_reward_coins()
	)
	if is_instance_valid(_confirmation) and AdManager.get("_rewarded_ad") != null:
		var actions := _confirmation.find_child("HBoxContainer", true, false)
		if actions != null:
			var ad_btn := _menu_button(actions, "Watch Ad · 2× (%d)" % (GameManager.DAILY_REWARD_COINS * 2), func():
				_close_confirmation()
				if AdManager.show_rewarded_video():
					AdManager.rewarded_video_completed.connect(func():
						if GameManager.claim_daily_reward():
							GameManager.add_coins(GameManager.DAILY_REWARD_COINS)
							_reward.disabled = true
							_reward.text = "Reward Claimed"
							_animate_reward_coins()
					, CONNECT_ONE_SHOT)
			)
			_style_store_button(ad_btn, Color("#1f7a5a"))

func _show_store() -> void:
	if not is_instance_valid(_store):
		_build_store()
	_store_status.text = "" if _billing != null else "Purchases are available through Google Play on Android."
	_refresh_store_unlock()
	_store.show()
	(_store_buttons["coins_1000"] as Button).grab_focus()

func _build_store() -> void:
	_store = ColorRect.new()
	_store.z_index = 60
	var items := _popup_items(_store, 650)
	_add_popup_title(items, "Coin Store")
	for product: String in CATALOG:
		var button := _menu_button(items, _product_caption(product), _purchase_product.bind(product))
		_style_store_button(button, Color("#423296"))
		_store_buttons[product] = button
	_store_status = Label.new()
	_store_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_store_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_store_status.add_theme_font_size_override("font_size", 23)
	items.add_child(_store_status)
	_store_unlock = _menu_button(items, "", _finish_store_unlock)
	_style_store_button(_store_unlock, Color("#714abb"))
	_style_store_button(_menu_button(items, "Back", _close_store), Color("#26345e"))

func _popup_items(overlay: ColorRect, width: float) -> VBoxContainer:
	overlay.color = Color(0.025, 0.015, 0.09, 0.72)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#192450")
	surface.border_color = Color("#987af3")
	surface.set_border_width_all(3)
	surface.set_corner_radius_all(28)
	surface.set_content_margin_all(32)
	surface.shadow_color = Color(0.02, 0.01, 0.1, 0.62)
	surface.shadow_size = 14
	panel.add_theme_stylebox_override("panel", surface)
	center.add_child(panel)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 16)
	panel.add_child(items)
	return items

func _add_popup_title(items: VBoxContainer, caption: String) -> void:
	var title := Label.new()
	title.text = caption
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MENU_FONT)
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("#ffe4a1"))
	items.add_child(title)

func _refresh_store_unlock() -> void:
	if not is_instance_valid(_store_unlock):
		return
	_store_unlock.visible = GameManager.pending_store_level or not GameManager.pending_store_mode.is_empty()
	var cost := GameManager.LEVEL_UNLOCK_COST if GameManager.pending_store_level else GameManager.MODE_UNLOCK_COST
	var caption := "Unlock Next Level" if GameManager.pending_store_level else "Unlock Mode"
	_store_unlock.text = "%s · %d Coins" % [caption, cost]
	_store_unlock.disabled = GameManager.coins < cost

func _finish_store_unlock() -> void:
	if GameManager.pending_store_level:
		if GameManager.advance_level():
			GameManager.clear_unlock_store()
			SignalHub.change_scene_requested.emit(GameManager.SCENE_BALL_SORT_GAME, {})
			return
	else:
		var mode := GameManager.pending_store_mode
		if not mode.is_empty() and GameManager.buy_mode(mode):
			GameManager.clear_unlock_store()
			GameManager.start_theme_game(mode)
			return
	_store_status.text = "Could not unlock. Check your coin balance and try again."

func _close_store() -> void:
	_store.hide()
	var return_to_modes := not GameManager.pending_store_mode.is_empty()
	GameManager.clear_unlock_store()
	if return_to_modes:
		GameManager.go_mode_select()

func _style_store_button(button: Button, fill: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = fill.lightened(0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	button.add_theme_stylebox_override("normal", style)
	for state in ["hover", "pressed"]:
		var highlight := style.duplicate() as StyleBoxFlat
		highlight.bg_color = fill.lightened(0.12) if state == "hover" else fill.darkened(0.12)
		button.add_theme_stylebox_override(state, highlight)

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if is_instance_valid(_confirmation):
		get_viewport().set_input_as_handled()
		_close_confirmation()
	elif is_instance_valid(_store) and _store.visible:
		get_viewport().set_input_as_handled()
		_close_store()

func _product_caption(product: String) -> String:
	return "%s   %s" % [CATALOG[product][0], _price_for(product)]

func _price_for(product: String) -> String:
	return _prices.get(product, CATALOG[product][1])

func _on_catalog_price(product: String, price: String) -> void:
	_prices[product] = price
	if _store_buttons.has(product):
		_store_buttons[product].text = _product_caption(product)

func _purchase_product(product: String) -> void:
	if _billing != null:
		_billing.purchaseProduct(product)
		return
	if not is_instance_valid(_store) or not _store.visible:
		_confirm("Google Play", "Purchases are available on Android through Google Play.", "OK", _dismiss_notice)

func _restore_purchases() -> void:
	if _billing != null:
		_billing.startConnection()
	else:
		_confirm("Restore Purchases", "Use Google Play on Android to restore purchases.", "OK", _dismiss_notice)

func _dismiss_notice() -> void:
	pass


func _share_game() -> void:
	var share_text := "Try Tube Ball on Google Play! " + PLAY_URL
	if _billing != null:
		_billing.shareText(share_text)
	else:
		DisplayServer.clipboard_set(share_text)
		_confirm("Link Copied", "The game link is ready to paste.", "OK", _dismiss_notice)

func _animate_reward_coins() -> void:
	var destination := _wallet.get_global_rect().get_center()
	for index in range(6):
		var coin := TextureRect.new()
		coin.texture = preload("res://assets/ui/reward-coin.png")
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.size = Vector2(52, 52)
		coin.z_index = 30
		add_child(coin)
		coin.global_position = _reward.get_global_rect().get_center() - coin.size * 0.5
		var flight := coin.create_tween()
		flight.tween_property(coin, "global_position", destination - coin.size * 0.5, 0.48).set_delay(index * 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		if index == 0:
			flight.tween_callback(AudioManager.play_sfx_coin_collect)
		flight.tween_callback(coin.queue_free)


func _offer_update() -> void:
	_update_prompt_shown = true
	_confirm("Update Available", "A newer version is available on Google Play.", "Update", _request_update)

func _request_update() -> void:
	_billing.startUpdate()

func _open_play_listing() -> void:
	if OS.shell_open("market://details?id=com.ballsort") != OK:
		OS.shell_open(PLAY_URL)
