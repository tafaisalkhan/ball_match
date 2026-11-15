extends Node

var bgm_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_index: int = 0

var current_theme_sfx_path: String = "res://assets/sound/sfx/standard/"

func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = "Music"
	add_child(bgm_player)
	
	for i in range(5):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_players.append(p)
		
	_update_buses()

func update_theme_audio() -> void:
	var theme = GameManager.current_ball_theme
	var bgm_path = "res://assets/sound/background/standard_level_background_loop.wav"
	current_theme_sfx_path = "res://assets/sound/sfx/standard/"
	
	if theme == "animal":
		bgm_path = "res://assets/sound/background/jungle_level_background_loop.wav"
		current_theme_sfx_path = "res://assets/sound/sfx/jungle/"
	elif theme == "planets":
		bgm_path = "res://assets/sound/background/planet_level_background_loop.wav"
		current_theme_sfx_path = "res://assets/sound/sfx/planet/"
	elif theme == "season":
		bgm_path = "res://assets/sound/background/season_autumn_background_loop.wav"
		current_theme_sfx_path = "res://assets/sound/sfx/season/"
		
	if ResourceLoader.exists(bgm_path):
		play_bgm(load(bgm_path))
	else:
		bgm_path = "res://assets/sound/background/standard_level_background_loop.wav"
		if ResourceLoader.exists(bgm_path):
			play_bgm(load(bgm_path))

func _play_sound(filename: String) -> void:
	if not GameManager.sfx_on: return
	
	var path = current_theme_sfx_path + filename
	if not ResourceLoader.exists(path):
		path = "res://assets/sound/sfx/standard/" + filename
		
	if ResourceLoader.exists(path):
		var stream = load(path)
		var p = sfx_players[sfx_index]
		p.stream = stream
		p.play()
		sfx_index = (sfx_index + 1) % sfx_players.size()

func play_sfx_tap() -> void:
	_play_sound("ball_move.wav")

func play_sfx_collide() -> void:
	_play_sound("ball_collision.wav")

func play_sfx_drop() -> void:
	_play_sound("ball_drop.wav")

func play_sfx_success() -> void:
	_play_sound("ball_match.wav")

func play_sfx_fail() -> void:
	pass

func play_sfx_win() -> void:
	_play_sound("ball_match.wav")

func play_menu_bgm() -> void:
	var bgm_path = "res://assets/sound/background/menu_background_loop.wav"
	if ResourceLoader.exists(bgm_path):
		var stream = load(bgm_path)
		play_bgm(stream)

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


