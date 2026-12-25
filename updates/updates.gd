extends Node
## Asks GitHub whether a newer release of the game is out.
## It checks once by itself when the game opens, and again whenever the settings
## screen asks. It never downloads or installs anything: "Get the update" opens
## the release page, and Obtainium (or Android's installer) installs the new APK.
## The game doesn't ask to install apps, because Play Protect blocks a game that
## can (see PR #41 and the PR that took it out).

signal checked(state: State)

enum State { NOT_CHECKED, CHECKING, UP_TO_DATE, UPDATE_AVAILABLE, FAILED, DEV_BUILD }

const LATEST_RELEASE := "https://api.github.com/repos/cwripley1/rpg-playground/releases/latest"
const RELEASES_PAGE := "https://github.com/cwripley1/rpg-playground/releases/latest"
const OLD_APK := "user://update.apk"     # left by 1.0.21 to 1.0.2x, which downloaded updates

var state := State.NOT_CHECKED
var latest_version := ""        # like "1.0.5"
var release_page := RELEASES_PAGE

var _request: HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # keeps working while the game is paused
	_request = HTTPRequest.new()
	_request.timeout = 15.0
	add_child(_request)
	_request.request_completed.connect(_on_request_completed)
	if FileAccess.file_exists(OLD_APK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_APK))
	# Builds from the editor have no version, so only real releases check by themselves.
	if not is_dev_build():
		check()


## The version this copy of the game was built as, like "1.0.4". The release
## workflow writes it into project.godot before it exports the APK.
func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


func is_dev_build() -> bool:
	return parse_version(current_version()).is_empty()


func check() -> void:
	if state == State.CHECKING:
		return
	state = State.CHECKING
	checked.emit(state)
	var headers := ["Accept: application/vnd.github+json", "User-Agent: RpgPlayground"]
	if _request.request(LATEST_RELEASE, headers) != OK:
		_finish(State.FAILED)


## Tapped "Get the update": opens the newest release in the phone's browser.
func open_release_page() -> void:
	OS.shell_open(release_page)


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(State.FAILED)
		return
	handle_release(body.get_string_from_utf8())


## Reads GitHub's answer about the newest release. Kept separate so tests can
## hand it a made-up answer.
func handle_release(json_text: String) -> void:
	var json := JSON.new()
	var release = json.data if json.parse(json_text) == OK else null
	if typeof(release) != TYPE_DICTIONARY:
		_finish(State.FAILED)
		return
	var tag := str(release.get("tag_name", ""))
	var newest := parse_version(tag)
	if newest.is_empty():
		_finish(State.FAILED)
		return
	latest_version = tag.trim_prefix("v")
	var page := str(release.get("html_url", ""))
	release_page = page if page.begins_with("https://github.com/") else RELEASES_PAGE
	var mine := parse_version(current_version())
	if mine.is_empty():
		_finish(State.DEV_BUILD)
	elif is_newer(newest, mine):
		_finish(State.UPDATE_AVAILABLE)
	else:
		_finish(State.UP_TO_DATE)


func _finish(new_state: State) -> void:
	state = new_state
	checked.emit(state)


## "v1.0.12" or "1.0.12" becomes [1, 0, 12]. Anything else becomes [].
static func parse_version(text: String) -> Array[int]:
	var parts: Array[int] = []
	for piece in text.strip_edges().trim_prefix("v").split("."):
		if not piece.is_valid_int():
			return []
		parts.append(piece.to_int())
	return parts


static func is_newer(a: Array[int], b: Array[int]) -> bool:
	for i in max(a.size(), b.size()):
		var x := a[i] if i < a.size() else 0
		var y := b[i] if i < b.size() else 0
		if x != y:
			return x > y
	return false
