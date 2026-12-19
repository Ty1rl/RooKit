class_name Unit
extends Node3D

const NO_TEAM := -1

enum State {IDLE, MOVING, ATTACKING, HURT, DEAD}

const ANIMATIONS: Dictionary[State, StringName] = {
	State.IDLE: &"idle",
	State.MOVING: &"dash",
	State.ATTACKING: &"throw",
	State.HURT: &"hurt"
}

const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"throw": preload("res://scenes/snowball_fight/assets/audio/throw.wav"),
	&"hit": preload("res://scenes/snowball_fight/assets/audio/hit.wav"),
	&"miss": preload("res://scenes/snowball_fight/assets/audio/miss.wav"),
	&"step": preload("res://scenes/snowball_fight/assets/audio/step.wav"),
	&"ded": preload("res://scenes/snowball_fight/assets/audio/ded.wav")
}

signal state_changed(from: State, to: State)
signal health_changed(current: int, maximum: int)
signal attack_started(hit_chance: float) # emited by units attack children
signal died(killer_team: int)  ## NO_TEAM if the killer is unknown
signal grown(size: float)  ## Sprite size multiplier after a kill.

@export var max_health := 2
@export var seconds_per_hex := 0.2
@export_range(0.0, 100.0) var dodge_chance := 0.0
@export_group("Leveling")
@export var max_level := 5
@export var health_per_level := 2
@export var size_per_level := 0.1
@export var aggro_per_level := 0.5  ## Cells taken off the distance when enemies pick targets.
@export var vulnerability_per_level := 0.1  ## Added to a hit chance multiplier.

@onready var sprite: AnimatedSprite3D = %Sprite
@onready var aura_sprite: AnimatedSprite3D = %AuraSprite
@onready var audio: AudioStreamPlayer = $AudioStreamPlayer
@onready var health := max_health

var board: GameBoard
var team := NO_TEAM
var username := ""
var hex: Vector2i  ## Current cell or the reserved destination while MOVING
var attacks: Array[Attack]
var kills := 0
var level := 0
var aggro := 0.0
var vulnerability := 1.0  ## Multiplier on the hit chance of attacks against this unit.

var _sprite_base: Vector3
var _sprite_scale: Vector3
var _sprite_rest: Vector3  ## Where position effects return to. Moves up as the sprite grows.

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
	_sprite_base = sprite.position
	_sprite_scale = sprite.scale
	_sprite_rest = _sprite_base
	
	if team == TeamsMode.RED:
		sprite.sprite_frames = preload("uid://bk2emlqq6l6mr")
	else:
		sprite.sprite_frames = preload("uid://dbx1pn8lchnen")
	
	sprite.play("idle")


func is_standing() -> bool:
	return state in [State.IDLE, State.ATTACKING, State.HURT]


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
	
	play_sound(&'step')
	
	state = State.MOVING
	var tween := create_tween()
	tween.tween_property(self, "position", board.grid.hex_to_local(cell), board.grid.distance(from_cell, cell) * seconds_per_hex)
	tween.tween_callback(rest)
	return true


## Rolled when a hit would land.
func dodge() -> bool:
	if randf() * 100.0 >= dodge_chance:
		return false
	
	return true


## attacker is null if unknown. It only gets credit for the kill while alive and on another team.
func take_damage(amount: int, attacker_team := NO_TEAM, attacker: Unit = null) -> void:
	if state == State.DEAD:
		return
	
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	
	state = State.HURT
	play_sound(&'hit')
	hit_flash()
	hit_shake()
	
	if health == 0:
		state = State.DEAD
		if attacker and attacker.state != State.DEAD and attacker.team != team:
			board.unit_killed.emit(attacker, self)
			attacker.add_kill()
		died.emit(attacker_team)
		await audio.finished
		play_sound(&'ded')
		await audio.finished
		queue_free()
		return
	
	await sprite.animation_finished
	if state == State.HURT:
		state = State.IDLE


func add_kill() -> void:
	kills += 1
	level_up(1)


func level_up(added_level: int) -> void:
	added_level = mini(added_level, max_level - level)
	if added_level <= 0:
		return
	level += added_level
	
	max_health += health_per_level * added_level
	health = max_health
	health_changed.emit(health, max_health)
	
	aggro += aggro_per_level * added_level
	vulnerability += vulnerability_per_level * added_level
	
	var size := 1.0 + size_per_level * level
	_sprite_rest = _sprite_base * Vector3(1.0, size, 1.0)
	sprite.position = _sprite_rest
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(sprite, "scale", _sprite_scale * size, 0.3)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(aura_sprite, "scale", _sprite_scale * size, 0.3)
	aura_sprite.play("default")
	grown.emit(size)


func play_sound(sound: StringName) -> void:
	if sound == &'step':
		audio.volume_db = -8.0
	else:
		audio.volume_db = 0.0
	
	var size := 1.0 + size_per_level * level * 2
	audio.pitch_scale = randf_range(0.5, 1.5) / size 
	audio.stream = SOUNDS.get(sound)
	audio.play()


func hit_flash(flash_color: Color = Color(2.0, 0.4, 0.4, 1.0), duration: float = 0.15) -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, duration).from(flash_color)


func hit_shake(intensity: float = 0.5, duration: float = 0.2, steps: int = 6) -> void:
	var tween := create_tween()
	var step_time: float = duration / max(steps, 1)
	
	for i in range(steps):
		var decay: float = 1.0 - (float(i) / float(steps))
		var offset_3d := Vector3(
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity)
			) * decay
		tween.tween_property(sprite, "position", _sprite_rest + offset_3d, step_time)
	
	tween.tween_property(sprite, "position", _sprite_rest, step_time)
