# Puzzle primitives

A catalog of the small building blocks that top-down adventure games use to make
dungeon and overworld puzzles, gathered from the 2D and 2.5D Zelda games (A Link to
the Past, Link's Awakening, the Oracle games, Minish Cap, A Link Between Worlds,
Phantom Hourglass, Spirit Tracks) and games in the same family (Tunic, Death's Door,
Ittle Dew, Hyper Light Drifter, Alundra, Secret of Mana, Pokémon gyms, Chip's
Challenge). Everything here is described in our own words as general mechanics, so
we can build our own versions for RPG Playground.

Each primitive is one **verb + one thing that changes**. Real puzzles come from
combining two or three of them. The recipes near the end show how.

## How to read an entry

- **What it is:** the object or rule.
- **Trigger and solve:** what the player does, and what "solved" looks like.
- **Variations and combos:** common twists, and what it pairs well with.
- **For RPG Playground:** where it could fit our four areas, four items and co-op.

## The puzzle loop

Almost every room in these games follows the same five beats. Keep them in mind
when building any of the primitives below.

1. **Goal:** the player sees what they want (a door, a chest, a ledge).
2. **Clue:** something in the room hints at how (a crack, an unlit torch, a mark on the floor).
3. **Verb:** the player uses a move or item on it.
4. **State change:** something in the world changes (a door opens, water drops).
5. **Confirmation:** a sound, a flash or a camera pan tells them it worked.

The confirmation beat matters most. Our chest fanfare and the "beep" when a book is
found already do this, and every new puzzle piece should get its own sound.

---

## A. Switches and triggers

### A1. Floor switch, held
- **What it is:** a plate in the floor that is only "on" while something weighs it down.
- **Trigger and solve:** stand on it, or put a block, pot, statue or a second player on it. The door stays open only while it is held.
- **Variations and combos:** the door is across the room, so the player needs something else to hold the plate (A1 + B1 block). Two plates far apart that must both be held at once.
- **For RPG Playground:** a natural first co-op puzzle: one player holds the plate, the other walks through. Solo players push a mossy standing stone onto it in Stone Grove.

### A2. Floor switch, latching
- **What it is:** a plate that stays pressed once stepped on.
- **Trigger and solve:** step on it once. Usually it is hidden, under a pot or bush, or behind a block.
- **Variations and combos:** hidden under a shrub the sword has to cut (A2 + D3). Several latching plates that must all be found to open one door.
- **For RPG Playground:** cheap to build and good for teaching. A plate under a shrub at the start of Gale Cliffs teaches "cut everything".

### A3. Timed switch
- **What it is:** any switch that undoes itself after a countdown, often with a ticking sound.
- **Trigger and solve:** set things up first (clear the route, line up), then press it and race to the door, chest or bridge before time runs out.
- **Variations and combos:** a timed bridge over holes that the jump boots can shortcut. A timed door behind a block the player has to push out of the way first.
- **For RPG Playground:** good in Gale Cliffs with the boots: hit the switch, then jump a gap to reach a ledge before the platform drops.

### A4. Two-state toggle switch (crystal)
- **What it is:** a switch, often a crystal or orb, that flips every linked barrier between two states, such as "red up, blue down" and back. Hitting it again flips it back.
- **Trigger and solve:** hit it with the sword or a thrown or fired object. The puzzle is working out which state you need on which side of the room, since a barrier that helps here blocks you there.
- **Variations and combos:** crystals that can only be reached from one state, so the player has to plan the order. Raised barriers used as walls to stand on. A crystal hit from across a gap with a projectile.
- **For RPG Playground:** a strong fit for the Ember Caves. The two states could be "lit" and "dark" rock pillars. In co-op, one player can flip it for the other.

