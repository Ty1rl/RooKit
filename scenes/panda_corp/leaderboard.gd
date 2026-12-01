extends Control

@export var jade_coin: JadeCoin
@export var update_rate: int = 60

@onready var leader_names: RichTextLabel = %LeaderNames
@onready var leader_balances: RichTextLabel = %LeaderBalances


func _ready() -> void:
	_loop.call_deferred()


func _loop() -> void:
	while is_inside_tree():
		_update()
		await get_tree().create_timer(update_rate).timeout


func _update() -> void:
	var top_five := _get_top(5, jade_coin.user_balances)
	var display_names = []
	for user in top_five:
		display_names.append(await _get_display_name(user))
	
	leader_names.text = ""
	leader_balances.text = ""
	
	var i: int = 0
	for user in top_five:
		leader_names.text += "[b]%s[/b]\n" % display_names[i]
		leader_balances.text += "[b]%s[/b]\n" % str(jade_coin.get_user_balance(user))
		i += 1


func _get_top(num: int, dict: Dictionary) -> Array:
	var keys := dict.keys()
	keys.sort_custom(func(a, b): return dict[a] > dict[b])
	return keys.slice(0, num)


func _get_display_name(user_id: String) -> String:
	var user: TwitchUser = await TwitchService.instance.get_user_by_id(user_id)
	if user != null:
		return user.display_name
	return "Unknown"
