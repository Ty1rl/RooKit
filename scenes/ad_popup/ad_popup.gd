extends Node

@export var ad_break_event: TwitchEventListener

@onready var popup_display: Node2D = $PopupDisplay
@onready var shown_marker: Marker2D = $PopupDisplay/ShownMarker
@onready var hidden_marker: Marker2D = $PopupDisplay/HiddenMarker

var _tween: Tween


func _ready() -> void:
	ad_break_event.typed_data_received.connect(_on_ad_break_event)
	popup_display.position = hidden_marker.position


func popup(duration: float) -> void:
	if _tween:
		_tween.kill()
	
	_tween = create_tween().set_trans(Tween.TRANS_BACK)
	_tween.tween_property(popup_display, "position", shown_marker.position, 0.5).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(duration)
	_tween.tween_property(popup_display, "position", hidden_marker.position, 0.5).set_ease(Tween.EASE_IN)


func _on_ad_break_event(event: TwitchESChannelAdBreakBegin.Event) -> void:
	popup(event.duration_seconds)