### A5. Target switch (eye, gem, bullseye)
- **What it is:** a target on a wall or statue that only reacts to a ranged hit.
- **Trigger and solve:** find a line of sight and hit it with a projectile, thrown pot, bomb blast or boomerang. Some eyes close when the player looks at them or faces them.
- **Variations and combos:** several eyes that must all be hit within a few seconds. An eye that only shows from a ledge reached with the jump boots. A target behind bars that a bounced or reflected shot reaches.
- **For RPG Playground:** we have no projectile yet. A thrown pot or a rock picked up near the target would work, and a future slingshot or Kit's spark would open lots of these.

### A6. Lever or pull switch
- **What it is:** a lever, chain or handle that the player pulls or flips by hand.
- **Trigger and solve:** walk up and press the action button. Often a lever is out of reach, behind a gap or on a high ledge.
- **Variations and combos:** a lever that changes something in another room (the player has to go see what changed). Several levers that each change one thing, read together like a lock.
- **For RPG Playground:** it can reuse the chest button (E / the on-screen button). Good for the hub: a lever in each area that opens a shortcut back to the shrine.

### A7. Sequence switches
- **What it is:** several switches that work only when pressed in the right order. A wrong press resets them all.
- **Trigger and solve:** find the order from a clue (a mural, numbers on statues, a book, a melody) and press them in turn.
- **Variations and combos:** the clue is in one of the five journal pages. The order follows the gems or the seasons.
- **For RPG Playground:** very on-theme. One of Maren's pages could say "earth, wind, water, fire", and four standing stones near the shrine light up in that order.

### A8. All-at-once switches
- **What it is:** two or more switches that must be on at the same time.
- **Trigger and solve:** for one player, it means blocks, statues or a timed switch. For two players, each stands on one.
- **Variations and combos:** plates on opposite sides of a wall, so co-op players can't see each other and have to talk.
- **For RPG Playground:** the clearest co-op puzzle we can build. Solo play needs a fallback, such as a block that can be pushed onto the second plate.

### A9. Hidden switch
- **What it is:** a switch that isn't visible until something reveals it.
- **Trigger and solve:** cut grass, lift a pot, bomb a wall, light a dark room, or look for a clue on the floor.
- **Variations and combos:** a slightly different floor tile or a small crack hints at it. A book says where to look.
- **For RPG Playground:** fits the hidden chests we already have. Make the clue fair: a visible tell on the tile or a hint in a book.

### A10. Placed-item switch (pedestal)
- **What it is:** a pedestal, socket or altar that wants a specific object placed on it: an orb, a statue, a gem or a key-like item.
- **Trigger and solve:** carry the object there. Often the object is somewhere else in the area, so the player has to fetch it and bring it back without dropping it.
- **Variations and combos:** the object is heavy and slows the player. The object can't be carried over holes or water, so the route matters. Two pedestals with two objects that look alike.
- **For RPG Playground:** the shrine ending already is this primitive (four gems on four stands). Smaller versions in each area would teach it before the ending.

---

## B. Things you move

### B1. Push block
- **What it is:** a block that slides one tile per push, and can't be pulled back.
- **Trigger and solve:** push it onto a plate, into a hole to make a floor, or out of the way. The challenge is not getting it stuck in a corner.
- **Variations and combos:** blocks that only move in certain directions (marked with arrows). Blocks that push once and lock. Blocks that drop into a hole and become floor. A reset tile or leaving the room puts blocks back.
- **For RPG Playground:** a mossy standing stone in Stone Grove. Always give a reset (leaving the room) so a stuck block never blocks progress.

### B2. Pull block (and push-pull)
- **What it is:** a block the player can grab and pull toward themselves.
- **Trigger and solve:** grab with the action button and walk backward. It solves "stuck in a corner" problems and allows trickier layouts.
- **Variations and combos:** heavy blocks that need an item (gloves, bracelet) to move at all.
- **For RPG Playground:** later, if we add a strength item. Not needed for the skeleton.

### B3. Ice block or slide
- **What it is:** a block (or the player) that keeps sliding until it hits something.
- **Trigger and solve:** plan pushes so the block stops in the right place, using walls and other blocks as stoppers.
- **Variations and combos:** sliding blocks on an ice floor (see F5). Blocks that melt near fire.
- **For RPG Playground:** good contrast between areas: slide puzzles on wet stone in Tide Lake.

