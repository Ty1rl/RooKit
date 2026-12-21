extends PanelContainer

@export var stream_status: StreamStatus
@export var punch_clock: PunchClock

@onready var api_label: Label = %APILabel
@onready var stream_label: Label = %StreamLabel
@onready var viewers_label: Label = %ViewersLabel
@onready var clockin_label: Label = %ClockinLabel
@onready var volume_slider: HSlider = %VolumeSlider
@onready var mute_button: Button = %MuteButton

const SPEAKER = preload("uid://beycrw2n2k608")
const MUTE = preload("uid://evi110c7rsrg")

var _bus_index: int


func _ready() -> void:
	stream_status.stream_stats_updated.connect(_on_stream_stats_updated)
	punch_clock.clock_in.connect(_on_clock_in)
	
	_bus_index = AudioServer.get_bus_index("Master")
	volume_slider.value = db_to_linear(AudioServer.get_bus_volume_db(_bus_index))
	mute_button.button_pressed = AudioServer.is_bus_mute(_bus_index)


func _on_clock_in(_user_id: String, _username: String, _subscribed: bool, _count: String) -> void:
	clockin_label.text = "Clocked In: " + str(punch_clock.count)


func _on_stream_stats_updated(stats: Dictionary) -> void:
	var is_live: bool = stats.get("is_live")
	var viewer_count: int = stats.get("viewer_count")
	
	if stream_status.current_user_id:
		api_label.text = "API: Connected"
	else:
		api_label.text = "API: Disconnected"
	
	if is_live:
		stream_label.text = "Stream: Online"
		viewers_label.text = "Viewers: " + str(viewer_count)
	else:
		stream_label.text = "Stream: Offline"
		viewers_label.text = "Viewers: 0"


func _on_volume_slider_value_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(_bus_index, linear_to_db(value))
	SettingsConfig.set_master_volume(value)
	if value <= 0.0:
		mute_button.button_pressed = true
	elif mute_button.button_pressed:
		mute_button.button_pressed = false


func _on_mute_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		mute_button.icon = MUTE
		AudioServer.set_bus_mute(_bus_index, true)
		SettingsConfig.set_master_muted(true)
	else:
		mute_button.icon = SPEAKER
		AudioServer.set_bus_mute(_bus_index, false)
		SettingsConfig.set_master_muted(false)
		
