class_name StoryLines
extends RefCounted
## Every line of the story "The Keeper of Lanternvale", in one place so it is easy to
## change. Kit is a grumpy wisp of pale green smoke who lives in Maren's lantern; Maren,
## the old Keeper, was turned to stone at the shrine door; Corvin, her first apprentice,
## wanted the four Spirit Gems pressed into one so that nothing would ever change again.
##
## A line is [speaker, text]. The speakers are KIT, CORVIN and PAGE (Maren's journal,
## read out by Kit).

const KIT := &"kit"
const CORVIN := &"corvin"
const PAGE := &"page"

const NAMES := {KIT: "Kit", CORVIN: "Corvin", PAGE: "Maren's journal"}

## A new save: Kit wakes the hero in the Life Tree glade and gives the quest.
const OPENING := [
	[KIT, "Up. Now. Something's wrong."],
	[KIT, "It's me, Kit. I live in Maren's lantern. Don't stare."],
	[KIT, "Look at her. Maren is stone, mid-stride, lantern up. And the Life Tree is going grey."],
	[KIT, "The gems are gone from their stands. Corvin was here. Her first apprentice."],
	[KIT, "He wants the four gems pressed into one, so nothing ever changes again. No winter. No goodbyes."],
	[KIT, "Maren flung the gems to the valley's four corners first. It cost her everything."],
	[KIT, "Bring the gems home before the tree goes grey. I'm coming. Someone has to stop you falling off things."],
	[KIT, "Stone Grove is west of the glade. Tap me if you get lost."],
]

## The first journal page found in each area. Kit says this before reading it.
const AREA_FIRST := {
	&"StoneGrove": [KIT, "One of Maren's journal pages. Five in each place, she always said. They'll lead us to her chest."],
	&"GaleCliffs": [KIT, "More of her pages, up here in the wind. Hold on to it."],
	&"TideLake": [KIT, "This one's damp. Maren never could keep a page dry."],
	&"EmberCaves": [KIT, "Warm in here. Her last pages should be close."],
}

## Maren's journal: five pages in each area, read in the order they are found. They tell
## Corvin's story, and the last pages in the Ember Caves hold Maren's secret.
const PAGES := {
	&"StoneGrove": [
		"A boy came to the shrine today, cold to the bone. His name is Corvin. His family did not survive the winter.",
		"Corvin sweeps the roots without being asked. He watches the Life Tree's leaves fall as if each one hurts him.",
		"He asked me why the tree must lose its leaves at all. I told him that is how it makes room for spring.",
		"He did not like that answer. I am not sure I like it either, some nights.",
		"I have made Corvin my apprentice. He learns quickly. Too quickly, perhaps.",
	],
	&"GaleCliffs": [
		"Corvin climbs the cliffs to watch the weather turn. He says the wind steals things.",
		"He asked if the Gale gem could hold the wind still. I told him a still wind is no wind at all.",
		"He has started reading the oldest books, the ones about pressing gems together.",
		"I found his notes. One gem made of four, to stop the seasons where they stand. No more endings.",
		"I took the notes from him. He looked at me as if I were the winter.",
	],
	&"TideLake": [
		"Corvin has gone. He left the shrine at night and took nothing but his anger.",
		"I hear of him from the lake folk. He asks about the gems and how they are kept.",
		"I am old. My legs are slow now, and the lantern is heavy. I worry about who will keep the shrine.",
		"I have watched the child who sweeps my roots each morning. Patient. Kind. Curious about every path.",
		"If Corvin comes, I will scatter the gems before he can take them. Whatever it costs.",
	],
	&"EmberCaves": [
		"The caves stay warm because the Ember gem keeps them. Fire must burn down to give its warmth.",
		"I have written down the spell that scatters the gems. It needs all a Keeper has left.",
		"Here is my secret. I chose you long ago, the one who sweeps the roots.",
		"Only someone who has walked the whole valley can carry the gems home without wanting to keep them.",
		"Do not wake me with them. Let the seasons turn. Keep the shrine, and keep Kit out of trouble.",
	],
}

## Kit after the secret page (the fourth Ember Caves page found, or later).
const SECRET_AFTER := [KIT, "..."]

## A line from Kit for each Spirit Gem found.
const GEMS := {
	&"stone": [KIT, "The Stone gem. The ground feels firmer already. The tree looks a bit less grey, too."],
	&"gale": [KIT, "The Gale gem. Can you feel the air move? Good. Don't fall off the cliff now."],
	&"tide": [KIT, "The Tide gem. The lake will settle. You're dripping on me."],
	&"ember": [KIT, "The Ember gem. That's all four. Home, now. Through the shrine door."],
}

## Corvin, inside the inner shrine, once the hero walks in without all four gems.
const CORVIN_WAITING := [
	[CORVIN, "You again. Her little sweeper."],
	[CORVIN, "Bring me every gem, and I will make sure nothing in this valley ever ends."],
	[KIT, "Don't listen to him. We need all four gems first."],
]

## Corvin, once the hero walks in with all four gems.
const CORVIN_LAST := [
	[CORVIN, "Give them to me. Keep everything as it is."],
	[CORVIN, "Keep her as she is. You could keep Maren, just as she is, forever."],
	[KIT, "She told us what she wanted. Put them on their stands."],
]

## After the gems are on their stands and the Life Tree is green again.
const ENDING := [
	[KIT, "Look. Light all the way up to the last leaf. The seasons are turning."],
	[CORVIN, "I only wanted no one to be lost."],
	[KIT, "His grey's gone. Just an old man now, crying for the first time in years."],
	[KIT, "Maren isn't waking. She knew she wouldn't. You keep the shrine now."],
	[KIT, "And I'm back in the lantern. Somebody has to complain about the dust."],
]

## The end message, once Kit has had the last word.
const END_MESSAGE := "The seasons turn again!"


## What Kit says when you talk to it: the next thing to do, from what has been found.
## items and gems are Progress's lists; area is where the hero is ("" between areas);
## pages_left is how many journal pages are left in that area (-1 if none there).
static func hint(items: Array, gems: Array, area: String, pages_left: int) -> String:
	if gems.size() >= 4:
		return "All four gems. Take them home, through the shrine door. The cracked rock won't stop bombs."
	if area != "" and area != "Shrine" and pages_left > 0:
		return "%d of Maren's pages left around here. Keep looking." % pages_left
	if not &"sword" in items:
		return "Stone Grove is west of the glade. Find Maren's five pages there."
	if not &"boots" in items:
		return "That sword will cut the shrubs on the north path. Gale Cliffs is up there."
	if not &"flippers" in items:
		return "East, past the broken bridge, is Tide Lake. Those boots can jump the holes."
	if not &"bombs" in items:
		return "The Ember Caves are south, behind the deep water. You can swim now. Go on."
	return "You still need %d more gems. Check the places you've been for chests you haven't opened." % (4 - gems.size())
