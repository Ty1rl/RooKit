class_name Attack
extends Node
## Child of a Unit. Unit.attacks collects them in child order and the first one that can fire is used.
## With a projectile the hit lands on arrival, without one (melee) it lands after the windup.
## The unit stays busy until the hit has landed and the recovery has passed.

@export var damage := 50
@export_range(0, 99) var max_range := 0  ## Hex distance. 0 = unlimited.
@export_range(0.0, 100.0) var hit_chance := 50.0  ## Percent, before falloff.
@export var hit_chance_falloff: Curve  ## X = distance in cells, Y = multiplier. No change if null.
@export var windup := 0.1  ## Seconds before the hit lands or the projectile is released.
@export var recovery := 0.2  ## Seconds after the hit has landed.
@export_group("Projectile")
@export var projectile_scene: PackedScene  ## Null = instant melee hit.
@export var launch_height := 0.8

@onready var _unit: Unit = get_parent()


## On a miss the hit lands on a random neighboring cell instead.
## Returns false if the unit is busy or the cell is out of range.
func perform(cell: Vector2i) -> bool:
	var grid := _unit.board.grid
	var distance := grid.distance(_unit.hex, cell)
	if not _unit.can_act() or (max_range > 0 and distance > max_range):
		return false
	
	var chance := hit_chance
	if hit_chance_falloff:
		chance *= hit_chance_falloff.sample(distance)
	var target := _unit.board.get_occupant(cell)
	if target:
		chance *= target.vulnerability
	chance = clampf(chance, 0.0, 100.0)
	if randf() * 100.0 >= chance:
		cell = grid.neighbors(cell).pick_random()
	
	_unit.hit_shake(0.25, 0.1, 3)
	_unit.play_sound(&'throw')
	_unit.state = Unit.State.ATTACKING
	_unit.attack_started.emit(chance)
	create_tween().tween_callback(_release.bind(cell)).set_delay(windup)  # dies with the unit
	return true


func _release(cell: Vector2i) -> void:
	if projectile_scene == null:
		_unit.board.hit_cell(cell, damage, _unit.team, _unit)
		_recover()
		return
	
	var projectile: Projectile = projectile_scene.instantiate()
	projectile.position = _unit.position + Vector3.UP * launch_height
	_unit.board.add_child(projectile)
	projectile.landed.connect(_recover)  # disconnects itself if the unit dies mid-flight
	projectile.launch(cell, damage, _unit.team, _unit)


func _recover() -> void:
	create_tween().tween_callback(_unit.rest).set_delay(recovery)
