extends Node
## AdManager - Google AdMob integration (Poing AdMob Plugin v5)
## Banner (bottom), Interstitial (on level complete), Rewarded (add tube)

# Google Official Test Ad Unit IDs (production IDs are loaded from gitignored res://admob_secrets.gd)
const ADMOB_APP_ID: String = "ca-app-pub-3940256099942544~3347511713"
const BANNER_AD_ID: String = "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_AD_ID: String = "ca-app-pub-3940256099942544/1033173712"
const REWARDED_AD_ID: String = "ca-app-pub-3940256099942544/5224354917"

const ADS_ENABLED := true

const INTERSTITIAL_LEVEL_INTERVAL: int = 3
const MIN_INTERSTITIAL_INTERVAL_SEC: float = 120.0
const MIN_SESSION_SECONDS_BEFORE_INTERSTITIAL: float = 60.0
const INTERSTITIAL_COOLDOWN_AFTER_REWARDED_SEC: float = 90.0
const MAX_INTERSTITIALS_PER_HOUR: int = 10
const ROLLING_HOUR_SEC: float = 3600.0
const BACKOFF_BASE_SEC: float = 2.0
const BACKOFF_MAX_SEC: float = 64.0
const BACKOFF_MAX_ATTEMPTS: int = 6
const STREAK_DAYS_FOR_AD_FREE: int = 4
const STREAK_SAVE_PATH: String = "user://tubeball_streak_support.cfg"

var session_start_unix_sec: float = 0.0
var last_interstitial_unix_sec: float = -999999.0
var last_rewarded_unix_sec: float = -999999.0
var interstitial_timestamps_sec: Array[float] = []
var levels_since_last_interstitial: int = 0
var gameplay_active: bool = false
var _banner_retry_attempt: int = 0
var _interstitial_retry_attempt: int = 0
var _rewarded_retry_attempt: int = 0

var app_rated: bool = false
var coffee_bought: bool = false
var open_streak_days: int = 0
var last_open_date: String = ""
var ad_free_until_unix: int = 0
var pending_streak_ad_free_notice: bool = false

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
	session_start_unix_sec = Time.get_unix_time_from_system()
	_load_streak_and_support_state()
	record_app_open_streak()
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
	if not is_initialized or _banner_view_bottom != null or is_ad_free():
		return

	_banner_view_bottom = AdView.new(banner_id, AdSize.BANNER, AdPosition.BOTTOM)
	_banner_cb = AdListener.new()
	_banner_cb.on_ad_loaded = func():
		print("[AdManager] Bottom Banner loaded and shown!")
		_banner_retry_attempt = 0
		if is_ad_free() or gameplay_active:
			hide_banner()
			return
		if _banner_view_bottom and _banner_view_bottom.has_method("show"):
			_banner_view_bottom.show()
	_banner_cb.on_ad_failed_to_load = func(_err):
		print("[AdManager] Bottom Banner failed to load: ", _err)
		if _banner_view_bottom and _banner_view_bottom.has_method("destroy"):
			_banner_view_bottom.destroy()
		_banner_view_bottom = null
		if _banner_retry_attempt < BACKOFF_MAX_ATTEMPTS and not is_ad_free():
			var delay := _compute_backoff_delay(_banner_retry_attempt)
			_banner_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(_load_banner_bottom)
	_banner_view_bottom.ad_listener = _banner_cb
	_banner_view_bottom.load_ad(AdRequest.new())

func is_ad_free() -> bool:
	if GameManager.ads_removed:
		return true
	if ad_free_until_unix > 0 and int(Time.get_unix_time_from_system()) < ad_free_until_unix:
		return true
	return false

func set_gameplay_active(active: bool) -> void:
	gameplay_active = active
	if gameplay_active:
		hide_banner()

func _compute_backoff_delay(attempt: int) -> float:
	var exp_delay := minf(BACKOFF_MAX_SEC, BACKOFF_BASE_SEC * pow(2.0, float(clampi(attempt, 0, BACKOFF_MAX_ATTEMPTS))))
	return exp_delay + randf_range(0.0, 0.75)

func _load_streak_and_support_state() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STREAK_SAVE_PATH) != OK:
		return
	app_rated = bool(cfg.get_value("support", "app_rated", false))
	coffee_bought = bool(cfg.get_value("support", "coffee_bought", false))
	open_streak_days = int(cfg.get_value("streak", "open_streak_days", 0))
	last_open_date = str(cfg.get_value("streak", "last_open_date", ""))
	ad_free_until_unix = int(cfg.get_value("streak", "ad_free_until_unix", 0))

