extends Node

const BACKGROUND_MUSIC: AudioStreamMP3 = preload("res://assets/sound/background/background_music.mp3")
const STANDARD_SOUNDS := {
	"ball_collision.wav": preload("res://assets/sound/sfx/standard/ball_collision.wav"),
	"ball_drop.wav": preload("res://assets/sound/sfx/standard/ball_drop.wav"),
	"ball_match.wav": preload("res://assets/sound/sfx/standard/ball_match.wav"),
	"ball_move.wav": preload("res://assets/sound/sfx/standard/ball_move.wav"),
	"ball_tap.mp3": preload("res://assets/sound/background/ball_tap.mp3"),
	"ball_fly.mp3": preload("res://assets/sound/background/ball_fly.mp3"),
	"ball_match_user.wav": preload("res://assets/sound/background/ball_match.wav"),
	"coin_collect.wav": preload("res://assets/sound/sfx/standard/coin_collect.wav"),
	"invalid_move.wav": preload("res://assets/sound/sfx/standard/invalid_move.wav"),
	"level_loss.wav": preload("res://assets/sound/sfx/standard/level_loss.wav"),
	"level_win.wav": preload("res://assets/sound/sfx/standard/level_win.wav")
}

var bgm_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_index: int = 0

var current_theme_sfx_path: String = "res://assets/sound/sfx/standard/"

func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	bgm_player.volume_db = -5.0
	add_child(bgm_player)
	
	for i in range(5):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(p)
		sfx_players.append(p)
		
	_update_buses()
	play_bgm(BACKGROUND_MUSIC)

func update_theme_audio() -> void:
	var theme = GameManager.current_ball_theme
	current_theme_sfx_path = "res://assets/sound/sfx/standard/"
	
	if theme == "animal":
		current_theme_sfx_path = "res://assets/sound/sfx/jungle/"
	elif theme == "planets":
		current_theme_sfx_path = "res://assets/sound/sfx/planet/"
	elif theme == "season":
		current_theme_sfx_path = "res://assets/sound/sfx/season/"
	play_bgm(BACKGROUND_MUSIC)

func _play_sound(filename: String, from_position: float = 0.0) -> void:
	if not GameManager.sfx_on: return
	var stream: AudioStream = STANDARD_SOUNDS.get(filename)
	if current_theme_sfx_path != "res://assets/sound/sfx/standard/":
		var themed_path := current_theme_sfx_path + filename
		if ResourceLoader.exists(themed_path):
			var themed_stream := load(themed_path) as AudioStream
			if themed_stream:
				stream = themed_stream
	if stream == null: return
	var player := sfx_players[sfx_index]
	player.stream = stream
	player.play(from_position)
	sfx_index = (sfx_index + 1) % sfx_players.size()

func play_sfx_tap() -> void:
	_play_sound("ball_tap.mp3")

func play_sfx_move() -> void:
	_play_sound("ball_fly.mp3", 0.28)

func play_sfx_collide() -> void:
	_play_sound("ball_collision.wav")

func play_sfx_drop() -> void:
	_play_sound("ball_drop.wav")

func play_sfx_success() -> void:
	_play_sound("ball_match_user.wav")

func play_sfx_coin_collect() -> void:
	_play_sound("coin_collect.wav")

func play_sfx_fail() -> void:
	_play_sound("level_loss.wav")

func play_sfx_invalid() -> void:
	_play_sound("invalid_move.wav")

func play_sfx_win() -> void:
	_play_sound("level_win.wav")

func play_menu_bgm() -> void:
	play_bgm(BACKGROUND_MUSIC)

func play_bgm(stream: AudioStream) -> void:
	if bgm_player.stream == stream and bgm_player.playing: return
	bgm_player.stream = stream
	if GameManager.music_on:
		bgm_player.play()

func stop_bgm() -> void:
	bgm_player.stop()

func set_music(enabled: bool) -> void:
	GameManager.music_on = enabled
	GameManager.save_progress()
	_update_buses()
	if enabled and not bgm_player.playing and bgm_player.stream != null:
		bgm_player.play()
	elif not enabled:
		bgm_player.stop()

func set_sfx(enabled: bool) -> void:
	GameManager.sfx_on = enabled
	GameManager.save_progress()
	_update_buses()

func _update_buses() -> void:
	var music_idx = AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, not GameManager.music_on)
	var sfx_idx = AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, not GameManager.sfx_on)


