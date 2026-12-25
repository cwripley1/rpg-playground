class_name Items
## The items the hero can carry. To add one, add its id to WHEEL, then a name and an icon.
## The sword has its own button, so it is not in the wheel.

const SWORD := &"sword"
const WHEEL: Array[StringName] = [&"boots", &"flippers", &"bombs"]

const NAMES := {
	&"sword": "Sword",
	&"boots": "Jump boots",
	&"flippers": "Flippers",
	&"bombs": "Bombs",
}


static func icon(id: StringName) -> Texture2D:
	return load("res://art/ui/icon_%s.png" % id)