### B4. Lift and throw (pots, rocks, bushes)
- **What it is:** small objects the player picks up and throws. They break on landing.
- **Trigger and solve:** throw onto a plate, at a target (A5), at an enemy, or into a hole. Breaking one may drop a key or reveal a switch.
- **Variations and combos:** pots that return when the player leaves the room. A pot that has to be carried across the room on a timer.
- **For RPG Playground:** cut shrubs already break. Adding a pick-up rock gives us projectiles before we add a weapon for them.

### B5. Rolling ball or boulder
- **What it is:** a ball the player pushes or kicks that rolls until it stops.
- **Trigger and solve:** roll it into a hole, into a goal, or into a switch. Some boulders roll on their own as a hazard.
- **Variations and combos:** a ball that rolls down a slope on its own and has to be blocked or redirected.
- **For RPG Playground:** a falling-rock hazard on Gale Cliffs.

### B6. Rotating object (statue, pipe, mirror)
- **What it is:** an object that turns 90 degrees each time it is hit or pushed.
- **Trigger and solve:** turn statues so they all face one spot, or turn pipes or mirrors so a beam or water flow connects.
- **Variations and combos:** statues whose gaze opens a door when they all look at it. Mirrors for light beams (C4).
- **For RPG Playground:** four statues turned to face the shrine, one per gem.

### B7. Moving platform
- **What it is:** a floor piece that moves along a fixed path over holes, water or lava.
- **Trigger and solve:** time the jump on, ride it, step off at the right spot. Some only start moving when stood on or when a switch is pressed.
- **Variations and combos:** several platforms in sequence with a different speed for each. A platform the player sends with a switch, then has to catch. A platform that carries a block onto a plate.
- **For RPG Playground:** a raft on Tide Lake, or a rising ledge on Gale Cliffs. Watch out in co-op: each player has to see the platform in the same place, so it needs to sync.

---

## C. Fire, light and dark

### C1. Light every torch
- **What it is:** unlit torches. When all of them are lit, a door opens or a chest appears.
- **Trigger and solve:** carry fire to each one: a fire item, a burning stick, a thrown lit object, or an existing torch.
- **Variations and combos:** torches go out after a few seconds, so they must all be lit within a time limit. Lit and unlit torches that must be matched to a pattern. Some torches must stay unlit.
- **For RPG Playground:** the classic Ember Caves puzzle. Kit, the wisp in Maren's lantern, could be the flame source.

### C2. Carry the flame
- **What it is:** fire that has to be moved from where it is to where it is needed.
- **Trigger and solve:** light a stick, lantern or arrow at one torch and walk it to another without passing through water or wind.
- **Variations and combos:** the flame goes out after a set number of steps. Wind gusts blow it out. Jumping into water puts it out.
- **For RPG Playground:** pairs nicely with Gale Cliffs (wind) and Tide Lake (water) as obstacles.

### C3. Burn it away (webs, vines, dry grass, ice)
- **What it is:** an obstacle that only fire removes.
- **Trigger and solve:** bring fire to it. Fire may spread across dry grass and burn more than the player meant to.
- **Variations and combos:** burning grass reveals a hidden plate (A9). Fire melts an ice block (B3) or frozen water into a path.
- **For RPG Playground:** webs at the mouth of the inner Ember Caves, burned with Kit's flame. This is a different "blocker" tile type, like our shrubs, holes, deep water and cracked rock.

### C4. Light beam and mirrors
- **What it is:** a beam of light from one source that has to reach a receiver.
- **Trigger and solve:** turn, push or place mirrors so the beam bends around corners to the receiver. Things that block the beam have to be moved.
- **Variations and combos:** players can stand in the beam to block it. Beam colors that must match a receiver.
- **For RPG Playground:** a larger puzzle for the shrine or Ember Caves. It could be how the Life Tree's light reaches its leaves at the ending.

