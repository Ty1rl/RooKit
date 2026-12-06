class_name Unit
extends Node3D

const NO_TEAM := -1

enum State {IDLE, MOVING, ATTACKING, DEAD}

const ANIMATIONS: Dictionary[State, StringName] = {
	State.IDLE: &"idle",
	State.MOVING: &"walk",
	State.ATTACKING: &"swipe",
}

signal state_changed(from: State, to: State)
signal health_changed(current: int, maximum: int)
signal attack_started(hit_chance: float) # emited by units attack children
signal died(killer_team: int)  ## NO_TEAM if the killer is unknown

@export var max_health := 100
@export var seconds_per_hex := 0.2

@onready var sprite: AnimatedSprite3D = %Sprite
@onready var health := max_health

var board: GameBoard
var team := NO_TEAM
var username := ""
var hex: Vector2i  ## Current cell or the reserved destination while MOVING
var attacks: Array[Attack]

var state := State.IDLE:
	set(value):
		if value == state or state == State.DEAD:  # DEAD is final
			return
		var previous := state
		state = value
		if ANIMATIONS.has(value):
			sprite.play(ANIMATIONS[value])
		state_changed.emit(previous, value)


func _ready() -> void:
	attacks.assign(find_children("*", "Attack", false, false))
	sprite.flip_h = team % 2 == 1


func is_standing() -> bool:
	return state == State.IDLE or state == State.ATTACKING


func can_act() -> bool:
	return state == State.IDLE


func rest() -> void:
	state = State.IDLE


## Returns false if the unit is busy or the cell is taken.
func move_to(cell: Vector2i) -> bool:
	if not can_act():
		return false
	
	var from_cell := hex  # read before GameBoard.move_unit overwrites it
	if not board.move_unit(self, cell):
		return false
	
	state = State.MOVING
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
