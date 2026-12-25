class_name Items
## The items the hero can carry. To add one, add its id to WHEEL, then a name and an icon.
## The sword has its own button, so it is not in the wheel.

const SWORD := &"sword"
## Sword hits that defeat a guard. Guards read it from here, so any guard scene (2D or
## 2.5D) and the tests share the one number.
const GUARD_SWORD_HITS := 2
const WHEEL: Array[StringName] = [&"boots", &"flippers", &"bombs"]

const NAMES := {
	&"sword": "Sword",
	&"boots": "Jump boots",
	&"flippers": "Flippers",
	&"bombs": "Bombs",
}


static func icon(id: StringName) -> Texture2D:
	return load("res://art/ui/icon_%s.png" % id)