### C5. Dark room
- **What it is:** a room the player can barely see in without a light.
- **Trigger and solve:** carry a light, light torches to see the layout, or follow a faint sound. Hidden things show only in the light.
- **Variations and combos:** light reveals invisible floor or ghost enemies. Light that grows as more torches are lit.
- **For RPG Playground:** Kit's lantern glow is a perfect fit, and the 2.5D view can show lighting well.

### C6. Put it out
- **What it is:** fire or a hazard that needs water or wind to clear.
- **Trigger and solve:** push water into it, let wind blow through, or drop something on it.
- **Variations and combos:** the reverse of C1: a lit torch must be put out to open the way.
- **For RPG Playground:** a lava or fire tile in the Ember Caves that the Tide element cools once that gem is held.

---

## D. Breaking things

### D1. Bombable wall or floor
- **What it is:** a wall or floor with a visible crack that breaks with a blast.
- **Trigger and solve:** place a bomb next to it and step back. Behind it is a passage, a shortcut or a secret room.
- **Variations and combos:** cracks that are hard to see, hinted by a sound when hit with the sword. A bombed floor that drops to a lower room. Walls that heal when the player leaves.
- **For RPG Playground:** already in the game as the cracked rock blocker and the shrine wall. Add a "tap the wall" sound with the sword to hint at hidden cracks.

### D2. Chain explosion
- **What it is:** explosives (bomb plants, barrels) that set each other off.
- **Trigger and solve:** set off the first one so the chain reaches something the player can't get near, like a wall across a gap.
- **Variations and combos:** a chain that has to be completed by placing one bomb in a gap. A chain on a timer.
- **For RPG Playground:** good in Ember Caves, where the bombs come from.

### D3. Cut or break small obstacles
- **What it is:** shrubs, grass, pots or small rocks that a basic attack clears.
- **Trigger and solve:** swing the sword. What's under it may be a switch, a hole or a key.
- **Variations and combos:** cut grass that grows back. A thorny bush that only a stronger weapon cuts.
- **For RPG Playground:** already in the game. It's the easiest way to hide things.

### D4. Collapsing floor
- **What it is:** cracked floor tiles that fall away after being stepped on.
- **Trigger and solve:** cross quickly, or plan a route that doesn't need a tile twice. A fallen tile can also drop the player to a lower room on purpose.
- **Variations and combos:** a path that has to be walked so every tile is used once (G1). A floor that falls when a switch is hit.
- **For RPG Playground:** a crumbling ledge on Gale Cliffs, which also makes the jump boots matter more.

---

## E. Enemies

### E1. Clear the room
- **What it is:** doors lock when the player enters and open once every enemy is defeated.
- **Trigger and solve:** fight. A chest or key may appear when the last one falls.
- **Variations and combos:** waves of enemies. Enemies that must be defeated in a set order or with one item.
- **For RPG Playground:** easy with our guards. Use it sparingly, since it is the least puzzle-like.

### E2. Weakness puzzle
- **What it is:** an enemy that can't be hurt until the player uses the right item or move.
- **Trigger and solve:** stun, flip, burn, bomb or knock it into water first, then strike.
- **Variations and combos:** a shielded enemy that must be hit from behind. An enemy that only a thrown object can hurt.
- **For RPG Playground:** each area's gem guardian could have a weakness to that area's item.

### E3. Enemy as a tool
- **What it is:** an enemy the player uses as part of the puzzle.
- **Trigger and solve:** lure an enemy onto a plate, freeze it into a block, let its attack hit a target, or stun one and push it like a block.
- **Variations and combos:** an enemy that walks a fixed path over a plate. A fire-breathing enemy that lights torches.
- **For RPG Playground:** a guard who walks his old route across a plate is a nice use of "they no longer know what they guard".

