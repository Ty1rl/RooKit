extends Node3D

@export var sensitivity := 0.005
@export var min_pitch := -70.0
@export var max_pitch := -10.0
@export var min_rotation := -90.0
@export var max_rotation := 90.0
@export var min_zoom := 5.0
@export var max_zoom := 15.0

@onready var camera: Camera3D = $Camera3D
@onready var _base_position := position

var _min_pitch: float = 0.0
var _max_pitch: float = 0.0
var _min_rotation: float = 0.0
var _max_rotation: float = 0.0


func _ready() -> void:
	_min_pitch = deg_to_rad(min_pitch)
	_max_pitch = deg_to_rad(max_pitch)
	_min_rotation = deg_to_rad(min_rotation)
	_max_rotation = deg_to_rad(max_rotation)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotation.y = clampf(rotation.y - event.relative.x * sensitivity, _min_rotation, _max_rotation)
		rotation.x = clampf(rotation.x - event.relative.y * sensitivity, _min_pitch, _max_pitch)
		rotation.z = 0.0
	elif event is InputEventMouseButton and event.is_pressed():
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: camera.position.z -= 1.0
			MOUSE_BUTTON_WHEEL_DOWN: camera.position.z += 1.0
		camera.position.z = clampf(camera.position.z, min_zoom, max_zoom)


func _on_game_board_cell_hit(_hex: Vector2i, occupant: Unit) -> void:
	if occupant != null:
		hit_shake(0.1)


func hit_shake(intensity: float = 0.5, duration: float = 0.2, steps: int = 6) -> void:
	var tween = create_tween()
	var step_time: float = duration / max(steps, 1)
	
	for i in range(steps):
		var decay: float = 1.0 - (float(i) / float(steps))
		var offset_3d := Vector3(
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity)
			) * decay
		tween.tween_property(self, "position", _base_position + offset_3d, step_time)
	
	tween.tween_property(self, "position", _base_position, step_time)
