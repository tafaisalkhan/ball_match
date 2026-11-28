extends Node
## AdManager - Google AdMob integration (Poing AdMob Plugin v5)
## Banner (bottom), Interstitial (on level complete), Rewarded (add tube)

# Google Official Test Ad Unit IDs (production IDs are loaded from gitignored res://admob_secrets.gd)
const ADMOB_APP_ID: String = "ca-app-pub-3940256099942544~3347511713"
const BANNER_AD_ID: String = "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_AD_ID: String = "ca-app-pub-3940256099942544/1033173712"
const REWARDED_AD_ID: String = "ca-app-pub-3940256099942544/5224354917"

const ADS_ENABLED := false

static var instance: Node
static var is_initialized: bool = false
var _plugin_available: bool = false

signal rewarded_video_completed
signal rewarded_video_failed

# Cached loaded ad objects
var _banner_view_bottom = null
var _interstitial_ad = null
var _rewarded_ad = null

# REQUIRED: Keep callbacks alive so Godot doesn't garbage collect them!
var _init_listener = null
var _banner_cb = null
var _interstitial_cb = null
var _rewarded_cb = null
var _reward_listener = null

var banner_id: String = BANNER_AD_ID
var interstitial_id: String = INTERSTITIAL_AD_ID
var rewarded_id: String = REWARDED_AD_ID

func _enter_tree() -> void:
	instance = self

func _ready() -> void:
	if not ADS_ENABLED:
		return
	print("[AdManager] _ready - checking for MobileAds plugin...")
	if OS.get_name() == "Android":
		_plugin_available = true
		if ResourceLoader.exists("res://admob_secrets.gd"):
			var secrets = load("res://admob_secrets.gd")
			if secrets != null:
				if "BANNER_AD_ID" in secrets and not str(secrets.BANNER_AD_ID).is_empty():
					banner_id = str(secrets.BANNER_AD_ID)
				if "INTERSTITIAL_AD_ID" in secrets and not str(secrets.INTERSTITIAL_AD_ID).is_empty():
					interstitial_id = str(secrets.INTERSTITIAL_AD_ID)
				if "REWARDED_AD_ID" in secrets and not str(secrets.REWARDED_AD_ID).is_empty():
					rewarded_id = str(secrets.REWARDED_AD_ID)
		
		# Auto-inject test IDs in debug builds to prevent No Fill errors
		if OS.has_feature("debug"):
			print("[AdManager] Debug build detected: Using Test IDs")
			banner_id = "ca-app-pub-3940256099942544/6300978111"
			interstitial_id = "ca-app-pub-3940256099942544/1033173712"
			rewarded_id = "ca-app-pub-3940256099942544/5224354917"
			
		print("[AdManager] Running on Android - initializing AdMob with banner: ", banner_id)
		_init_admob()
	else:
		print("[AdManager] Not on Android - ads disabled (desktop/editor mode)")

func _init_admob() -> void:
	if not _plugin_available:
		return
	_init_listener = OnInitializationCompleteListener.new()
	_init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		print("[AdManager] MobileAds native initialization complete!")
		is_initialized = true
		if not GameManager.ads_removed:
			_load_banner_bottom()
		_load_interstitial()
		_load_rewarded()

	MobileAds.initialize(_init_listener)
	print("[AdManager] MobileAds.initialize() requested")

# =================== BANNER (BOTTOM ONLY) ===================

func _load_banner_bottom() -> void:
	if not is_initialized or _banner_view_bottom != null:
		return

	_banner_view_bottom = AdView.new(banner_id, AdSize.BANNER, AdPosition.BOTTOM)
	_banner_cb = AdListener.new()
	_banner_cb.on_ad_loaded = func():
		print("[AdManager] Bottom Banner loaded and shown!")
		if GameManager.ads_removed:
			hide_banner()
			return
		if _banner_view_bottom and _banner_view_bottom.has_method("show"):
			_banner_view_bottom.show()
	_banner_cb.on_ad_failed_to_load = func(_err):
		print("[AdManager] Bottom Banner failed to load: ", _err)
	_banner_view_bottom.ad_listener = _banner_cb
	_banner_view_bottom.load_ad(AdRequest.new())

func show_banner() -> void:
	if GameManager.ads_removed:
		hide_banner()
		return
	if not _plugin_available: return
	if _banner_view_bottom == null:
		if is_initialized:
			_load_banner_bottom()
	elif _banner_view_bottom.has_method("show"):
		_banner_view_bottom.show()

func hide_banner() -> void:
	if _banner_view_bottom and _banner_view_bottom.has_method("hide"):
		_banner_view_bottom.hide()

# =================== INTERSTITIAL ===================

func _load_interstitial() -> void:
	if not is_initialized: return

	var loader := InterstitialAdLoader.new()
	_interstitial_cb = InterstitialAdLoadCallback.new()

	_interstitial_cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial_ad = ad
		print("[AdManager] Interstitial Ad loaded!")
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_interstitial_ad = null
			_load_interstitial()
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err):
			_interstitial_ad = null
			_load_interstitial()

	_interstitial_cb.on_ad_failed_to_load = func(_err) -> void:
		_interstitial_ad = null
		print("[AdManager] Interstitial failed to load: ", _err)

	loader.load(interstitial_id, AdRequest.new(), _interstitial_cb)

func show_interstitial() -> void:
	if GameManager.ads_removed: return
	if not _plugin_available: return
	if _interstitial_ad:
		_interstitial_ad.show()
	else:
		if is_initialized:
			_load_interstitial()

# =================== REWARDED ===================

func _load_rewarded() -> void:
	if not is_initialized: return

	var loader := RewardedAdLoader.new()
	_rewarded_cb = RewardedAdLoadCallback.new()

	_rewarded_cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_ad = ad
		print("[AdManager] Rewarded Ad loaded!")
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_rewarded_ad = null
			_load_rewarded()
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err):
			_rewarded_ad = null
			_load_rewarded()

	_rewarded_cb.on_ad_failed_to_load = func(_err) -> void:
		_rewarded_ad = null
		print("[AdManager] Rewarded Ad failed to load: ", _err)

	loader.load(rewarded_id, AdRequest.new(), _rewarded_cb)

func show_rewarded_video() -> bool:
	if not _plugin_available:
		return false

	if _rewarded_ad:
		var user_rewarded: Array[bool] = [false]

		_reward_listener = OnUserEarnedRewardListener.new()
		_reward_listener.on_user_earned_reward = func(_item):
			user_rewarded[0] = true

		_rewarded_ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_rewarded_ad = null
			_load_rewarded()
			if user_rewarded[0]:
				rewarded_video_completed.emit()
			else:
				rewarded_video_failed.emit()
		_rewarded_ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err):
			_rewarded_ad = null
			_load_rewarded()
			rewarded_video_failed.emit()

		_rewarded_ad.show(_reward_listener)
		return true
	else:
		if is_initialized:
			_load_rewarded()
		return false