### E4. Key carrier
- **What it is:** an enemy that holds the key, often one that runs away.
- **Trigger and solve:** catch or corner it, or block its escape route.
- **Variations and combos:** a carrier that hides in tall grass. A carrier that only appears at night.
- **For RPG Playground:** a sneaky creature that grabs one of Maren's pages.

### E5. Miniboss or guardian
- **What it is:** one tough enemy guarding an item, usually in a closed arena.
- **Trigger and solve:** learn its pattern and use the room or the newest item against it.
- **Variations and combos:** a guardian whose fight teaches the area's item. A guardian who returns stronger later.
- **For RPG Playground:** already in the LORE "later ideas". A Corvin fight at the end.

---

## F. Getting around

### F1. Gap or pit
- **What it is:** a hole the player can't walk over. Falling in costs a little health and puts them back at the edge.
- **Trigger and solve:** jump it, fill it with a block, bridge it with a platform, or go around.
- **Variations and combos:** gaps that are only jumpable in one direction. Holes that drop to a lower floor on purpose.
- **For RPG Playground:** the hole blocker and the jump boots already do this. Later rooms can make gap length the puzzle.

### F2. One-way ledge
- **What it is:** a ledge the player can drop down from but not climb up.
- **Trigger and solve:** it makes a one-way route, so the player has to find the way back up or around.
- **Variations and combos:** a ledge that a jump-boots launch, a spring or a pushed block makes climbable.
- **For RPG Playground:** Gale Cliffs. Good for building shortcuts that open back to the shrine.

### F3. Conveyor belt
- **What it is:** floor that carries the player or objects in one direction.
- **Trigger and solve:** walk against it, use it to carry a block, or flip its direction with a switch.
- **Variations and combos:** conveyors that reverse when a crystal is hit (A4).
- **For RPG Playground:** fits a later machine room. Not on theme for the four areas.

### F4. Wind gust or fan
- **What it is:** air that pushes the player and light objects across the room.
- **Trigger and solve:** time movement between gusts, use the wind to carry over a gap, or block it.
- **Variations and combos:** wind that blows out torches (C2). Fans turned on by a switch.
- **For RPG Playground:** the signature primitive for Gale Cliffs.

### F5. Ice or slick floor
- **What it is:** floor the player slides on until they hit something.
- **Trigger and solve:** plan each move, using rocks and walls as stoppers.
- **Variations and combos:** blocks on ice (B3). Ice that melts into water when torches are lit.
- **For RPG Playground:** a frozen part of Tide Lake.

### F6. Current or flowing water
- **What it is:** water that pushes swimmers one way.
- **Trigger and solve:** swim with or across it, or change its direction with a switch or gate.
- **Variations and combos:** currents that carry the player to an island they can't otherwise reach.
- **For RPG Playground:** the flippers get a second use here in Tide Lake.

### F7. Teleport pads or warp tiles
- **What it is:** paired tiles that move the player between two places.
- **Trigger and solve:** figure out which pad leads where. Some pads only turn on after a switch.
- **Variations and combos:** a pad that also moves a carried object, or not.
- **For RPG Playground:** a quick way back to the shrine after each area.

### F8. Sinking or moving floor tiles
- **What it is:** stepping stones or tiles that sink, rise or move while stood on.
- **Trigger and solve:** keep moving, or use the weight on purpose to lower a tile to the right height.
- **Variations and combos:** lily pads in water that sink after a moment.
- **For RPG Playground:** lily pads on Tide Lake before the player has flippers.

---

## G. Floor puzzles

### G1. Visit every tile once
- **What it is:** tiles that change color (or turn to holes) after being stepped on.
- **Trigger and solve:** find a path that touches every tile exactly once and ends at the exit.
- **Variations and combos:** tiles that flip back when stepped on again. Several colors that cycle.
- **For RPG Playground:** a good stand-alone room. Needs a reset when the player gets it wrong.

### G2. Match the pattern
- **What it is:** tiles that flip between two looks, and a picture on the wall the floor has to match.
- **Trigger and solve:** step on tiles until the floor matches the picture.
- **Variations and combos:** "lights out": stepping on one tile flips its neighbors too.
- **For RPG Playground:** the pattern can be a gem symbol from one of the books.

