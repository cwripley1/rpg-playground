extends Node
## Keeps the game up to date from its GitHub releases.
## It checks once by itself when the game opens, and again whenever the settings
## screen asks. "Update now" downloads the new APK into the game's own storage,
## checks it against the checksum GitHub lists, and hands it to Android's
## installer. Android then asks once to confirm (and, the first time, to allow
## this game to install apps), installs it over this copy and offers to open it.

signal checked(state: State)

enum State {
	NOT_CHECKED, CHECKING, UP_TO_DATE, UPDATE_AVAILABLE, FAILED, DEV_BUILD,
	DOWNLOADING, DOWNLOAD_FAILED, INSTALLING,
}

const REPO := "cwripley1/rpg-playground"
const LATEST_RELEASE := "https://api.github.com/repos/" + REPO + "/releases/latest"
const RELEASES_PAGE := "https://github.com/" + REPO + "/releases/latest"
const DOWNLOADS := "https://github.com/" + REPO + "/releases/download/"
const APK_NAME := "RpgPlayground.apk"
const APK_PATH := "user://update.apk"     # the game's own files, which Android's installer may read

var state := State.NOT_CHECKED
var latest_version := ""        # like "1.0.5"
var release_page := RELEASES_PAGE
var apk_url := ""               # the newest release's APK, from GitHub's answer
var apk_size := 0
var apk_sha256 := ""
var pretend_android := false    # lets screenshots show the phone's buttons

var _request: HTTPRequest
var _download: HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # keeps working while the game is paused
	_request = HTTPRequest.new()
	_request.timeout = 15.0
	add_child(_request)
	_request.request_completed.connect(_on_request_completed)
	_download = HTTPRequest.new()
	_download.timeout = 300.0
	_download.download_file = APK_PATH
	add_child(_download)
	_download.request_completed.connect(_on_download_completed)
	# An APK left from an earlier update has been installed or given up on by now.
	_remove_apk()
	# Builds from the editor have no version, so only real releases check by themselves.
	if not is_dev_build():
		check()


## The version this copy of the game was built as, like "1.0.4". The release
## workflow writes it into project.godot before it exports the APK.
func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


func is_dev_build() -> bool:
	return parse_version(current_version()).is_empty()


## Only the Android app can install an APK. Everywhere else "Update now" opens
## the release page instead.
func can_install() -> bool:
	return OS.get_name() == "Android" or pretend_android


func check() -> void:
	if state in [State.CHECKING, State.DOWNLOADING]:
		return
	state = State.CHECKING
	checked.emit(state)
	var headers := ["Accept: application/vnd.github+json", "User-Agent: RpgPlayground"]
	if _request.request(LATEST_RELEASE, headers) != OK:
		_finish(State.FAILED)


## Tapped "Update now".
func update_now() -> void:
	if state == State.DOWNLOADING:
		return
	if state == State.INSTALLING and apk_is_intact():
		install_downloaded()            # the installer was closed, so open it again
		return
	if not can_install() or apk_url.is_empty():
		open_release_page()
		return
	_remove_apk()
	state = State.DOWNLOADING
	checked.emit(state)
	if _download.request(apk_url, ["Accept: application/octet-stream", "User-Agent: RpgPlayground"]) != OK:
		_finish(State.DOWNLOAD_FAILED)


## How far the download has got, from 0 to 1, or -1 while the size isn't known.
func download_progress() -> float:
	var total := _download.get_body_size()
	if total <= 0:
		total = apk_size
	return clampf(float(_download.get_downloaded_bytes()) / total, 0.0, 1.0) if total > 0 else -1.0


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
	release_page = page if page.begins_with("https://github.com/" + REPO + "/") else RELEASES_PAGE
	_read_apk(release.get("assets", []), tag)
	var mine := parse_version(current_version())
	if mine.is_empty():
		_finish(State.DEV_BUILD)
	elif is_newer(newest, mine):
		_finish(State.UPDATE_AVAILABLE)
	else:
		_finish(State.UP_TO_DATE)


## Finds the release's APK. Only a file in this repository's own release counts.
func _read_apk(assets, tag: String) -> void:
	apk_url = ""
	apk_size = 0
	apk_sha256 = ""
	if typeof(assets) != TYPE_ARRAY:
		return
	for asset in assets:
		if typeof(asset) != TYPE_DICTIONARY or asset.get("name") != APK_NAME:
			continue
		var url := str(asset.get("browser_download_url", ""))
		if url != DOWNLOADS + tag + "/" + APK_NAME:
			continue
		apk_url = url
		apk_size = int(asset.get("size", 0))
		var digest := str(asset.get("digest", ""))
		if digest.begins_with("sha256:"):
			apk_sha256 = digest.trim_prefix("sha256:").to_lower()


func _on_download_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_remove_apk()
		_finish(State.DOWNLOAD_FAILED)
		return
	install_downloaded()


## Checks the downloaded APK and opens Android's installer with it.
func install_downloaded() -> void:
	if not apk_is_intact():
		_remove_apk()
		_finish(State.DOWNLOAD_FAILED)
		return
	_finish(State.INSTALLING)
	if OS.get_name() == "Android":
		# Godot opens a file path through the app's file provider with the APK's type,
		# which starts Android's package installer.
		if OS.shell_open(ProjectSettings.globalize_path(APK_PATH)) != OK:
			_finish(State.DOWNLOAD_FAILED)


## The file is the size GitHub said, and matches its SHA-256 when GitHub lists one.
func apk_is_intact() -> bool:
	if not FileAccess.file_exists(APK_PATH):
		return false
	var file := FileAccess.open(APK_PATH, FileAccess.READ)
	var size := file.get_length() if file else 0
	file = null
	if size == 0 or (apk_size > 0 and size != apk_size):
		return false
	return apk_sha256.is_empty() or FileAccess.get_sha256(APK_PATH) == apk_sha256


func _remove_apk() -> void:
	if FileAccess.file_exists(APK_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(APK_PATH))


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
