extends Node2D
## BaseGame — Abstract base class for all game modes.
## Subclass this and override the virtual methods to create a new game mode.

# ─── State ────────────────────────────────────────────────────────────────────
var level_data:   Dictionary = {}
var move_count:   int        = 0
var is_animating: bool       = false
var is_complete:  bool       = false
var tubes:        Array      = []

func _ready() -> void:
	_load_level_data()
	_setup_level()
	SignalHub.game_restart.connect(_on_restart)

# ─── Virtual Methods (override in subclasses) ─────────────────────────────────

## Load level data from JSON using GameManager state.
## Override to point to the correct JSON file.
func _load_level_data() -> void:
	pass

## Build the scene from level_data. Called on ready and restart.
func _setup_level() -> void:
	pass

## Return true when the win condition is satisfied.
func _check_win() -> bool:
	return false

# ─── Shared Helpers ───────────────────────────────────────────────────────────
func _increment_moves() -> void:
	move_count += 1

func _try_win() -> void:
	if is_complete:
		return
	if _check_win():
		is_complete = true
		var stars := _calculate_stars()
		GameManager.record_stars(str(level_data.get("id", "unknown")), stars)
		GameManager.add_score(stars * 100)
		AudioManager.play_sfx_win()
		await get_tree().create_timer(0.6).timeout
		SignalHub.level_complete.emit(stars, move_count)

func _calculate_stars() -> int:
	var par: int = level_data.get("par_moves", 999)
	if move_count <= par:
		return 3
	elif move_count <= par * 1.5:
		return 2
	return 1

func _on_restart() -> void:
	move_count  = 0
	is_complete = false
	is_animating = false
	for tube in tubes:
		if is_instance_valid(tube):
			tube.queue_free()
	tubes.clear()
	_setup_level()

# ─── Tween Helper ─────────────────────────────────────────────────────────────
func animate_flash(node: Node, flash_color: Color = Color.RED) -> void:
	if not node is CanvasItem:
		return
	var original := (node as CanvasItem).self_modulate
	var t := create_tween()
	t.tween_property(node, "self_modulate", flash_color, 0.1)
	t.tween_property(node, "self_modulate", original, 0.1)
	t.tween_property(node, "self_modulate", flash_color, 0.1)
	t.tween_property(node, "self_modulate", original, 0.15)