### G3. Hidden path
- **What it is:** an invisible floor over a pit, or a safe path among dangerous tiles.
- **Trigger and solve:** find the path with a clue (a map, a light, a sound, a reflection, or throwing things to see where they land).
- **Variations and combos:** a light source that shows the path (C5).
- **For RPG Playground:** Kit's glow showing an invisible bridge.

### G4. Arrow tiles
- **What it is:** tiles that force the player to move in the direction they point.
- **Trigger and solve:** find the starting tile that leads to the exit.
- **Variations and combos:** arrows that rotate when a switch is hit.
- **For RPG Playground:** a small optional room for a hidden chest.

---

## H. Water and the elements

### H1. Water level
- **What it is:** the water in an area that can be raised or lowered.
- **Trigger and solve:** low water opens floors and doors at the bottom; high water lets the player swim to high ledges. The puzzle is choosing the right level for each spot.
- **Variations and combos:** three or more levels. One central switch that changes water across the whole area.
- **For RPG Playground:** the signature primitive for Tide Lake, tied to the story (the lake rose over the roads).

### H2. Freeze and melt
- **What it is:** water that turns into walkable ice, and ice that melts into water.
- **Trigger and solve:** use cold to make a bridge or fire to clear ice.
- **Variations and combos:** frozen enemies as blocks (E3).
- **For RPG Playground:** once the Tide and Ember gems both exist, an element switch on Kit's lantern could do this.

### H3. Elemental match
- **What it is:** a door, statue or block that needs a specific element.
- **Trigger and solve:** bring the right element: fire to a fire socket, water to a dry basin.
- **Variations and combos:** the elements interact, so fire next to water makes steam that blocks a view.
- **For RPG Playground:** a natural use for the four Spirit Gems once the hero has them, for backtracking.

---

## I. World state

### I1. Return puzzle (come back later)
- **What it is:** something the player sees early but can only reach after getting a later item.
- **Trigger and solve:** remember it and come back. The best ones are visible from the start.
- **Variations and combos:** a chest on an island seen from Stone Grove that needs the flippers.
- **For RPG Playground:** the core of our metroidvania plan. Place a few in each area for the old items to open.

### I2. Room state change
- **What it is:** an action in one room that changes another room (a lever drains a pool somewhere else).
- **Trigger and solve:** notice what changed and go check. Good games show a short camera pan or a sound.
- **Variations and combos:** a central machine that changes the whole area.
- **For RPG Playground:** a lever in each area that clears the way back to the shrine.

### I3. Two worlds or two times
- **What it is:** two versions of the same map (light and dark, past and present) and a way to switch between them.
- **Trigger and solve:** a wall in one world is a doorway in the other. Act in one to change the other.
- **Variations and combos:** objects that exist only in one version. A change in the past that shows up in the present.
- **For RPG Playground:** a big feature for later. The grey and the restored Lanternvale could be our two worlds.

### I4. Day and night
- **What it is:** some things only happen at a certain time.
- **Trigger and solve:** wait or use an item to change the time.
- **Variations and combos:** enemies or people who only appear at night.
- **For RPG Playground:** fits the seasons theme, but it's big. Seasons per area might be simpler.

---

## J. Keys and locks

### J1. Small key
- **What it is:** a key that opens one lock and is used up.
- **Trigger and solve:** find it in a chest, under a pot, or from an enemy. The order of doors you open shapes the route.
- **Variations and combos:** more locks than keys, so the player has to choose. A key you can see but can't reach yet.
- **For RPG Playground:** make sure no wrong choice can leave the player stuck.

### J2. Big key or boss key
- **What it is:** one special key per area that opens the final door.
- **Trigger and solve:** usually the reward for the hardest puzzle in the area.
- **Variations and combos:** several smaller objectives in its place (light four torches, hit four switches).
- **For RPG Playground:** our five books already work as the "big key" for each area's chests.

