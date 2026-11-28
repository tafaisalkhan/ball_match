extends Control
class_name ResultPopup
## Shared end-of-level overlay for ball sort.

signal next_requested
signal retry_requested
signal menu_requested
signal balance_display_changed(value: int)

const STAR_TEXTURE: Texture2D = preload("res://assets/ui/victory-star.png")
const COIN_TEXTURE: Texture2D = preload("res://assets/ui/reward-coin.png")
const DISPLAY_FONT: Font = preload("res://assets/fonts/LilitaOne-Regular.ttf")

var _shade: ColorRect
var _card: PanelContainer
var _eyebrow: Label
var _title: Label
var _detail: Label
var _stars: Array[TextureRect] = []
var _reward_value: Label
var _balance_value: Label
var _reward_coin: TextureRect
var _coin_target: Control
var _primary: Button
var _secondary: Button
var _reward: int = 0
var _failed: bool = false
var _balance: int = 0
var _sequence: int = 0
var _count_tween: Tween
var _coins_landed: int = 0
var _flying_coins: Array[Sprite2D] = []
var _flight_tweens: Array[Tween] = []


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_ui()
    hide()


func _build_ui() -> void:
    _shade = ColorRect.new()
    _shade.color = Color(0.015, 0.025, 0.09, 0.82)
    _shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    _card = PanelContainer.new()
    _card.custom_minimum_size = Vector2(780, 0)
    _card.add_theme_stylebox_override("panel", _panel_style(Color("#171d43"), Color("#66d9fa"), 36))
    center.add_child(_card)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 54)
    margin.add_theme_constant_override("margin_top", 56)
    margin.add_theme_constant_override("margin_right", 54)
    margin.add_theme_constant_override("margin_bottom", 52)
    _card.add_child(margin)

    var column := VBoxContainer.new()
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 18)
    margin.add_child(column)

    _eyebrow = _label("LEVEL RESULT", 26, Color("#7be4ff"))
    column.add_child(_eyebrow)
    _title = _label("LEVEL COMPLETE", 68, Color.WHITE)
    column.add_child(_title)
    _detail = _label("", 31, Color("#b9c7e6"))
    column.add_child(_detail)

    var star_row := HBoxContainer.new()
    star_row.alignment = BoxContainer.ALIGNMENT_CENTER
    star_row.add_theme_constant_override("separation", 14)
    star_row.custom_minimum_size.y = 150
    column.add_child(star_row)
    for i in range(3):
        var star := TextureRect.new()
        star.texture = STAR_TEXTURE
        star.custom_minimum_size = Vector2(128, 128)
        star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        star.pivot_offset = Vector2(64, 64)
        star_row.add_child(star)
        _stars.append(star)

    var reward_panel := PanelContainer.new()
    reward_panel.custom_minimum_size.y = 142
    reward_panel.add_theme_stylebox_override("panel", _panel_style(Color("#252453"), Color("#f6bb4b"), 24))
    column.add_child(reward_panel)
    var reward_row := HBoxContainer.new()
    reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
    reward_row.add_theme_constant_override("separation", 16)
    reward_panel.add_child(reward_row)
    _reward_coin = TextureRect.new()
    _reward_coin.texture = COIN_TEXTURE
    _reward_coin.custom_minimum_size = Vector2(94, 94)
    _reward_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _reward_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    reward_row.add_child(_reward_coin)
    var reward_text := VBoxContainer.new()
    reward_text.add_theme_constant_override("separation", 0)
    reward_row.add_child(reward_text)
    reward_text.add_child(_label("COINS EARNED", 23, Color("#e6ca82")))
    _reward_value = _label("+0", 54, Color("#fff5ca"))
    reward_text.add_child(_reward_value)

    var balance_row := HBoxContainer.new()
    balance_row.alignment = BoxContainer.ALIGNMENT_CENTER
    balance_row.add_theme_constant_override("separation", 8)
    column.add_child(balance_row)
    balance_row.add_child(_label("TOTAL COINS", 24, Color("#9faed2")))
    _balance_value = _label("0", 28, Color("#ffdc75"))
    balance_row.add_child(_balance_value)

    _primary = Button.new()
    _primary.custom_minimum_size = Vector2(0, 100)
    _style_button(_primary, Color("#ffbf45"), Color("#ffe28b"), Color("#222447"))
    _primary.pressed.connect(_on_primary_pressed)
    column.add_child(_primary)

    _secondary = Button.new()
    _secondary.text = "MAIN MENU"
    _secondary.custom_minimum_size = Vector2(0, 76)
    _style_button(_secondary, Color("#2c3768"), Color("#6677ad"), Color.WHITE)
    _secondary.pressed.connect(func(): menu_requested.emit())
    column.add_child(_secondary)

