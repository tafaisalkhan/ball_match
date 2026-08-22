extends Node
## AudioManager — Stub SFX/BGM manager. Hook up AudioStreamPlayers here later.

## Call these from anywhere to trigger sounds. Add AudioStreamPlayer nodes and
## assign streams in the Godot editor when you have audio assets ready.

func play_sfx_tap() -> void:
	pass  # TODO: $TapPlayer.play()

func play_sfx_success() -> void:
	pass  # TODO: $SuccessPlayer.play()

func play_sfx_fail() -> void:
	pass  # TODO: $FailPlayer.play()

func play_sfx_win() -> void:
	pass  # TODO: $WinPlayer.play()

func play_bgm(stream: AudioStream) -> void:
	pass  # TODO: $BGMPlayer.stream = stream; $BGMPlayer.play()

func stop_bgm() -> void:
	pass  # TODO: $BGMPlayer.stop()
