extends Node2D

@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var jade_coin: JadeCoin
@export var season_themes: Array[SeasonalSkin]

@onready var path_queue: PathQueue = $PathQueue
@onready var count_label: RichTextLabel = %CountLabel
@onready var jade_coin_total: RichTextLabel = %JadeCoinTotal
@onready var jade_coin_gain: RichTextLabel = %JadeCoinGain
@onready var leaderboard: Control = %Leaderboard

@onready var background: AnimatedSprite2D = %Background
@onready var fence: Sprite2D = %Fence
@onready var gate: Sprite2D = %Gate

const panda_scene: PackedScene = preload("uid://cf7g3u44tc1gq")


func _ready() -> void:
	leaderboard.jade_coin = jade_coin
	
	jade_coin.total_updated.connect(_on_jade_coin_total_updated)
	punch_clock.clock_in.connect(_on_clock_in)
	
	count_label.text = punch_clock.format_count(punch_clock.count)
	jade_coin_total.text = "[b]%s[/b]" % jade_coin.total.toAA(true)
	jade_coin_gain.text = "[b]+ %s[/b]" % jade_coin.gained.toAA(true)
	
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
	
	background.sprite_frames = current.background
	background.play()
	fence.texture = current.fence
	gate.texture = current.gate


func _on_clock_in(user_id: String, username: String, _subscribed: bool, count: String):
	path_queue.enqueue(panda_scene, 0, {"username": username, "balance": jade_coin.get_user_balance(user_id), "previous_gain": jade_coin.get_previous_gain(user_id)})
	count_label.text = count

func _on_jade_coin_total_updated(total: Big, gained: Big):
	jade_coin_total.text = "[b]%s[/b]" % total.toAA(true)
	jade_coin_gain.text = "[b]+ %s[/b]" % gained.toAA(true)
