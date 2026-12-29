extends Node
## What the hero has found: items, Spirit Gems, books, opened chests and blockers that are gone.
## It is kept on the phone in one of three save files, picked on the start screen and
## written after every change, so it lasts between sessions and when you press Play again.
## A friend who joins a co-op game plays the host's progress instead and saves nothing.

signal changed                  # something was found, opened, cleared or picked

const GEMS: Array[StringName] = [&"stone", &"gale", &"tide", &"ember"]
const GEM_NAMES := {&"stone": "Stone gem", &"gale": "Gale gem", &"tide": "Tide gem", &"ember": "Ember gem"}
const SLOT_COUNT := 3
const SLOT_PATH := "user://save_%d.json"   # save file 1, 2 or 3
const OLD_SAVE_PATH := "user://save.json"  # the one save file before there were three
const BOOKS_IN_GAME := 20       # five in each area, for the start screen's count
const BASE_HEARTS := 3          # as Player.base_hearts, for the start screen's count
## Bump this when old saves no longer fit the game. A save from an older version is
## read as a new game. Version 2: early builds handed out the sword and boots at the
## start, which the chests do now.
const SAVE_VERSION := 2

var slot := 1                   # the save file in use, or 0 for a joiner playing the host's game
var slot_pattern := SLOT_PATH   # the tests point the three save files somewhere of their own
var save_path := SLOT_PATH % 1  # the tests point this at a file of their own
var saving := true              # false while playing a friend's game: nothing is written
var items: Array[StringName] = []
var gems: Array[StringName] = []
var opened: Array[StringName] = []     # chest names, like "StoneGroveItem"
var books: Array[StringName] = []      # books picked up, like "StoneGrove/Book3"
var cleared: Array[StringName] = []    # blocker names, like "Shrub"
var active_item: StringName = &""      # the wheel item the item button uses
var story: Array[StringName] = []      # story moments already shown, like "opening" (story/story.gd)
var dungeon: Array[StringName] = []    # dungeon state flags, like "rsh_mossgate_open"
var dungeon_visited: Array[StringName] = []  # dungeon room ids already seen, for the dungeon map
var coins := 0                  # gold coins collected from defeated guards
var sword_level := 0            # 0 = base (1 dmg), 1 = Honed (2 dmg), 2 = Spirit (3 dmg)
var spawn_at: StringName = &""         # transient spawn point when changing between overworld and dungeon


func _ready() -> void:
	move_old_save()
	load_game()


# --- Save files -------------------------------------------------------------

## Before there were three save files there was one. It becomes save file 1, once.
func move_old_save(old_path := OLD_SAVE_PATH, new_path := SLOT_PATH % 1) -> void:
	if FileAccess.file_exists(old_path) and not FileAccess.file_exists(new_path):
		var dir := DirAccess.open(old_path.get_base_dir())
		if dir == null or dir.rename(old_path, new_path) != OK:
			push_warning("Couldn't move %s to %s" % [old_path, new_path])


func slot_path(number: int) -> String:
	return slot_pattern % number


## Plays from save file 1, 2 or 3: loads it, or starts a new game if it's empty.
func use_slot(number: int) -> void:
	slot = clampi(number, 1, SLOT_COUNT)
	save_path = slot_path(slot)
	saving = true
	load_game()


## What a save file holds, for the start screen, without loading it: empty, or how
## many gems, books and items it has found, and how many hearts the hero has.
func slot_summary(number: int) -> Dictionary:
	var data := _read(slot_path(number))
	if data.is_empty():
		return {"empty": true}
	var gem_list := _names(data.get("gems")).filter(func(id): return id in GEMS)
	var summary := {
		"empty": false,
		"gems": gem_list.size(),
		"found_gems": gem_list,
		"books": _names(data.get("books")).size(),
		"items": _names(data.get("items")).size(),
	}
	# Hearts aren't saved: the hero has three, and one more for each gem (Player.max_health).
	summary["hearts"] = BASE_HEARTS + gem_list.size()
	return summary


