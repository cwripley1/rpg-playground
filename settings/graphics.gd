extends Node
## The Graphics setting: Full, or Lighter for slower phones. Lighter turns off the 2.5D
## view's heavier effects (view3d/lighter.gd): most grass blades, the sun's shadows, the glow
## and the drifting sparkles. It is kept on the phone, apart from the save files, so it stays
## the same whichever file you play.

signal changed(lighter: bool)

const SETTINGS_PATH := "user://settings.cfg"

var settings_path := SETTINGS_PATH  # the tests point this at a file of their own
var lighter := false


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var file := ConfigFile.new()
	lighter = file.load(settings_path) == OK and file.get_value("graphics", "lighter", false) == true


func set_lighter(on: bool) -> void:
	lighter = on
	var file := ConfigFile.new()
	file.load(settings_path)            # keeps any other settings already in the file
	file.set_value("graphics", "lighter", on)
	if file.save(settings_path) != OK:
		push_warning("Couldn't save the graphics setting to %s" % settings_path)
	changed.emit(on)


func toggle() -> void:
	set_lighter(not lighter)


## The words on the settings button.
func label() -> String:
	return "Graphics: Lighter" if lighter else "Graphics: Full"


## Lighter graphics only change anything where the 2.5D view is drawn.
func matters() -> bool:
	return View3D.enabled() or View3DV2.enabled()
