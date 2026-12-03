extends Sprite3D

@onready var unit: Unit = $".."
@onready var sprite: AnimatedSprite3D = %Sprite
@onready var hit_label: RichTextLabel = %HitLabel
@onready var username_label: RichTextLabel = %UsernameLabel
@onready var health_bar: ProgressBar = %HealthBar

var _fill_style: StyleBoxFlat


func _ready() -> void:
	_fill_style = StyleBoxFlat.new()
	_fill_style.set_corner_radius_all(8)
	
	if unit.team == 0:
		_fill_style.bg_color = Color.BLUE
	else:
		_fill_style.bg_color = Color.RED
		sprite.flip_h = true
	
	health_bar.add_theme_stylebox_override("fill", _fill_style)


func _on_unit_health_changed(current: int, _maximum: int) -> void:
	health_bar.value = current


func _on_unit_state_changed(_from: Unit.State, to: Unit.State) -> void:
	if to == Unit.State.THROWING:
		var hit_chance := unit.attack.hit_chance_at(Vector2i.ZERO)
		hit_label.text = "[b]%d%%[/b]" % hit_chance
	else:
		get_tree().create_timer(0.5).timeout.connect(_clear_hit_chance)


func _clear_hit_chance() -> void:
	hit_label.text = ""
