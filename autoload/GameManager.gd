extends Node
## GameManager — Persistent global state across all scenes.

# ─── Mode Constants ───────────────────────────────────────────────────────────
const MODE_COLOR  := "color"
const MODE_ANIMAL := "animal"

# ─── Current Session State ───────────────────────────────────────────────────
var current_mode:        String = MODE_COLOR
var current_level_index: int    = 0
var player_score:        int    = 0
var coins:               int    = 0
var show_numbers:        bool   = false
var saved_puzzle_layout: Array = []
var ads_removed: bool = false
var music_on: bool = true
var sfx_on: bool = true
var current_ball_theme:  String = "standard"
var unlocked_modes: Array[String] = ["standard"]

## level_id -> stars (1-3)
var level_stars: Dictionary = {}

# ─── Scene Paths ──────────────────────────────────────────────────────────────
const SCENE_SPLASH      := "res://scenes/splash/SplashScreen.tscn"
const SCENE_MAIN_MENU   := "res://scenes/menus/MainMenu.tscn"
const SCENE_MODE_SELECT := "res://scenes/menus/ModeSelect.tscn"
const SCENE_BALL_SORT_SELECT := "res://scenes/menus/BallSortSelect.tscn"
const SCENE_DAILY_CALENDAR := "res://scenes/menus/DailyCalendar.tscn"

const SCENE_BALL_SORT_GAME := "res://scenes/game/BallSortGame.tscn"

const SAVE_FILE = "user://save_data.json"
const MUSIC_PREFERENCE_VERSION := 1
const LEVEL_UNLOCK_COST := 25
const MODE_UNLOCK_COST := 100
var pending_store_mode := ""
var pending_store_level := false
var home_popup_pending := false
const DAILY_REWARD_COINS := 25
var last_daily_reward := ""
var delivered_purchase_tokens: Dictionary = {}
var saved_levels: Dictionary = {}
var daily_challenge_date: String = ""
var daily_progress_date: String = ""
var daily_challenges_completed: int = 0
var daily_challenge_number: int = 0
var daily_completion_history: Dictionary = {}

func _ready() -> void:
	_load_progress()
	SignalHub.change_scene_requested.connect(_on_change_scene)
	if Engine.has_singleton("PlayBilling"):
		Engine.get_singleton("PlayBilling").consumable_purchased.connect(_deliver_purchase)

func _deliver_purchase(product: String, token: String, quantity: int) -> void:
	var packs := {"cofee": 0, "coins_1000": 1000, "coins_2000": 2000, "coins_3000": 3000}
	if token.is_empty() or not packs.has(product):
		return
	var key := token.sha256_text()
	if not delivered_purchase_tokens.has(key):
		var amount := int(packs[product]) * maxi(1, quantity)
		coins += amount
		delivered_purchase_tokens[key] = true
		if save_progress() != OK:
			coins -= amount
			delivered_purchase_tokens.erase(key)
			return
		if amount > 0:
			SignalHub.coins_changed.emit(coins)
	Engine.get_singleton("PlayBilling").consumeProduct(token)

func _load_progress() -> void:
	if FileAccess.file_exists(SAVE_FILE):
		var file = FileAccess.open(SAVE_FILE, FileAccess.READ)
		var json_str = file.get_as_text()
		var data = JSON.parse_string(json_str)
		if data and typeof(data) == TYPE_DICTIONARY:
			var migrate_music_preference := int(data.get("music_preference_version", 0)) < MUSIC_PREFERENCE_VERSION
			last_daily_reward = str(data.get("last_daily_reward", ""))
			delivered_purchase_tokens = data.get("delivered_purchase_tokens", {})
			saved_levels = data.get("saved_levels", {})
			level_stars = data.get("level_stars", {})
			player_score = data.get("player_score", 0)
			coins = maxi(0, int(data.get("coins", 0)))
			ads_removed = data.get("ads_removed", false)
			music_on = data.get("music_on", true)
			# Older saves could have music switched off before a background track existed.
			# Enable the new track once; subsequent choices stay saved.
			if migrate_music_preference:
				music_on = true
			sfx_on = data.get("sfx_on", true)
			for mode_id in data.get("unlocked_modes", []):
				if mode_id is String and mode_id not in unlocked_modes:
					unlocked_modes.append(mode_id)
			daily_progress_date = data.get("daily_progress_date", "")
			daily_challenges_completed = int(data.get("daily_challenges_completed", 0))
			daily_completion_history = data.get("daily_completion_history", {})
			if daily_challenges_completed > 0 and not daily_progress_date.is_empty() and not daily_completion_history.has(daily_progress_date):
				daily_completion_history[daily_progress_date] = daily_challenges_completed
			current_ball_theme = data.get("current_ball_theme", "standard")
			if migrate_music_preference:
				save_progress()

