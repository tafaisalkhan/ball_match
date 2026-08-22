extends Node

func _ready() -> void:
	_update_buses()

func play_sfx_tap() -> void:
	if not GameManager.sfx_on: return
	pass

func play_sfx_success() -> void:
	if not GameManager.sfx_on: return
	pass

func play_sfx_fail() -> void:
	if not GameManager.sfx_on: return
	pass

func play_sfx_win() -> void:
	if not GameManager.sfx_on: return
	pass

func play_bgm(stream: AudioStream) -> void:
	pass

func stop_bgm() -> void:
	pass

func set_music(enabled: bool) -> void:
	GameManager.music_on = enabled
	GameManager.save_progress()
	_update_buses()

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
