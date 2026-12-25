extends Node
## What the hero has found: items, Spirit Gems, books, opened chests and blockers that are gone.
## It is kept on the phone in a small save file, written after every change, so it lasts
## between sessions and when you press Play again.

signal changed                  # something was found, opened, cleared or picked

const GEMS: Array[StringName] = [&"stone", &"gale", &"tide", &"ember"]
const GEM_NAMES := {&"stone": "Stone gem", &"gale": "Gale gem", &"tide": "Tide gem", &"ember": "Ember gem"}
const SAVE_PATH := "user://save.json"
## Bump this when old saves no longer fit the game. A save from an older version is
## read as a new game. Version 2: early builds handed out the sword and boots at the
## start, which the chests do now.
const SAVE_VERSION := 2

var save_path := SAVE_PATH      # the tests point this at a file of their own
var items: Array[StringName] = []
var gems: Array[StringName] = []
var opened: Array[StringName] = []     # chest names, like "StoneGroveItem"
var books: Array[StringName] = []      # books picked up, like "StoneGrove/Book3"
var cleared: Array[StringName] = []    # blocker names, like "Shrub"
var active_item: StringName = &""      # the wheel item the item button uses


func _ready() -> void:
	load_game()


## Chests call this. The first wheel item found becomes the active one.
func give_item(id: StringName) -> void:
	if id in items:
		return
	items.append(id)
	if active_item == &"" and id in Items.WHEEL:
		active_item = id
	_changed()


func has_item(id: StringName) -> bool:
	return id in items


func choose_item(id: StringName) -> void:
	if has_item(id) and id in Items.WHEEL and id != active_item:
		active_item = id
		_changed()


func give_gem(id: StringName) -> void:
	if id in GEMS and id not in gems:
		gems.append(id)
		_changed()


func has_gem(id: StringName) -> bool:
	return id in gems


func has_all_gems() -> bool:
	return gems.size() == GEMS.size()


func open_chest(chest: StringName) -> void:
	if chest not in opened:
		opened.append(chest)
		_changed()


func is_opened(chest: StringName) -> bool:
	return chest in opened


func collect_book(book: StringName) -> void:
	if book not in books:
		books.append(book)
		_changed()


func has_book(book: StringName) -> bool:
	return book in books


## How many books have been picked up in an area, like "StoneGrove".
func books_found_in(area: StringName) -> int:
	return books.filter(func(id: StringName): return String(id).begins_with(String(area) + "/")).size()


func clear_blocker(blocker: StringName) -> void:
	if blocker not in cleared:
		cleared.append(blocker)
		_changed()


func is_cleared(blocker: StringName) -> bool:
	return blocker in cleared


## Forgets everything, as for a new game, and saves that.
func reset() -> void:
	items.clear()
	gems.clear()
	opened.clear()
	books.clear()
	cleared.clear()
	active_item = &""
	_changed()


func save_game() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save to %s" % save_path)
		return
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"items": items, "gems": gems, "opened": opened, "books": books, "cleared": cleared,
		"active_item": active_item,
	}, "\t"))


## Reads the save file, if there is one. A missing or broken file means a new game.
func load_game() -> void:
	items.clear()
	gems.clear()
	opened.clear()
	books.clear()
	cleared.clear()
	active_item = &""
	if FileAccess.file_exists(save_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if data is Dictionary and int(data.get("version", 0)) >= SAVE_VERSION:
			items = _names(data.get("items"))
			gems = _names(data.get("gems")).filter(func(id): return id in GEMS)
			opened = _names(data.get("opened"))
			books = _names(data.get("books"))
			cleared = _names(data.get("cleared"))
			var active := StringName(str(data.get("active_item", "")))
			active_item = active if active in items else &""
	changed.emit()


func _names(list) -> Array[StringName]:
	var out: Array[StringName] = []
	if list is Array:
		for entry in list:
			if not StringName(str(entry)) in out:
				out.append(StringName(str(entry)))
	return out


func _changed() -> void:
	save_game()
	changed.emit()