func _save_streak_and_support_state() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("support", "app_rated", app_rated)
	cfg.set_value("support", "coffee_bought", coffee_bought)
	cfg.set_value("streak", "open_streak_days", open_streak_days)
	cfg.set_value("streak", "last_open_date", last_open_date)
	cfg.set_value("streak", "ad_free_until_unix", ad_free_until_unix)
	cfg.save(STREAK_SAVE_PATH)

func record_app_open_streak() -> void:
	var now_unix := int(Time.get_unix_time_from_system())
	var today_dict := Time.get_date_dict_from_unix_time(now_unix)
	var today_str := "%04d-%02d-%02d" % [today_dict["year"], today_dict["month"], today_dict["day"]]
	if last_open_date == today_str:
		return
	var yest_dict := Time.get_date_dict_from_unix_time(now_unix - 86400)
	var yest_str := "%04d-%02d-%02d" % [yest_dict["year"], yest_dict["month"], yest_dict["day"]]
	if last_open_date == yest_str:
		open_streak_days += 1
	else:
		open_streak_days = 1
	last_open_date = today_str
	if open_streak_days >= STREAK_DAYS_FOR_AD_FREE:
		ad_free_until_unix = now_unix + 86400
		open_streak_days = 0
		pending_streak_ad_free_notice = true
	_save_streak_and_support_state()

func mark_app_rated() -> void:
	if not app_rated:
		app_rated = true
		_save_streak_and_support_state()

func mark_coffee_purchased() -> void:
	if not coffee_bought:
		coffee_bought = true
		_save_streak_and_support_state()

func _can_show_interstitial_now() -> bool:
	if is_ad_free() or gameplay_active or not _plugin_available:
		return false
	var now_sec := Time.get_unix_time_from_system()
	if (now_sec - session_start_unix_sec) < MIN_SESSION_SECONDS_BEFORE_INTERSTITIAL:
		return false
	if (now_sec - last_rewarded_unix_sec) < INTERSTITIAL_COOLDOWN_AFTER_REWARDED_SEC:
		return false
	if (now_sec - last_interstitial_unix_sec) < MIN_INTERSTITIAL_INTERVAL_SEC:
		return false
	var cutoff := now_sec - ROLLING_HOUR_SEC
	for i in range(interstitial_timestamps_sec.size() - 1, -1, -1):
		if interstitial_timestamps_sec[i] < cutoff:
			interstitial_timestamps_sec.remove_at(i)
	if interstitial_timestamps_sec.size() >= MAX_INTERSTITIALS_PER_HOUR:
		return false
	return true

func show_banner() -> void:
	if is_ad_free() or gameplay_active:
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
		_interstitial_retry_attempt = 0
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
		if _interstitial_retry_attempt < BACKOFF_MAX_ATTEMPTS and not is_ad_free():
			var delay := _compute_backoff_delay(_interstitial_retry_attempt)
			_interstitial_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(_load_interstitial)

	loader.load(interstitial_id, AdRequest.new(), _interstitial_cb)

func show_interstitial(completed_level: int = 2) -> void:
	if completed_level <= 1:
		return
	levels_since_last_interstitial += 1
	if levels_since_last_interstitial < INTERSTITIAL_LEVEL_INTERVAL:
		return
	if not _can_show_interstitial_now():
		return
	if _interstitial_ad:
		var now_sec := Time.get_unix_time_from_system()
		last_interstitial_unix_sec = now_sec
		interstitial_timestamps_sec.append(now_sec)
		levels_since_last_interstitial = 0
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
		_rewarded_retry_attempt = 0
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
		if _rewarded_retry_attempt < BACKOFF_MAX_ATTEMPTS:
			var delay := _compute_backoff_delay(_rewarded_retry_attempt)
			_rewarded_retry_attempt += 1
			get_tree().create_timer(delay).timeout.connect(_load_rewarded)

	loader.load(rewarded_id, AdRequest.new(), _rewarded_cb)

func show_rewarded_video() -> bool:
	if not _plugin_available:
		return false

	if _rewarded_ad:
		var user_rewarded: Array[bool] = [false]

		_reward_listener = OnUserEarnedRewardListener.new()
		_reward_listener.on_user_earned_reward = func(_item):
			user_rewarded[0] = true
			last_rewarded_unix_sec = Time.get_unix_time_from_system()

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
