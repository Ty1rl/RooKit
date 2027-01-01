extends ItemList

@export var main: Node
@export var scene_parent: Node
@export var twitch_chat: TwitchChat
@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var jade_coin: JadeCoin
@export var sub_viewport: SubViewport
@export var ad_break_event: TwitchEventListener


@onready var dependencies := {
	&"twitch_chat": twitch_chat,
	&"punch_clock": punch_clock,
	&"stream_status": stream_status,
	&"jade_coin": jade_coin,
	&"ad_break_event": ad_break_event,
}

var scenes: Dictionary[StringName,String] = {
	&"Ads popup" : "uid://gc7dydr8mysc",
	&"Clock-in" : "uid://brcxplrppn8u5",
	&"Bongos" : "uid://0s23bgajhsy0",
}

var active: Dictionary[StringName, Node]


func _ready() -> void:
	set_item_tooltip(0, "TTS Bot is always active. Use the bottom control panel")
	for scene_name in scenes.keys():
		var idx := add_item(scene_name)
		set_item_tooltip_enabled(idx, false)
	
	await main.twitch_connected


func _on_multi_selected(index: int, selected: bool) -> void:
	if not scene_parent:
		printerr("OverlaySwitcher: scene parent not set")
		return
	
	var selected_name: StringName = get_item_text(index)
	if selected:
		_add_scene(selected_name)
	else:
		_remove_scene(selected_name)


func _add_scene(scene_name: StringName) -> void:
	if not active.has(scene_name):
		var scene: Node = load(scenes.get(scene_name)).instantiate()
		active[scene_name] = scene
		
		for key in dependencies:
			if key in active[scene_name]:
				active[scene_name].set(key, dependencies[key])
		
		scene_parent.add_child(scene)


func _remove_scene(scene_name: StringName) -> void:
	if active.has(scene_name):
		var scene: Node = active.get(scene_name)
		scene.queue_free()
		active.erase(scene_name)
