extends Control

@export var update_rate: int = 1

@onready var veiwer_line_graph: LineGraph = $VeiwerLineGraph
@onready var jade_coin_line_graph: LineGraph = $JadeCoinLineGraph

var _veiwer_value: float = 0
var _jade_coin_value: float = 0
var _increment: float = 0


func _ready() -> void:
	_update_loop()


func _update_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(update_rate, true, false, true).timeout
		_update()


func _update() -> void:
	_veiwer_value += randf_range(-1, 1)
	_jade_coin_value += randf_range(-1, 1)
	veiwer_line_graph.add_sample(_increment, _veiwer_value)
	jade_coin_line_graph.add_sample(_increment, _jade_coin_value)
	_increment += 1.0
