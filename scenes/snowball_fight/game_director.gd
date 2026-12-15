class_name GameDirector
extends Node
## Runs matches on a GameBoard. The GameMode supplies the rules.

signal round_started(round_number: int)
signal break_started(seconds: float)
signal round_ended(winning_team: int)  ## Unit.NO_TEAM for a draw
signal match_ended(winning_team: int)
signal scores_changed

@export var board: GameBoard
@export var mode: GameMode
@export var autostart := true
@export var seconds_per_tick := 1.0
@export var seconds_between_rounds := 1.0
## When off, the director holds after each round until advance() is called.
@export var auto_advance := true:
	set(value):
		auto_advance = value
		if value and _waiting and _break_timer.is_stopped():
			_start_break()
## Scales everything: tweens, timers, physics, etc.
@export_range(0.1, 10.0, 0.1) var play_speed := 1.0:
	set(value):
		play_speed = value
		Engine.time_scale = value

var round_number := 0
var scores: Dictionary[int, int] = {}  ## team -> points

var _waiting := false
var _tick_timer: Timer
var _break_timer: Timer


func _ready() -> void:
	board.unit_spawned.connect(_on_unit_spawned)
	
	_tick_timer = _add_timer(_tick, false)
	_break_timer = _add_timer(_next_round, true)
	if autostart:
		start()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Begins a new match from round 1.
func start() -> void:
	_tick_timer.stop()
	_break_timer.stop()
	round_number = 0
	scores.clear()
	if auto_advance:
		_next_round()
	else:
		_waiting = true  # lobby is open, waiting for advance()


## Starts the next round. Does nothing mid-round or during an auto break.
func advance() -> void:
	if _waiting:
		_next_round(true)


## Stops the match and clears the board.
func stop() -> void:
	_tick_timer.stop()
	_break_timer.stop()
	_waiting = false
	board.clear()


## Teams ordered by score, best first.
func leaderboard() -> Array[int]:
	var teams: Array[int] = []
	teams.assign(scores.keys())
	teams.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b])
	return teams


func _next_round(force := false) -> void:
	if not mode.can_start_round(force):
		_waiting = true
		_start_break()
		return
	
	_waiting = false
	_break_timer.stop()
	board.clear()
	round_number += 1
	mode.spawn_units(board)
	scores_changed.emit()
	round_started.emit(round_number)
	_tick_timer.start(seconds_per_tick)


func _tick() -> void:
	var alive := board.units()
	if not mode.is_round_over(alive):
		mode.tick(alive)
		return
	
	_tick_timer.stop()
	var winner := mode.winner(alive)
	if winner != Unit.NO_TEAM:
		_add_score(winner, mode.round_points(winner, alive))
	round_ended.emit(winner)
	if mode.rounds == 0 or round_number < mode.rounds:
		if auto_advance:
			_start_break()
		else:
			_waiting = true
	else:
		var lb := leaderboard()
		var tied := lb.size() > 1 and scores[lb[0]] == scores[lb[1]]
		match_ended.emit(Unit.NO_TEAM if lb.is_empty() or tied else lb[0])


func _start_break() -> void:
	_break_timer.start(seconds_between_rounds)
	if mode.can_start_round():
		break_started.emit(seconds_between_rounds)


func _on_unit_spawned(unit: Unit) -> void:
	scores.get_or_add(unit.team, 0)
	unit.died.connect(_on_unit_died.bind(unit))


func _on_unit_died(killer_team: int, victim: Unit) -> void:
	if killer_team != Unit.NO_TEAM and killer_team != victim.team:
		_add_score(killer_team, mode.points_per_kill)


func _add_score(team: int, points: int) -> void:
	scores[team] = scores.get(team, 0) + points
	scores_changed.emit()


func _add_timer(callback: Callable, one_shot: bool) -> Timer:
	var timer := Timer.new()
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	return timer
