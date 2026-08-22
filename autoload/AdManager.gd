extends Node
## AdManager — Google AdMob integration (Poing AdMob Plugin v5)
## Banner (bottom), Interstitial (on level complete), Rewarded (add tube)

# Google AdMob Ad Unit IDs
const ADMOB_APP_ID: String = "ca-app-pub-1852108665659812~9524671187"
const BANNER_AD_ID: String = "ca-app-pub-1852108665659812/5689473150"
const INTERSTITIAL_AD_ID: String = "ca-app-pub-1852108665659812/5098341015"
const REWARDED_AD_ID: String = "ca-app-pub-1852108665659812/3202960949"

static var instance: Node
static var is_initialized: bool = false
var _plugin_available: bool = false

signal rewarded_video_completed

# Cached loaded ad objects
var _banner_view_bottom = null
var _interstitial_ad = null
var _rewarded_ad = null

var banner_id: String = BANNER_AD_ID
var interstitial_id: String = INTERSTITIAL_AD_ID
var rewarded_id: String = REWARDED_AD_ID

func _enter_tree() -> void:
	instance = self

func _ready() -> void:
	print("[AdManager] _ready — checking for MobileAds plugin...")
	# The Poing AdMob plugin registers MobileAds as a GDExtension class
	# It only exists on Android builds with the plugin active
	if OS.get_name() == "Android":
		_plugin_available = true
		print("[AdManager] Running on Android — initializing AdMob with banner: ", banner_id)
		_init_admob()
	else:
		print("[AdManager] Not on Android — ads disabled (desktop/editor mode)")

func _init_admob() -> void:
	if not _plugin_available:
		return
	var init_listener := OnInitializationCompleteListener.new()
	init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		print("[AdManager] MobileAds native initialization complete!")
		is_initialized = true
		_load_banner_bottom()
		_load_interstitial()
		_load_rewarded()

	MobileAds.initialize(init_listener)
	print("[AdManager] MobileAds.initialize() requested")

# =================== BANNER (BOTTOM ONLY) ===================

func _load_banner_bottom() -> void:
	if not is_initialized or _banner_view_bottom != null:
		return

	_banner_view_bottom = AdView.new(banner_id, AdSize.BANNER, AdPosition.BOTTOM)
	var cb := AdListener.new()
	cb.on_ad_loaded = func():
		print("[AdManager] Bottom Banner loaded and shown!")
		if _banner_view_bottom and _banner_view_bottom.has_method("show"):
			_banner_view_bottom.show()
	cb.on_ad_failed_to_load = func(_err):
		print("[AdManager] Bottom Banner failed to load: ", _err)
	_banner_view_bottom.ad_listener = cb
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
	var cb := InterstitialAdLoadCallback.new()

	cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial_ad = ad
		print("[AdManager] Interstitial Ad loaded!")
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_interstitial_ad = null
			_load_interstitial()
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err):
			_interstitial_ad = null
			_load_interstitial()

	cb.on_ad_failed_to_load = func(_err) -> void:
		_interstitial_ad = null
		print("[AdManager] Interstitial failed to load: ", _err)

	loader.load(interstitial_id, AdRequest.new(), cb)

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
	var cb := RewardedAdLoadCallback.new()

	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_ad = ad
		print("[AdManager] Rewarded Ad loaded!")
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_rewarded_ad = null
			_load_rewarded()
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_err):
			_rewarded_ad = null
			_load_rewarded()

	cb.on_ad_failed_to_load = func(_err) -> void:
		_rewarded_ad = null
		print("[AdManager] Rewarded Ad failed to load: ", _err)

	loader.load(rewarded_id, AdRequest.new(), cb)

func show_rewarded_video() -> void:
	if not _plugin_available:
		# Desktop fallback — grant reward immediately
		rewarded_video_completed.emit()
		return

	if _rewarded_ad:
		var user_rewarded: Array[bool] = [false]

		var reward_listener := OnUserEarnedRewardListener.new()
		reward_listener.on_user_earned_reward = func(_item):
			user_rewarded[0] = true

		_rewarded_ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func():
			_rewarded_ad = null
			_load_rewarded()
			if user_rewarded[0]:
				rewarded_video_completed.emit()

		_rewarded_ad.show(reward_listener)
	else:
		# Ad not loaded fallback — grant reward anyway
		rewarded_video_completed.emit()
		if is_initialized:
			_load_rewarded()