func show_complete(stars_earned: int, moves: int, reward: int, balance: int, coin_target: Control, daily: bool = false) -> void:
    _sequence += 1
    _failed = false
    _reward = reward
    _balance = balance
    _coin_target = coin_target
    _eyebrow.text = "DAILY CHALLENGE" if daily else "PUZZLE SOLVED"
    _title.text = "CHALLENGE COMPLETE!" if daily else "LEVEL COMPLETE!"
    _detail.text = "Finished in %d moves" % moves
    _primary.text = "NEXT CHALLENGE  ›" if daily else "NEXT LEVEL  ›"
    _reward_value.text = "+0"
    _balance_value.text = str(balance - reward)
    _show_popup(false)
    _animate_rewards(_sequence, stars_earned)


func show_failed(moves: int, balance: int, retry_cost: int) -> void:
    _sequence += 1
    _failed = true
    _reward = 0
    _balance = balance
    _coin_target = null
    _eyebrow.text = "KEEP SORTING"
    _title.text = "NO MOVES LEFT"
    _detail.text = "Try a new approach after %d moves" % moves
    _primary.text = "RETRY  •  %d COINS" % retry_cost if balance >= retry_cost else ("WATCH AD TO RETRY" if AdManager.ADS_ENABLED else "RETRY")
    _reward_value.text = "+0"
    _balance_value.text = str(balance)
    _show_popup(true)


func show_notice(message: String) -> void:
    _detail.text = message


