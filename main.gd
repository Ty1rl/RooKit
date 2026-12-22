extends Node

signal twitch_connected

const TWITCH_AUTH_WINDOW = preload("uid://dath11x8qpyo1")

@export var twitch_chat: TwitchChat

var _auth_window: TwitchAuthWindow


func _exit_tree() -> void:
	SettingsConfig.save_window("main_window", get_window())


func _ready() -> void:
	_dpi_scaling()
	
	var user: TwitchUser = await _setup()
	if not user:
		return
	
	await _connect_chat(user)


func _dpi_scaling() -> void:
	var window := get_window()
	var screen := window.current_screen
	var factor := maxf(1.0, snappedf(DisplayServer.screen_get_dpi(screen) / 96.0, 0.25))
	if DisplayServer.get_name() in ["macOS", "Wayland"]:
		factor = DisplayServer.screen_get_scale(screen)
	
	window.content_scale_factor = factor
	window.min_size = Vector2i(Vector2(450, 250) * factor)
	
	if window.mode == Window.MODE_WINDOWED and not SettingsConfig.load_window("main_window", window):
		var usable := DisplayServer.screen_get_usable_rect(screen).size
		window.size = Vector2i(Vector2(window.size) * factor).min(usable)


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
