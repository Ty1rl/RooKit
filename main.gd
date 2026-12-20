extends Node

signal twitch_connected

const TWITCH_AUTH_WINDOW = preload("uid://dath11x8qpyo1")

@export var twitch_chat: TwitchChat

var _auth_window: TwitchAuthWindow


func _ready() -> void:
	var user: TwitchUser = await _setup()
	if not user:
		return
	
	await _connect_chat(user)


func _setup() -> TwitchUser:
	var twitch_service := TwitchService.instance
	
	var validation = await twitch_service.auth.token_handler.validate_token()
	if validation != null:
		var response_code: int = validation.response_code
		if response_code != 200 and response_code != 401: # 401 = token was revoked
			printerr("Failed to validate Twitch token. HTTP: ", response_code)
			return null
	
	var setup_success: bool = await twitch_service.setup()
	if not setup_success:
		printerr("Failed to setup Twitch")
		return null
	
	var user: TwitchUser = await twitch_service.get_current_user()
	if not user:
		printerr("Failed to get Twitch user")
		return null
	
	twitch_connected.emit()
	return user


func _connect_chat(twitch_user: TwitchUser) -> void:
	if twitch_chat == null:
		return
	
	twitch_chat.broadcaster_user = twitch_user
	await twitch_chat.subscribe()


func _on_twitch_service_device_code_requested(device_code: RefCounted) -> void:
	TwitchService.instance.token.authorized.connect(func(): if _auth_window: _auth_window.close(), CONNECT_ONE_SHOT)
	_auth_window = TWITCH_AUTH_WINDOW.instantiate()
	_auth_window.device_code = device_code
	add_child(_auth_window)
