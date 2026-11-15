extends Node
## SignalHub — Central event bus. All scenes talk through here, never directly.

# ─── Navigation ───────────────────────────────────────────────────────────────
signal change_scene_requested(scene_path: String, params: Dictionary)

# ─── Tube / Ball Interaction ──────────────────────────────────────────────────
signal tube_tapped(tube: Node)
signal ball_tapped(ball: Node)
signal ball_moved(from_tube: Node, to_tube: Node)

# ─── Game State ───────────────────────────────────────────────────────────────
signal level_complete(stars: int, moves: int)
signal level_failed()
signal game_restart()
signal game_over()

# ─── Math Mode ────────────────────────────────────────────────────────────────
signal math_ball_selected(ball: Node)
signal math_tube_activated(tube: Node)
signal math_tube_complete(tube: Node)
signal math_selection_reset(tube: Node)

# ─── Animal Mode ──────────────────────────────────────────────────────────────
signal animal_ball_selected(ball: Node)
signal animal_placement_rejected(tube: Node, reason: String)
signal animal_placement_accepted(tube: Node, ball: Node)

# ─── UI Feedback ──────────────────────────────────────────────────────────────
signal show_message(text: String, color: Color)
signal score_changed(new_score: int)
signal coins_changed(new_balance: int)
signal stars_earned(count: int)
