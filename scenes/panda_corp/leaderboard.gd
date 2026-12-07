extends Control

@export var jade_coin: JadeCoin
@export var update_rate: int = 60

@onready var leader_names: RichTextLabel = %LeaderNames
@onready var leader_balances: RichTextLabel = %LeaderBalances


func _ready() -> void:
	_update_loop.call_deferred()


func _update_loop() -> void:
	while is_inside_tree():
		_update()
		await get_tree().create_timer(update_rate, true, false, true).timeout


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
		leader_balances.text += "[b]%s[/b]\n" % jade_coin.get_user_balance(user).to_metric_symbol(true)
		i += 1


func _get_top(num: int, dict: Dictionary) -> Array[String]:
	var top: Array[String] = []
	if num <= 0:
		return top
	
	for user_id: String in dict:
		var balance: BigNumber = dict[user_id]
		
		# List is full and this isn't better than the last place.
		if top.size() == num and not balance.is_greater_than(dict[top[-1]]):
			continue
		
		# Find the insert position, walk up from the bottom.
		var i := top.size()
		while i > 0 and balance.is_greater_than(dict[top[i - 1]]):
			i -= 1
		top.insert(i, user_id)
		
		if top.size() > num:
			top.pop_back()
	
	return top


func _get_display_name(user_id: String) -> String:
	var user: TwitchUser = await TwitchService.instance.get_user_by_id(user_id)
	if user != null:
		return user.display_name
	return "Unknown"
