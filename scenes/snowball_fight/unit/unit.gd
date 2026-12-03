class_name Unit
extends Node3D
## Must be a direct child of a GameBoard. Behavior lives in sibling components.

const NO_TEAM := -1

enum State {IDLE, MOVING, THROWING, MELEEING, DEAD}

signal state_changed(from: State, to: State)
signal health_changed(current: int, maximum: int)
signal died(killer_team: int)  ## NO_TEAM if the killer is unknown

@export var max_health := 100
@export var seconds_per_hex := 0.2
@export var attack: RangedAttack
@export var melee: MeleeAttack  ## Optional.

@onready var sprite: AnimatedSprite3D = %Sprite

var board: GameBoard
var team := NO_TEAM  ## Assigned by GameMode.
var hex: Vector2i  ## Current cell or the reserved destination while MOVING. Written by GameBoard.

var state := State.IDLE:
	set(value):
		if value == state or state == State.DEAD:  # DEAD is final
			return
		var previous := state
		state = value
		state_changed.emit(previous, value)

@onready var health := max_health


func _enter_tree() -> void:
	board = get_parent()


func is_standing() -> bool:
	return state == State.IDLE or state == State.THROWING or state == State.MELEEING


func can_act() -> bool:
	return state == State.IDLE


func rest() -> void:
	state = State.IDLE
	sprite.play("idle")


## Returns false if the unit is busy or the cell is taken.
func move_to(cell: Vector2i) -> bool:
	if not can_act():
		return false
	
	var from_cell := hex  # read before GameBoard.move_unit overwrites it
	if not board.move_unit(self, cell):
		return false
	
	state = State.MOVING
	sprite.play("walk")
	
	var tween := create_tween()
	tween.tween_property(self, "position", board.grid.hex_to_local(cell), board.grid.distance(from_cell, cell) * seconds_per_hex)
	tween.tween_callback(rest)
	
	return true


func take_damage(amount: int, attacker_team := NO_TEAM) -> void:
	if state == State.DEAD:
		return
	
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	
	if health == 0:
		state = State.DEAD
		died.emit(attacker_team)
		queue_free()  # swap for a death animation + queue_free later
