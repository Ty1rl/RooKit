class_name MeleeAttack
extends Node
## Add as a child of a Unit and assign it to Unit.melee.
## Hits an adjacent enemy directly with no projectile and no chance to miss.

@export var damage := 100
@export var windup := 0.1  ## seconds in MELEEING before the damage lands
@export var recovery := 0.2  ## seconds in MELEEING after the damage lands

@onready var _unit: Unit = get_parent()


## An enemy on a neighboring cell or null. Ties are broken randomly.
func adjacent_enemy() -> Unit:
	var target := _unit.board.nearest_enemy(_unit)
	return target if _is_adjacent(target) else null


## Strikes an adjacent enemy if there is one.
## Returns false if there is none or the attacker is busy.
func strike_adjacent() -> bool:
	var target := adjacent_enemy()
	return target != null and strike(target)


## The target must still be adjacent when the windup ends, otherwise the strike whiffs.
## Returns false if the attacker is busy or the target is not adjacent right now.
func strike(target: Unit) -> bool:
	if not _unit.can_act() or not _is_adjacent(target):
		return false
	
	_unit.state = Unit.State.MELEEING
	_unit.sprite.play("swipe")
	
	var tween := create_tween()  # dies with the unit, cancelling the strike
	tween.tween_interval(windup)
	tween.tween_callback(_hit.bind(target))
	tween.tween_interval(recovery)
	tween.tween_callback(_unit.rest)
	
	return true


func _is_adjacent(target: Unit) -> bool:
	return target != null and _unit.board.grid.distance(_unit.hex, target.hex) == 1


## Goes through GameBoard.hit_cell so cell_hit and friendly fire behave like a throw.
## target is a Variant because it may have been freed during the windup.
func _hit(target: Variant) -> void:
	if is_instance_valid(target) and _is_adjacent(target):
		_unit.board.hit_cell(target.hex, damage, _unit.team)
