class_name GridLines
extends MeshInstance3D
## Outlines every hex of the parent GameBoard.

@export var color := Color.WHITE
@export var height := 0.01


func _ready() -> void:
	var grid := (get_parent() as GameBoard).grid
	var corners: Array[Vector3] = []
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		corners.append(Vector3(cos(angle), 0.0, sin(angle)) * grid.hex_size)
	
	var points := PackedVector3Array()
	for hex in grid.all_hexes():
		var center := grid.hex_to_local(hex) + Vector3.UP * height
		for i in 6:
			points.append(center + corners[i])
			points.append(center + corners[(i + 1) % 6])
	
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	mesh = array_mesh
	
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material_override = material