### J3. Locked block
- **What it is:** a block in a hallway that a key removes, a lock that isn't on a door.
- **Trigger and solve:** same as a small key.
- **For RPG Playground:** cheap to add with the current blocker system.

---

## K. Knowledge and observation

### K1. Written clue
- **What it is:** a book, sign or mural that explains a puzzle in another place.
- **Trigger and solve:** read it and remember. Good clues are part of the story.
- **For RPG Playground:** Maren's journal pages are perfect for this. One line per page can hint at a puzzle in that area.

### K2. Symbol match
- **What it is:** symbols that match across a room, such as a door with a symbol and the switch with the same one.
- **Trigger and solve:** match them.
- **For RPG Playground:** the four gem symbols on doors and switches.

### K3. Repeat the sequence
- **What it is:** a pattern of lights or sounds that the player has to repeat.
- **Trigger and solve:** watch and repeat on switches, plates or bells.
- **Variations and combos:** the sequence gets longer each round.
- **For RPG Playground:** bells or chimes at the shrine, using our existing sound effects.

### K4. Watch the world
- **What it is:** a clue that comes from looking: where light falls, where birds land, an enemy's path, a different tile.
- **Trigger and solve:** notice it.
- **For RPG Playground:** a crack in the floor that's a slightly different color, or a tree that casts no shadow.

---

## L. Item verbs

These items aren't in the game yet, but each one opens a family of puzzles.

| Item | Verb | What it adds |
|---|---|---|
| Slingshot or bow | Hit far away | Target switches (A5), cutting ropes, lighting torches with fire arrows |
| Boomerang | Hit and come back | Hit switches around corners, grab items from across gaps |
| Hook or grapple | Pull yourself to it | Cross gaps to posts, pull blocks and pots toward you |
| Lantern (Kit) | Carry light and fire | Dark rooms (C5), torches (C1), burning webs (C3) |
| Strength gloves | Lift heavy | Pull blocks (B2), throw big rocks |
| Swap or warp item | Trade places | Swap with a statue across a gap |
| Shovel | Dig | Hidden plates, holes, buried treasure |

Our current four items each have puzzle uses beyond opening the next area:

- **Sword:** cut shrubs to reveal plates (A2, A9), hit crystals (A4), tap walls for hollow sounds (D1).
- **Jump boots:** timed gaps (A3), crumbling floors (D4), moving platforms (B7), one-way ledges (F2).
- **Flippers:** currents (F6), water levels (H1), underwater switches.
- **Bombs:** hidden walls (D1), chain explosions (D2), hit targets with the blast (A5), stun enemies (E2).

---

## M. Co-op primitives

RPG Playground has Wi-Fi co-op, and puzzles can lean on it. Every co-op puzzle needs
a solo fallback.

| Primitive | Co-op version | Solo fallback |
|---|---|---|
| Hold and go | One holds a plate (A1), the other walks through | Push a block onto the plate |
| Split path | Each player takes a different route, flipping switches for the other | A timed switch (A3) gives time to run both routes |
| Both at once | Two far-apart switches pressed together (A8) | A block or a long timer |
| Toggle for a friend | One player flips a crystal (A4) to open the other's barrier | The crystal can be hit from both sides |
| Carry relay | One throws or passes an object across a gap the other can't cross | A moving platform carries it |
| Light and fight | One carries the light (C5), the other fights | The light can be set down |

Shared state (switches, blocks, water level) has to sync for both players, the way
chests, gems and blockers already do with `Coop.shared`.

---

## N. Rules that make puzzles harder

These aren't objects but rules that change any primitive above:

- **Time limit:** timed switches (A3), torches that go out (C1), crumbling floors (D4).
- **Limited resource:** a set number of bombs, keys or pushes.
- **Danger:** enemies, fire or holes nearby while the player is solving.
- **Distance:** the switch and the thing it changes are far apart or in different rooms.
- **Order:** the same steps work only in the right order (A7).
- **No undo:** blocks that can't be pulled back (B1). Always pair this with a reset.

