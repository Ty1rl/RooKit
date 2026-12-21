extends ItemList

@export var main: Node
@export var scene_parent: Node
@export var twitch_chat: TwitchChat
@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var jade_coin: JadeCoin
@export var sub_viewport: SubViewport

@onready var dependencies := {
	&"twitch_chat": twitch_chat,
	&"punch_clock": punch_clock,
	&"stream_status": stream_status,
	&"jade_coin": jade_coin,
}

var scenes: Dictionary[StringName,String] = {
	&"Blank" : "",
	&"Clock-in" : "uid://b2fq8v2ed247x",
	&"Clock-in Overlay" : "uid://brcxplrppn8u5",
	&"Bongos" : "uid://0s23bgajhsy0",
	&"Snowball Fight" : "uid://bqdtuu8fretua"
}

var active_scene: Node


func _ready() -> void:
	item_selected.connect(_on_item_selected)
	
	for scene_name in scenes.keys():
		var idx := add_item(scene_name)
		set_item_tooltip_enabled(idx, false)
	
	await main.twitch_connected
	
	select(1)
	_switch_to(get_item_text(1))


func _on_item_selected(index: int) -> void:
	if not scene_parent:
		printerr("SceneSwitcher: scene parent not set")
		return
	
	var scene_name := get_item_text(index)
	if scene_name == &"Blank":
		sub_viewport.transparent_bg = true
		active_scene.queue_free()
		active_scene = null
	else:
		_switch_to(scene_name)


func _switch_to(scene_name: StringName) -> void:
	#TODO Not this
	if scene_name == &"Snowball Fight" or scene_name == &"Clock-in":
		sub_viewport.transparent_bg = false
	else:
		sub_viewport.transparent_bg = true
	
	if active_scene:
		active_scene.queue_free()
	
	active_scene = load(scenes[scene_name]).instantiate()
	
	for key in dependencies:
		if key in active_scene:
			active_scene.set(key, dependencies[key])
	
	scene_parent.add_child(active_scene)


#func _on_multi_selected(index: int, selected: bool) -> void:
	#if not scene_parent:
		#printerr("SceneSwitcher: scene parent not set")
		#return
	#
	#var selected_name: StringName = get_item_text(index)
	#if selected:
		#_add_scene(selected_name)
	#else:
		#_remove_scene(selected_name)


#func _add_scene(scene_name: StringName) -> void:
	#if not active_scene.has(scene_name):
		#var scene: Node = load(scenes.get(scene_name)).instantiate()
		#active_scene[scene_name] = scene
		#scene_parent.add_child(scene)


#func _remove_scene(scene_name: StringName) -> void:
	#if active_scene.has(scene_name):
		#var scene: Node = active_scene.get(scene_name)
		#scene.queue_free()
		#active_scene.erase(scene_name)
