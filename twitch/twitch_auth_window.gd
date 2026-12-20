class_name TwitchAuthWindow
extends Window

@onready var preamble: RichTextLabel = %Preamble
@onready var code: RichTextLabel = %Code
@onready var open: Button = %Open

var device_code: OAuth.OAuthDeviceCodeResponse


func _ready() -> void:
	preamble.meta_clicked.connect(_open_browser.unbind(1))
	open.pressed.connect(_open_browser)
	close_requested.connect(get_tree().quit)
	
	var spaced_text := ""
	for c in device_code.user_code:
		spaced_text += " %s" % c
	
	code.text = "[b]%s[/b]" % spaced_text


func close() -> void:
	queue_free()


func _open_browser() -> void:
	OS.shell_open(device_code.verification_uri)