func save_progress() -> Error:
	var data = {
		"saved_levels": saved_levels,
		"last_daily_reward": last_daily_reward,
		"delivered_purchase_tokens": delivered_purchase_tokens,
		"level_stars": level_stars,
		"player_score": player_score,
		"coins": coins,
		"ads_removed": ads_removed,
		"music_on": music_on,
		"music_preference_version": MUSIC_PREFERENCE_VERSION,
		"sfx_on": sfx_on,
		"unlocked_modes": unlocked_modes,
		"daily_progress_date": daily_progress_date,
		"daily_challenges_completed": daily_challenges_completed,
		"daily_completion_history": daily_completion_history,
		"current_ball_theme": current_ball_theme
	}
	var temporary := SAVE_FILE + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(SAVE_FILE))

func _on_change_scene(scene_path: String, _params: Dictionary) -> void:
	get_tree().change_scene_to_file(scene_path)

# ─── Navigation Helpers ───────────────────────────────────────────────────────
func open_unlock_store(mode: String = "") -> void:
	pending_store_mode = mode
	pending_store_level = mode.is_empty()
	go_main_menu()

func clear_unlock_store() -> void:
	pending_store_mode = ""
	pending_store_level = false

func go_main_menu() -> void:
	SignalHub.change_scene_requested.emit(SCENE_MAIN_MENU, {})

func go_mode_select() -> void:
	SignalHub.change_scene_requested.emit(SCENE_MODE_SELECT, {})

func go_ball_sort_select() -> void:
	SignalHub.change_scene_requested.emit(SCENE_BALL_SORT_SELECT, {})

func go_daily_calendar() -> void:
	SignalHub.change_scene_requested.emit(SCENE_DAILY_CALENDAR, {})

func start_theme_game(theme: String) -> void:
	current_mode        = MODE_COLOR
	current_ball_theme  = theme
	show_numbers        = false
	saved_puzzle_layout.clear()
	if theme == "daily":
		_prepare_daily_challenge()
	elif theme == "arcade":
		current_level_index = int(saved_levels.get("arcade", 200))
	else:
		current_level_index = saved_levels.get(theme, 0)
	SignalHub.change_scene_requested.emit(SCENE_BALL_SORT_GAME, {})

func advance_level() -> bool:
	if current_ball_theme == "daily":
		return false

	if coins < LEVEL_UNLOCK_COST:
		return false
	var previous_level := current_level_index
	current_level_index += 1
	saved_levels[current_ball_theme] = current_level_index
	coins -= LEVEL_UNLOCK_COST
	if save_progress() != OK:
		coins += LEVEL_UNLOCK_COST
		current_level_index = previous_level
		saved_levels[current_ball_theme] = previous_level
		return false
	saved_puzzle_layout.clear()
	SignalHub.coins_changed.emit(coins)
	return true

func buy_mode(mode_id: String) -> bool:
	if mode_id in unlocked_modes:
		return true
	if coins < MODE_UNLOCK_COST:
		return false
	unlocked_modes.append(mode_id)
	coins -= MODE_UNLOCK_COST
	if save_progress() != OK:
		unlocked_modes.erase(mode_id)
		coins += MODE_UNLOCK_COST
		return false
	SignalHub.coins_changed.emit(coins)
	return true