## Deletes a save file. If it's the one in use, that game starts over too.
func delete_slot(number: int) -> void:
	var path := slot_path(number)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if saving and path == save_path:
		_clear()
		changed.emit()


## Joining a friend's game: play what the host has found, and write nothing to this
## phone's save files. use_slot() goes back to saving.
func play_friends_game(data: Dictionary) -> void:
	slot = 0
	saving = false
	_apply(data if _fits(data) else {})


## Everything found so far, as it is saved. The host sends this to a joining friend.
func to_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"items": items, "gems": gems, "opened": opened, "books": books, "cleared": cleared,
		"active_item": active_item, "story": story, "dungeon": dungeon,
		"dungeon_visited": dungeon_visited, "coins": coins, "sword_level": sword_level,
	}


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


## Story moments (story/story.gd) are shown once per save.
func mark_story(id: StringName) -> void:
	if id in story:
		return
	story.append(id)
	_changed()


func has_seen_story(id: StringName) -> bool:
	return id in story


func clear_blocker(blocker: StringName) -> void:
	if blocker not in cleared:
		cleared.append(blocker)
		_changed()


func is_cleared(blocker: StringName) -> bool:
	return blocker in cleared


func set_dungeon(flag: StringName) -> void:
	if flag not in dungeon:
		dungeon.append(flag)
		_changed()


func has_dungeon(flag: StringName) -> bool:
	return flag in dungeon


func mark_dungeon_room(room_id: StringName) -> void:
	if room_id not in dungeon_visited:
		dungeon_visited.append(room_id)
		_changed()


func has_visited_dungeon_room(room_id: StringName) -> bool:
	return room_id in dungeon_visited


func add_coins(amount := 1) -> void:
	if amount <= 0:
		return
	coins += amount
	_changed()


## Spends `amount` gold coins if the hero has enough. Returns true when paid.
func spend_coins(amount: int) -> bool:
	if amount <= 0 or coins < amount:
		return false
	coins -= amount
	_changed()
	return true


## Upgrades sword power one level (max Items.SWORD_UPGRADE_COSTS.size()).
func upgrade_sword() -> int:
	sword_level = mini(sword_level + 1, Items.SWORD_UPGRADE_COSTS.size())
	_changed()
	return sword_level


## Forgets everything, as for a new game, and saves that.
func reset() -> void:
	_clear()
	_changed()


func save_game() -> void:
	if not saving:
		return
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save to %s" % save_path)
		return
	file.store_string(JSON.stringify(to_data(), "\t"))


## Reads the save file, if there is one. A missing or broken file means a new game.
func load_game() -> void:
	_apply(_read(save_path))


## A save file's contents, or {} if it's missing, broken or from an older version.
func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if _fits(data) else {}


func _fits(data) -> bool:
	return data is Dictionary and int(data.get("version", 0)) >= SAVE_VERSION


## Takes everything found from saved data ({} is a new game) and tells the game.
func _apply(data: Dictionary) -> void:
	_clear()
	if not data.is_empty():
		items = _names(data.get("items"))
		gems = _names(data.get("gems")).filter(func(id): return id in GEMS)
		opened = _names(data.get("opened"))
		books = _names(data.get("books"))
		cleared = _names(data.get("cleared"))
		var active := StringName(str(data.get("active_item", "")))
		active_item = active if active in items else &""
		story = _names(data.get("story"))
		dungeon = _names(data.get("dungeon"))
		dungeon_visited = _names(data.get("dungeon_visited"))
		coins = maxi(0, int(data.get("coins", 0)))
		sword_level = clampi(int(data.get("sword_level", 0)), 0, Items.SWORD_UPGRADE_COSTS.size())
		# A game saved before the story was told has already begun: skip the opening.
		if not data.has("story") and not (items.is_empty() and gems.is_empty() and books.is_empty()):
			story.append(&"opening")
	changed.emit()


func _clear() -> void:
	items.clear()
	gems.clear()
	opened.clear()
	books.clear()
	cleared.clear()
	story.clear()
	dungeon.clear()
	dungeon_visited.clear()
	coins = 0
	sword_level = 0
	active_item = &""
	spawn_at = &""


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
