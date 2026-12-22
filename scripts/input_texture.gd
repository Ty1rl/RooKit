class_name InputTexture
extends TextureRect
## TextureRect that passes input to the target viewport.

@export var target_viewport: SubViewport


func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func _on_mouse_entered() -> void:
	if is_instance_valid(target_viewport):
		target_viewport.notify_mouse_entered()


func _on_mouse_exited() -> void:
	if is_instance_valid(target_viewport):
		target_viewport.notify_mouse_exited()

## Calculates how the texture is drawn inside this TextureRect.
func _get_texture_mapping() -> Dictionary:
	if texture == null:
		return {}
	
	var tex_size: Vector2 = texture.get_size()
	var box_size: Vector2 = size
	
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return {}
	
	var draw_offset := Vector2.ZERO
	var draw_size := box_size
	var source_offset := Vector2.ZERO
	var source_size := tex_size
	
	match stretch_mode:
		TextureRect.STRETCH_SCALE:
			draw_size = box_size
		
		TextureRect.STRETCH_TILE:
			draw_size = box_size
		
		TextureRect.STRETCH_KEEP:
			draw_size = tex_size
		
		TextureRect.STRETCH_KEEP_CENTERED:
			draw_size = tex_size
			draw_offset = (box_size - draw_size) / 2.0
		
		TextureRect.STRETCH_KEEP_ASPECT, TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
			# Match aspect-fit sizing
			var fitted_width := int(tex_size.x * box_size.y / tex_size.y)
			var fitted_height := int(box_size.y)
			
			if fitted_width > box_size.x:
				fitted_width = int(box_size.x)
				fitted_height = int(tex_size.y * float(fitted_width) / tex_size.x)
			
			draw_size = Vector2(fitted_width, fitted_height)
			
			if stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
				draw_offset = (box_size - draw_size) / 2.0
		
		TextureRect.STRETCH_KEEP_ASPECT_COVERED:
			# Scale to cover the entire Control, cropping the texture
			var scale_factor := maxf(
				box_size.x / tex_size.x,
				box_size.y / tex_size.y
			)
			
			draw_size = box_size
			source_size = box_size / scale_factor
			source_offset = (tex_size - source_size).abs() / 2.0
	
	if draw_size.x <= 0.0 or draw_size.y <= 0.0:
		return {}
	
	return {
		"texture_size": tex_size,
		"draw_offset": draw_offset,
		"draw_size": draw_size,
		"source_offset": source_offset,
		"source_size": source_size,
		"tiled": stretch_mode == TextureRect.STRETCH_TILE
	}

## Converts a position inside the TextureRect into viewport coordinates.
func _map_mouse_position(local_pos: Vector2, mapping: Dictionary) -> Vector2:
	var tex_size: Vector2 = mapping.texture_size
	var source_pos: Vector2
	
	if mapping.tiled:
		# Don't wrap mouse positions outside the TextureRect
		if not Rect2(Vector2.ZERO, size).has_point(local_pos):
			return Vector2(-1, -1)
		
		source_pos = Vector2(fposmod(local_pos.x, tex_size.x), fposmod(local_pos.y, tex_size.y))
		
		if flip_h:
			source_pos.x = fposmod(-local_pos.x, tex_size.x)
		if flip_v:
			source_pos.y = fposmod(-local_pos.y, tex_size.y)
	
	else:
		# Convert the position into normalized coordinates within the displayed texture
		var uv: Vector2 = (local_pos - mapping.draw_offset) / mapping.draw_size
		if flip_h:
			uv.x = 1.0 - uv.x
		if flip_v:
			uv.y = 1.0 - uv.y
		
		source_pos = (mapping.source_offset + uv * mapping.source_size)
	
	# Convert texture coordinates into SubViewport coordinates
	var viewport_size := Vector2(target_viewport.size)
	
	return source_pos * viewport_size / tex_size

## Converts mouse movement and velocity.
func _map_mouse_delta(delta: Vector2, mapping: Dictionary) -> Vector2:
	var source_delta: Vector2
	if mapping.tiled:
		source_delta = delta
	else:
		source_delta = (delta * mapping.source_size / mapping.draw_size)
	
	if flip_h:
		source_delta.x *= -1.0
	if flip_v:
		source_delta.y *= -1.0
	
	var viewport_size := Vector2(target_viewport.size)
	var tex_size: Vector2 = mapping.texture_size
	
	return source_delta * viewport_size / tex_size


func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(target_viewport):
		return
	
	var forwarded: InputEvent = event.duplicate()
	if forwarded is InputEventMouse:
		var mapping := _get_texture_mapping()
		if mapping.is_empty():
			return
		
		var mouse := forwarded as InputEventMouse
		
		# Map mouse coordinates into the displayed texture
		mouse.position = _map_mouse_position(mouse.position, mapping)
		
		if mouse is InputEventMouseButton and mouse.pressed:
			grab_focus()
		
		# Map mouse movement and velocity
		if mouse is InputEventMouseMotion:
			var motion := mouse as InputEventMouseMotion
			
			motion.relative = _map_mouse_delta(motion.relative, mapping)
			motion.velocity = _map_mouse_delta(motion.velocity, mapping)
	
	target_viewport.push_input(forwarded, true)
	
	accept_event()
