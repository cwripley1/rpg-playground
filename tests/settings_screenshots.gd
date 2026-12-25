extends SceneTree
## Records the settings screenshots in tests/screenshots. Needs a screen, e.g.:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script tests/settings_screenshots.gd
var out := ProjectSettings.globalize_path("res://tests/screenshots/")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://main.tscn")
	for i in 20: await process_frame
	var u = root.get_node("Updates")
	u.pretend_android = true
	var hud = current_scene.get_node("HUD")
	ProjectSettings.set_setting("application/config/version", "1.0.3")
	u.handle_release('{"tag_name": "v1.0.5", "html_url": "https://github.com/cwripley1/rpg-playground/releases/tag/v1.0.5"}')
	await shot("settings_launch_note")
	hud.open_settings()
	await shot("settings_update_ready")
	u.state = u.State.DOWNLOADING; u.apk_size = 27199796; u.checked.emit(u.state)
	await shot("settings_downloading")
	u.state = u.State.INSTALLING; u.checked.emit(u.state)
	await shot("settings_installing")
	hud.close_settings()
	ProjectSettings.set_setting("application/config/version", "1.0.5")
	u.handle_release('{"tag_name": "v1.0.5", "html_url": "https://github.com/cwripley1/rpg-playground/releases/tag/v1.0.5"}')
	hud.get_node("UpdateNotice").hide()
	await shot("settings_cog")
	hud.open_settings()
	await shot("settings_up_to_date")
	u.state = u.State.CHECKING; u.checked.emit(u.state)
	await shot("settings_checking")
	u.state = u.State.FAILED; u.checked.emit(u.state)
	await shot("settings_failed")
	quit()

func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
