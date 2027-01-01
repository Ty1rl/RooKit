extends Node2D

@export var punch_clock: PunchClock
@export var jade_coin: JadeCoin
@export var season_themes: Array[SeasonalSkin]

@onready var path_queue: PathQueue = $PathQueue
@onready var count_label: RichTextLabel = %CountLabel
@onready var gate: Sprite2D = $Gate

const panda_scene: PackedScene = preload("uid://cf7g3u44tc1gq")

var _tween: Tween


func _ready() -> void:
	punch_clock.clock_in.connect(_on_clock_in)
	
	count_label.text = punch_clock.format_count(punch_clock.count)
	
	visible = false
	slide_out()
	
	_apply_seasonal_skin()


func _apply_seasonal_skin(forced: SeasonalSkin = null) -> void:
	var current := forced
	if current == null:
		var date := Time.get_date_dict_from_system()
		for season in season_themes:
			if season.is_active(date):
				current = season
				break
	if current == null:
		return
	
	gate.texture = current.gate


func _on_clock_in(user_id: String, username: String, _subscribed: bool, count: String):
	path_queue.enqueue(panda_scene, 0, {"username": username, "size": 0.5, "balance": jade_coin.get_user_balance(user_id), "previous_gain": jade_coin.get_previous_gain(user_id)})
	count_label.text = count


func slide_in() -> void:
	visible = true
	
	if _tween and _tween.is_running():
		_tween.kill()
	
	_tween = create_tween().set_parallel(false)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_BACK)
	_tween.tween_property(self, "position", Vector2.ZERO, 0.3)


func slide_out() -> void:
	if _tween and _tween.is_running():
		_tween.kill()
	
	_tween = create_tween().set_parallel(false)
	_tween.set_ease(Tween.EASE_IN)
	_tween.set_trans(Tween.TRANS_BACK)
	_tween.tween_property(self, "position", Vector2(0, 300), 0.3)
	
	await _tween.finished
	visible = false


func _on_path_queue_active_queue_started() -> void:
	slide_in()


func _on_path_queue_active_queue_emptied() -> void:
	slide_out()
