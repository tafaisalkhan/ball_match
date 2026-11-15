extends SceneTree
## Rebuild Android launcher PNGs from the editable SVGs.

func _initialize() -> void:
	var result := _render_icon("res://assets/ui/app-icon.svg", "res://assets/ui/app-icon-192.png", 192)
	if result == OK:
		result = _render_icon("res://assets/ui/app-icon-foreground.svg", "res://assets/ui/app-icon-foreground-432.png", 432)
	if result == OK:
		result = _render_icon("res://assets/ui/app-icon-background.svg", "res://assets/ui/app-icon-background-432.png", 432)
	quit(result)

func _render_icon(source: String, destination: String, size: int) -> Error:
	var texture := load(source) as Texture2D
	if texture == null:
		push_error("Could not load " + source)
		return ERR_FILE_NOT_FOUND
	var icon := texture.get_image()
	icon.resize(size, size, Image.INTERPOLATE_LANCZOS)
	var result := icon.save_png(destination)
	if result != OK:
		push_error("Could not save " + destination)
	return result