---

## Recipes: combining primitives

| Recipe | Pieces | What the player does |
|---|---|---|
| Hidden plate | Cut shrubs (D3) + latching plate (A2) | Cuts grass and finds a plate that opens the door |
| Hold the door | Push block (B1) + held plate (A1) | Pushes a stone onto the plate, then walks through |
| Timed jump | Timed switch (A3) + gap (F1) + jump boots | Hits the switch and jumps before the bridge falls |
| Crystal maze | Toggle crystal (A4) + one-way ledge (F2) | Flips the barriers in the right order to reach the top |
| Fire carry | Light torches (C1) + carry flame (C2) + wind (F4) | Carries Kit's flame through gusts to light all torches |
| Burn and bomb | Burn webs (C3) + bombable wall (D1) | Burns the web to see a crack, then bombs the wall |
| Lake levels | Water level (H1) + flippers + return puzzle (I1) | Drops the lake to walk the floor, raises it to swim to a ledge |
| Guard plate | Enemy as tool (E3) + held plate (A1) | Lures a guard so his walk keeps the plate down |
| Book order | Written clue (K1) + sequence switches (A7) | Reads a page that says the order, then lights the stones |
| Gem stands | Placed-item switch (A10) + four gems | The ending: places each gem on its stand |

## Ideas per area

- **Stone Grove (earth):** push stones (B1) onto plates (A1), a latching plate under a shrub (A2), standing stones that turn to face the shrine (B6), a book that gives the order for four stones (A7 + K1).
- **Gale Cliffs (wind):** wind gusts (F4), timed jumps (A3 + F1), crumbling ledges (D4), one-way ledges with a shortcut home (F2), a rolling-rock hazard (B5).
- **Tide Lake (water):** water level (H1), currents (F6), sinking lily pads (F8), slide blocks on wet stone (B3), an island chest seen from the start (I1).
- **Ember Caves (fire):** light every torch (C1), carry the flame (C2), burn webs (C3), dark rooms with Kit's light (C5), red/blue style crystal pillars (A4), chain explosions (D2), cracked walls (D1).
- **The shrine (hub):** levers that open shortcuts from each area (A6, I2), the gem stands (A10), a final room that uses one primitive from each area.

## Good puzzle habits

- **Always show the goal first.** The player should see the door or chest before they know how to reach it.
- **Teach, then test, then twist.** Introduce a primitive alone and safe, then with one more piece, then with a surprise.
- **Every solved step gets feedback.** A sound and a visible change, so the player knows what worked.
- **Never let the player get stuck.** Blocks reset when you leave the room. Keys can't run out on a wrong door.
- **Change the verb, not the force.** When a player is stuck, a good hint is "try another item", not "try harder".
- **Hint with the story.** Maren's journal pages can carry hints without breaking the mood.
- **Keep the room small.** A puzzle that fits on one screen is easier to read on a phone.

## Sources

Research for this doc, read on Dec 27, 2026:

- Zelda Wiki, "Puzzle": https://zeldawiki.wiki/wiki/Puzzle
- Zelda Wiki, "Crystal Switches": https://zeldawiki.wiki/wiki/Crystal_Switches
- Console Pulse, "Zelda dungeon puzzle language: switches, keys, light, time": https://consolepulse.com/nintendo/zelda/guides/zelda-dungeon-puzzle-language-switches-keys-light-time
- "The Legend of Zelda: The Complexity of Mechanics" (paper on Zelda mechanics such as blocks, crystal switches, pressure plates, ice): https://arxiv.org/abs/2203.17167
- TV Tropes, "Toggling Setpiece Puzzle": https://www.tvtropes.org/pmwiki/pmwiki.php/Main/TogglingSetpiecePuzzle
- Game Developer, "Learning from the masters: level design in The Legend of Zelda": https://gamedeveloper.com/design/learning-from-the-masters-level-design-in-i-the-legend-of-zelda-i-