func can_claim_daily_reward() -> bool:
	return last_daily_reward != Time.get_date_string_from_system()

func claim_daily_reward() -> bool:
	if not can_claim_daily_reward():
		return false
	var previous := last_daily_reward
	last_daily_reward = Time.get_date_string_from_system()
	coins += DAILY_REWARD_COINS
	if save_progress() != OK:
		last_daily_reward = previous
		coins -= DAILY_REWARD_COINS
		return false
	SignalHub.coins_changed.emit(coins)
	return true

func is_daily_complete() -> bool:
	return daily_progress_date == Time.get_date_string_from_system() and daily_challenges_completed > 0

func get_daily_completed_count() -> int:
	return daily_challenges_completed if daily_progress_date == Time.get_date_string_from_system() else 0

func get_daily_completion_count(date: String) -> int:
	return maxi(0, int(daily_completion_history.get(date, 0)))

func unlock_mode(mode_id: String) -> void:
	if mode_id not in unlocked_modes:
		unlocked_modes.append(mode_id)
		save_progress()

func complete_daily_challenge() -> bool:
	if daily_progress_date != daily_challenge_date or daily_challenge_number != daily_challenges_completed:
		return false
	daily_challenges_completed += 1
	daily_completion_history[daily_challenge_date] = daily_challenges_completed
	save_progress()
	return true

func start_next_daily_challenge() -> void:
	start_theme_game("daily")

func get_daily_seed() -> int:
	return int(daily_challenge_date.replace("-", "")) * 1000 + daily_challenge_number

func _prepare_daily_challenge() -> void:
	daily_challenge_date = Time.get_date_string_from_system()
	if daily_progress_date != daily_challenge_date:
		daily_progress_date = daily_challenge_date
		daily_challenges_completed = 0
		save_progress()
	daily_challenge_number = daily_challenges_completed
	var highest_level := 0
	for mode_id in ["standard", "season", "animal", "planets", "misc", "sports"]:
		highest_level = maxi(highest_level, int(saved_levels.get(mode_id, 0)))
	var first_level := 0
	var level_count := 10
	if highest_level >= 75:
		first_level = 80
		level_count = 40
	elif highest_level >= 30:
		first_level = 40
		level_count = 40
	elif highest_level >= 10:
		first_level = 10
		level_count = 30
	current_level_index = first_level + (int(daily_challenge_date.replace("-", "")) + daily_challenge_number * 37) % level_count

func record_stars(level_id: String, stars: int) -> void:
	if not level_stars.has(level_id) or level_stars[level_id] < stars:
		level_stars[level_id] = stars
		save_progress()

func add_score(points: int) -> void:
	player_score += points
	SignalHub.score_changed.emit(player_score)
	save_progress()

func add_coins(amount: int) -> void:
	coins = maxi(0, coins + amount)
	SignalHub.coins_changed.emit(coins)
	save_progress()

func get_game_scene_for_current_mode() -> String:
	return SCENE_BALL_SORT_GAME

func apply_theme_background(texture_rect: TextureRect, force_main: bool = false) -> void:
	if not texture_rect:
		return
	
	var bg_tex: Texture2D = null
	
	if not force_main:
		var theme_bg_file = ""
		if current_ball_theme == "standard":
			theme_bg_file = "gametype_stander.png"
		elif current_ball_theme == "planets":
			theme_bg_file = "gametype_plants.png"
		elif current_ball_theme == "sports":
			theme_bg_file = "gametype_sport.png"
		else:
			theme_bg_file = "gametype_" + current_ball_theme + ".png"
			
		var path = "res://assets/background/" + theme_bg_file
		if ResourceLoader.exists(path):
			bg_tex = load(path)
			
	if not bg_tex:
		var fallback_path = "res://assets/background/background.png"
		if ResourceLoader.exists(fallback_path):
			bg_tex = load(fallback_path)
			
	if bg_tex:
		texture_rect.texture = bg_tex
