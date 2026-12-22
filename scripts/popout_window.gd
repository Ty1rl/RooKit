extends Window

@onready var preview: Control = %PreviewMargin


func _exit_tree() -> void:
	if visible:
		SettingsConfig.save_window("popout_window", self)


func _ready() -> void:
	close_requested.connect(_on_close_requested)
	
	if SettingsConfig.preview_popped_out:
		_restore_popout.call_deferred()


func _on_close_requested() -> void:
	_set_popped_out(false)


func _on_popout_button_pressed() -> void:
	_set_popped_out(true)


func _restore_popout() -> void:
	SettingsConfig.load_window("popout_window", self)
	preview.visible = false
	show()


func _set_popped_out(popped_out: bool) -> void:
	preview.visible = not popped_out
	
	if popped_out:
		show()
	else:
		hide()
	
	SettingsConfig.set_preview_popped_out(popped_out)
