extends Node3D

@export var sensitivity := 0.005
@export var min_pitch := deg_to_rad(-70.0)
@export var max_pitch := deg_to_rad(-10.0)
@export var min_zoom := 5.0
@export var max_zoom := 15.0

@onready var camera: Camera3D = $Camera3D

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotation.y -= event.relative.x * sensitivity
		rotation.x = clampf(rotation.x - event.relative.y * sensitivity, min_pitch, max_pitch)
		rotation.z = 0.0
	elif event is InputEventMouseButton and event.is_pressed():
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: camera.position.z -= 1.0
			MOUSE_BUTTON_WHEEL_DOWN: camera.position.z += 1.0
		camera.position.z = clampf(camera.position.z, min_zoom, max_zoom)
