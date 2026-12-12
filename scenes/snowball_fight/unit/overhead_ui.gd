extends Sprite3D

const TEAM_COLORS: Array[Color] = [Color.BLUE, Color.RED]

@onready var unit: Unit = get_parent()
@onready var _base_position := position
@onready var sub_viewport: SubViewport = $SubViewport
@onready var hit_label: RichTextLabel = %HitLabel
@onready var username_label: RichTextLabel = %UsernameLabel
@onready var health_bar: ProgressBar = %HealthBar


func _ready() -> void:
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(8)
	fill.bg_color = TEAM_COLORS[unit.team]
	health_bar.add_theme_stylebox_override("fill", fill)
	
	health_bar.max_value = unit.max_health
	health_bar.value = unit.max_health
	username_label.text = "[b]%s[/b]" % unit.username
	
	texture = sub_viewport.get_texture()
	
	unit.grown.connect(_on_unit_grown)
	unit.health_changed.connect(_on_unit_health_changed)
	unit.attack_started.connect(_on_unit_attack_started)


func _on_unit_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_unit_grown(size: float) -> void:
	position = _base_position * Vector3(1.0, size, 1.0)


func _on_unit_attack_started(hit_chance: float) -> void:
	if hit_chance >= 100.0:
		return
	
	hit_label.text = "[b]%d%%[/b]" % hit_chance
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	
	await get_tree().create_timer(1).timeout
	hit_label.clear()
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
