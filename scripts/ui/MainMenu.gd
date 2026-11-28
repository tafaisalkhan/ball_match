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
var _prices: Dictionary = {}
var _wallet: Label
var _reward: Button
var _store: PopupPanel
var _store_buttons: Dictionary = {}
var _store_status: Label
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

func _on_play_pressed() -> void:
	GameManager.go_mode_select()

func _on_daily_pressed() -> void:
	_confirm("Daily Challenge", "Play today's sorting challenge and track your completions.", "Play", GameManager.go_daily_calendar)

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
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_child(row)
	menu.move_child(row, daily_btn.get_index() + 1)
	_menu_button(row, "Store", _show_store)
	_reward = _menu_button(row, "Daily Reward", _offer_daily_reward)
	var support := HBoxContainer.new()
	support.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_child(support)
	menu.move_child(support, row.get_index() + 1)
	_menu_button(support, "Rate", func():
		_confirm("Rate the Game", "Leave a review on Google Play.", "Rate", func(): OS.shell_open(PLAY_URL))
	)
	_menu_button(support, "Share", func():
		_confirm("Share the Game", "Send the game's Google Play link to a friend.", "Share", _share_game)
	)
	_menu_button(support, "Coffee", func():
		_confirm("Buy a Coffee", "Support the game for %s." % _price_for("cofee"), "Continue", _purchase_product.bind("cofee"))
	)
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

func _confirm(title: String, detail: String, action_title: String, action: Callable) -> void:
	var popup := ConfirmationDialog.new()
	popup.title = title
	popup.dialog_text = detail
	popup.ok_button_text = action_title
	add_child(popup)
	popup.confirmed.connect(action)
	popup.confirmed.connect(popup.queue_free)
	popup.canceled.connect(popup.queue_free)
	popup.popup_centered(Vector2i(630, 220))

func _offer_daily_reward() -> void:
	_confirm("Daily Reward", "Claim today's %d coins." % GameManager.DAILY_REWARD_COINS, "Claim", func():
		if GameManager.claim_daily_reward():
			_reward.disabled = true
			_reward.text = "Reward Claimed"
			_animate_reward_coins()
	)

func _show_store() -> void:
	if not is_instance_valid(_store):
		_store = PopupPanel.new()
		add_child(_store)
		var items := VBoxContainer.new()
		items.add_theme_constant_override("separation", 12)
		_store.add_child(items)
		items.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
		var title := Label.new()
		title.text = "Coin Store"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_override("font", MENU_FONT)
		title.add_theme_font_size_override("font_size", 42)
		items.add_child(title)
		for product: String in CATALOG:
			_store_buttons[product] = _menu_button(items, _product_caption(product), _purchase_product.bind(product))
		_store_status = Label.new()
		_store_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		items.add_child(_store_status)
		_menu_button(items, "Back", _store.hide)
	_store_status.text = "" if _billing != null else "Purchases are available through Google Play on Android."
	_store.popup_centered(Vector2i(600, 520))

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
