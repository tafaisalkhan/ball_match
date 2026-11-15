extends Node
## GameManager — Persistent global state across all scenes.

# ─── Mode Constants ───────────────────────────────────────────────────────────
const MODE_COLOR  := "color"
const MODE_ANIMAL := "animal"

# ─── Current Session State ───────────────────────────────────────────────────
var current_mode:        String = MODE_COLOR
var current_level_index: int    = 0
var player_score:        int    = 0
var show_numbers:        bool   = false
var saved_puzzle_layout: Array = []
var ads_removed: bool = false
var music_on: bool = true
var sfx_on: bool = true
var current_ball_theme:  String = "standard"
var unlocked_session_modes: Array[String] = ["standard"]

## level_id -> stars (1-3)
var level_stars: Dictionary = {}

# ─── Scene Paths ──────────────────────────────────────────────────────────────
const SCENE_SPLASH      := "res://scenes/splash/SplashScreen.tscn"
const SCENE_MAIN_MENU   := "res://scenes/menus/MainMenu.tscn"
const SCENE_MODE_SELECT := "res://scenes/menus/ModeSelect.tscn"
const SCENE_BALL_SORT_SELECT := "res://scenes/menus/BallSortSelect.tscn"

const SCENE_BALL_SORT_GAME := "res://scenes/game/BallSortGame.tscn"

const SAVE_FILE = "user://save_data.json"
var saved_levels: Dictionary = {}
var arcade_recent_levels: Array = []

func _ready() -> void:
	_load_progress()
	SignalHub.change_scene_requested.connect(_on_change_scene)

func _load_progress() -> void:
	if FileAccess.file_exists(SAVE_FILE):
		var file = FileAccess.open(SAVE_FILE, FileAccess.READ)
		var json_str = file.get_as_text()
		var data = JSON.parse_string(json_str)
		if data and typeof(data) == TYPE_DICTIONARY:
			saved_levels = data.get("saved_levels", {})
			level_stars = data.get("level_stars", {})
			player_score = data.get("player_score", 0)
			ads_removed = data.get("ads_removed", false)
			music_on = data.get("music_on", true)
			sfx_on = data.get("sfx_on", true)
			arcade_recent_levels = data.get("arcade_recent_levels", [])
			current_ball_theme = data.get("current_ball_theme", "standard")
			current_ball_theme = data.get("current_ball_theme", "standard")

func save_progress() -> void:
	var data = {
		"saved_levels": saved_levels,
		"level_stars": level_stars,
		"player_score": player_score,
		"ads_removed": ads_removed,
		"music_on": music_on,
		"sfx_on": sfx_on,
		"arcade_recent_levels": arcade_recent_levels,
		"current_ball_theme": current_ball_theme
	}
	var file = FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))

func _on_change_scene(scene_path: String, _params: Dictionary) -> void:
	get_tree().change_scene_to_file(scene_path)

# ─── Navigation Helpers ───────────────────────────────────────────────────────
func go_main_menu() -> void:
	SignalHub.change_scene_requested.emit(SCENE_MAIN_MENU, {})

func go_mode_select() -> void:
	SignalHub.change_scene_requested.emit(SCENE_MODE_SELECT, {})

func go_ball_sort_select() -> void:
	SignalHub.change_scene_requested.emit(SCENE_BALL_SORT_SELECT, {})

func start_theme_game(theme: String) -> void:
	current_mode        = MODE_COLOR
	current_ball_theme  = theme
	show_numbers        = false
	if theme == "arcade":
		_pick_next_arcade_level()
	else:
		current_level_index = saved_levels.get(theme, 0)
	SignalHub.change_scene_requested.emit(SCENE_BALL_SORT_GAME, {})

func advance_level() -> void:
	saved_puzzle_layout.clear()
	if current_ball_theme == "arcade":
		_pick_next_arcade_level()
	else:
		current_level_index += 1
		var save_key = current_ball_theme
		saved_levels[save_key] = current_level_index
		save_progress()

func _pick_next_arcade_level() -> void:
	# Total levels in universal_levels.json is 200 (indices 0 to 199)
	var total_levels = 200
	var pool = []
	for i in range(total_levels):
		if i not in arcade_recent_levels:
			pool.append(i)
	
	var chosen = 0
	if pool.size() > 0:
		chosen = pool[randi() % pool.size()]
	else:
		chosen = randi() % total_levels
		
	current_level_index = chosen
	arcade_recent_levels.append(chosen)
	if arcade_recent_levels.size() > 20:
		arcade_recent_levels.pop_front()
	save_progress()

func record_stars(level_id: String, stars: int) -> void:
	if not level_stars.has(level_id) or level_stars[level_id] < stars:
		level_stars[level_id] = stars
		save_progress()

func add_score(points: int) -> void:
	player_score += points
	SignalHub.score_changed.emit(player_score)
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










