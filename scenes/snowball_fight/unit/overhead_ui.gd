extends Sprite3D

const TEAM_COLORS: Array[Color] = [Color.BLUE, Color.RED]
const HIT_CHANCE_SECONDS := 0.5

@onready var unit: Unit = get_parent()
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
	
	unit.health_changed.connect(_on_unit_health_changed)
	unit.attack_started.connect(_on_unit_attack_started)


func _on_unit_health_changed(current: int, _maximum: int) -> void:
	health_bar.value = current


func _on_unit_attack_started(hit_chance: float) -> void:
	if hit_chance >= 100.0:
		return
	hit_label.text = "[b]%d%%[/b]" % hit_chance
	create_tween().tween_callback(hit_label.clear).set_delay(HIT_CHANCE_SECONDS)