func _show_popup(failed: bool) -> void:
    if _count_tween and _count_tween.is_running():
        _count_tween.kill()
    _coins_landed = 0
    for flight in _flight_tweens:
        if flight.is_running():
            flight.kill()
    _flight_tweens.clear()
    for coin in _flying_coins:
        if is_instance_valid(coin):
            coin.queue_free()
    _flying_coins.clear()
    for i in range(3):
        _stars[i].modulate = Color(0.25, 0.29, 0.43, 0.5)
        _stars[i].scale = Vector2.ONE
    _card.add_theme_stylebox_override("panel", _panel_style(
        Color("#171d43"), Color("#8d8fc1") if failed else Color("#66d9fa"), 36
    ))
    show()
    _shade.modulate.a = 0.0
    _card.modulate.a = 0.0
    _card.pivot_offset = _card.size * 0.5
    _card.scale = Vector2(0.78, 0.78)
    var entrance := create_tween().set_parallel(true)
    entrance.tween_property(_shade, "modulate:a", 1.0, 0.25)
    entrance.tween_property(_card, "modulate:a", 1.0, 0.25)
    entrance.tween_property(_card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate_rewards(sequence: int, star_count: int) -> void:
    for i in range(star_count):
        await get_tree().create_timer(0.22).timeout
        if sequence != _sequence or not is_inside_tree():
            return
        var star := _stars[i]
        star.modulate = Color.WHITE
        star.scale = Vector2(0.3, 0.3)
        var pop := create_tween()
        pop.tween_property(star, "scale", Vector2(1.22, 1.22), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        pop.tween_property(star, "scale", Vector2.ONE, 0.14)
    await get_tree().create_timer(0.12).timeout
    if sequence != _sequence or not is_inside_tree():
        return
    _count_tween = create_tween().set_parallel(true)
    _count_tween.tween_method(_set_reward_count, 0, _reward, 0.7)
    if _reward > 0:
        _fly_reward_coins(sequence)


func _set_reward_count(value: int) -> void:
    _reward_value.text = "+%d" % value


func _set_balance_count(value: int) -> void:
    _balance_value.text = str(value)
    balance_display_changed.emit(value)


func _fly_reward_coins(sequence: int) -> void:
    var inverse := get_global_transform().affine_inverse()
    var origin: Vector2 = inverse * (_reward_coin.global_position + _reward_coin.size * 0.5)
    var target: Vector2 = origin
    if is_instance_valid(_coin_target):
        target = inverse * (_coin_target.global_position + _coin_target.size * 0.5)
    for i in range(5):
        if sequence != _sequence or not is_inside_tree():
            return
        var particle := Sprite2D.new()
        particle.texture = COIN_TEXTURE
        particle.scale = Vector2(0.09, 0.09)
        particle.z_index = 100
        particle.position = origin + Vector2(float(i - 2) * 22.0, -8.0)
        add_child(particle)
        _flying_coins.append(particle)
        var flight := create_tween().set_parallel(true)
        _flight_tweens.append(flight)
        var start := particle.position
        flight.tween_method(_place_flying_coin.bind(particle, start, target), 0.0, 1.0, 0.82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        flight.tween_property(particle, "scale", Vector2(0.035, 0.035), 0.82)
        flight.tween_property(particle, "rotation", TAU * 1.5, 0.82)
        flight.finished.connect(_coin_landed.bind(particle, sequence))
        await get_tree().create_timer(0.14).timeout


func _place_flying_coin(progress: float, particle: Sprite2D, start: Vector2, target: Vector2) -> void:
    if is_instance_valid(particle):
        particle.position = start.lerp(target, progress) + Vector2(0, -190.0 * sin(progress * PI))


func _coin_landed(particle: Sprite2D, sequence: int) -> void:
    if is_instance_valid(particle):
        particle.queue_free()
    _flying_coins.erase(particle)
    if sequence != _sequence:
        return
    AudioManager.play_sfx_coin_collect()
    _coins_landed += 1
    var displayed := _balance - _reward + roundi(float(_reward) * float(_coins_landed) / 5.0)
    _set_balance_count(displayed)
    if is_instance_valid(_coin_target):
        var pulse := create_tween()
        pulse.tween_property(_coin_target, "scale", Vector2(1.25, 1.25), 0.10)
        pulse.tween_property(_coin_target, "scale", Vector2.ONE, 0.14)


func _on_primary_pressed() -> void:
    if _failed:
        retry_requested.emit()
    else:
        next_requested.emit()


func _label(value: String, font_size: int, color: Color) -> Label:
    var result := Label.new()
    result.text = value
    result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result.add_theme_font_override("font", DISPLAY_FONT)
    result.add_theme_font_size_override("font_size", font_size)
    result.add_theme_color_override("font_color", color)
    return result


func _panel_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(4)
    style.set_corner_radius_all(radius)
    style.shadow_color = Color(0.0, 0.0, 0.1, 0.55)
    style.shadow_size = 24
    style.shadow_offset = Vector2(0, 14)
    return style


func _style_button(button: Button, fill: Color, border: Color, ink: Color) -> void:
    var normal := _panel_style(fill, border, 20)
    normal.shadow_size = 8
    normal.shadow_offset = Vector2(0, 5)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = fill.darkened(0.16)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_font_override("font", DISPLAY_FONT)
    button.add_theme_font_size_override("font_size", 36)
    button.add_theme_color_override("font_color", ink)
