# Dungeon 1: Rootstone Hollow (Stone Grove)

The first dungeon of RPG Playground. It sits under Stone Grove, the earth area west of the
Life Tree glade, and holds the **Stone gem**. The hero comes in with no items, finds the
**sword** halfway through, uses it to finish the dungeon, wins the Stone gem and is
teleported back to the glade.

Puzzle names and codes (A1, B1, ...) are the ones in
[`game design/PUZZLE_PRIMITIVES.md`](../PUZZLE_PRIMITIVES.md). The story is in
[`game design/LORE.md`](../LORE.md). Names here are working names and can change.

## The idea

Long ago Maren grew the Hollow from the Life Tree's deepest roots as a vault for the Stone
gem. When she flung the gems away, the Stone gem fell back into its old vault, and the roots
closed over it. The Hollow's keeper, a guardian made of root and stone, still does its job,
but like the guards on the roads it has forgotten why.

The dungeon is built to teach, in this order:

1. **Without the sword:** push a stone, read a guard's walk. The hero learns that rooms are
   puzzles and that guards can be part of them.
2. **The sword:** found in a ring of standing stones, and needed at once to get out.
3. **With the sword:** cut to find things, hit crystals, turn stones, and finally beat the
   guardian with what the rooms taught.

## Where it fits in the game

- **Way in:** the Mossgate, a stone door at the back of the Stone Grove clearing. It's
  sealed by roots at the start.
- **What opens it:** Stone Grove's five journal pages (the books). Today the five pages bring
  out the area's two chests. In this design they wake the Mossgate instead, which makes the
  pages the area's big key (J2), as the puzzle doc suggests.
- **What moves:** the sword and the Stone gem leave Stone Grove's two chests and move into
  the dungeon. Gale Cliffs, Tide Lake and Ember Caves keep their chests until they get
  dungeons of their own. `LORE.md` should be updated to match when this is built.
- **Hearts:** the hero has 3 hearts when they come in and 4 after the gem (the game already
  adds a heart per gem). Every fight here is tuned for 3. A defeated guard leaves a heart about
  one time in four (here and everywhere else), and walking over it gives one heart back.

## Map

Ten rooms. The hero goes clockwise: the east wing without the sword, the sword, a tunnel
back under the entry, the west wing with the sword, then north to the guardian and the gem.

```
                       +---------------+
                       | 9  Heart of   |
                       |    the Roots  |   Stone gem, warp pad
                       +-------+-------+
                               |
                       +-------+-------+
                       | 8  Warden's   |
                       |    Hall       |   guardian fight
                       +-------+-------+
                               #  root door (opens once room 7 is solved)
+---------------+      +-------+-------+      +---------------+
| 7  Turning    |==||==| 1  Mossgate   |------| 2  Mossy      |
|    Stones     | bars |    (entry)    |      |    Push       |
+-------+-------+      +-------+-------+      +-------+-------+
        |                      ^                      |
+-------+-------+        from Stone Grove     +-------+-------+
| 6  Guard      |                             | 3  Old        |
|    Gallery    |                             |    Patrol     |
+-------+-------+                             +-------+-------+
        |                                             |
+-------+-------+      +---------------+      +-------+-------+
| 5  Crystal    |------| R  Root       |-**---| 4  Sword      |
|    Pillars    |      |    Tunnel     |shrubs|    Ring       |
+---------------+      +---------------+      +---------------+
```

Route: 1 > 2 > 3 > 4 > R > 5 > 6 > 7 > 1 > 8 > 9.

- `==||==` are bars between rooms 7 and 1. They open from room 7's side, which makes a
  shortcut back to the entry.
- `#` is the root door in room 1 that leads north to the guardian.
- `**` are the shrubs that seal room 4 until the hero has the sword.

### Legend for the room sketches

Each room is about one phone screen. Sketches are rough, not to scale. In the 2.5D view the
camera stays locked on the whole room (it doesn't follow the hero), pulled back just far
enough that every door and puzzle piece is on screen below the hearts bar.

| Mark | Meaning |
|---|---|
| `#` | wall |
| `.` | floor |
| `D` | open doorway |
| `d` | closed door (opens when the room's puzzle is solved) |
| `S` | mossy standing stone that can be pushed |
| `_` | floor plate, held (A1) |
| `p` | floor plate, latching (A2), hidden until found |
| `*` | shrub (the sword cuts it) |
| `x` | cracked rock (bombs break it, later) |
| `C` | root crystal |
| `^` / `v` | stone pillar, raised / lowered |
| `T` | turning stone |
| `G` | guard |
| `W` | the Warden |
| `!` | the sword's stone |
| `g` | the gem's root stand |
| `O` | warp pad |
| `K` | Maren's carving (a wall clue) |
| `@` | where the hero comes in |

## The rooms

### 1. Mossgate (entry)

```
##########d##########
#.........#.........#
#..g-sym..#.........#
#.........#.........#
||........@.........D
#...................#
######### D #########
          from Stone Grove
```

- **What it's for:** show the goal first. North is the root door, marked with the Stone
  gem's symbol (K2), and it doesn't open. West is barred. East is the only way on.
- **Primitives:** K2 symbol match (the door's mark is the gem's mark).
- **Solve:** nothing yet. The hero walks east.
- **Story:** Kit: "Smells like old roots and older secrets. Don't touch anything. Fine, touch
  that door. See? Stuck."
- **Later:** once room 7 is solved, the bars on the west side are open and the root door
  glows. The hero comes back here before the guardian.

### 2. Mossy Push

```
#####################
#...................#
#....S..........x...#
#...................#
D.........._........#
#...................#
##########d##########
```

- **What it's for:** teach that rooms are puzzles, with no danger.
- **Primitives:** B1 push block and A1 held plate. This is the doc's "Hold the door" recipe.
- **Solve:** the south door only stays open while something holds the plate. The hero pushes
  the mossy stone down and across onto the plate, then walks through.
- **Feedback:** the plate sinks with a stone grind, the door slides up, and a short chime
  plays (the puzzle loop's confirmation beat).
- **Reset:** the stone goes back to its spot when the hero leaves the room, so it can never
  get stuck in a corner for good.
- **Return puzzle:** the cracked rock `x` in the north-east hides a small room with a heart
  piece or a chest for later (I1 + D1). The hero sees it now and comes back with bombs from
  the Ember Caves.
- **Co-op:** a second player can stand on the plate instead of the stone.

### 3. Old Patrol

```
##########D##########
#....G-->-->-->-->..#
#...................#
#..._...............#
#...................#
#...................#
#########d###########
```

- **What it's for:** show that guards can help with a puzzle. The hero still has no sword,
  so this is about timing, not fighting.
- **Primitives:** E3 enemy as a tool and A1 held plate. This is the doc's "Guard plate"
  recipe, and it fits the lore: the guard walks a route he no longer understands.
- **Solve:** a guard walks a fixed loop around the room, and his loop crosses a held plate.
  While he stands on it, the south door opens. The hero waits at a safe spot, watches the
  loop, then runs through the south door while the guard holds the plate.
- **Danger:** the guard strikes if the hero gets in reach, so it costs a heart to rush.
  The loop is slow and the safe spot is clear, so a patient hero takes no damage.
- **Feedback:** the door rises each time he steps on the plate, so the pattern is easy to
  read.
- **Co-op:** a second player can stand on the plate and hold it open.

### 4. Sword Ring

```
#########D###########
#...................#
#.....S.......S.....#
#...........!.......#
#.....S.......S.....#
**..................#
**###################
 to Root Tunnel
```

- **What it's for:** the sword.
- **Primitives:** D3 cut small obstacles, used as the room's only way out.
- **Solve:**
  1. The hero walks into a ring of four mossy stones. The sword stands in a stone in the
     middle.
  2. Picking it up plays the chest fanfare, raises the sword over the hero's head, and adds
     it to the sword button.
  3. As it comes free, the north door drops shut behind them. The only other way is a wall
     of shrubs in the south-west.
  4. Kit says what to do: "Well, don't just hold it. Those bushes won't cut themselves."
  5. The hero cuts through. The sword button now matters for the rest of the dungeon.
- **Story:** a carving on the stone (K1) is Maren's: "For the one who sweeps the roots." It
  tells the player the sword was left here for them.
- **Recovery:** the room's light fills all hearts the first time the hero takes the sword.

### R. Root Tunnel

```
#############################
D....*....*****.....*.......D
#.p..*....*****..*..*.......#
#############################
```

- **What it's for:** practice with the sword, and a first "cut everything" lesson.
- **Primitives:** D3 cut small obstacles and A2 latching plate. This is the doc's "Hidden
  plate" recipe.
- **Solve:** a long tunnel under the entry, thick with shrubs. Most shrubs only hide floor.
  One clump in the south-west corner hides a latching plate `p`; stepping on it opens the
  west door into room 5.
- **Fair clue:** the shrub over the plate grows from a tile with a stone border, the same
  border plates have everywhere else (K4 watch the world).
- **Guard:** one guard waits in the tunnel, the first chance to fight with the sword (two
  hits, as everywhere in the game).

### 5. Crystal Pillars

```
##########d##########
#...v.v.v.v.v.v.^...#
#...v.v.v.v.v.v.#C2.#
#..C3...........#...#
#...^.^.^.^.^.^.#...#
#...^.^.^.^.^.^.vvvv#
#......C1...........D
#..............K....#
#####################
```

- **What it's for:** a real sword puzzle, the first one that needs some thought.
- **Primitives:** A4 two-state toggle switch (crystal) + A7 sequence switches, with a K1
  written clue (the "Crystal maze" and "Book order" combos). The two states are "moss up" and
  "root up": every hit on any root crystal swaps which pillars are raised. On top of that, the
  three crystals must be woken in order. Each crystal's base has dots (1, 2 or 3), and
  Maren's carving `K` by the east door says: "Wake my crystals by their dots: one, then two,
  then three. Wake one out of turn and they all fall back asleep."
- **Where the crystals are:** C2 (1 dot) on the East Ledge, reached while the moss pillars
  are up. C1 (2 dots) in the hall by the east door. C3 (3 dots) in the middle band between
  the two pillar rows, reached only while the root pillars are up.
- **Solution:** walk up the ledge and wake C2 (the pillars swap and the ledge entrance rises
  behind the hero). Hit C2 again to drop the ledge entrance; an awake crystal stays awake.
  Walk back down and wake C1, which drops the moss row. Walk into the middle band and wake C3:
  the root row drops and the north door opens.
- **Wrong turns:** C1 is right by the door, so most players hit it first. A crystal hit out of
  turn only swaps the pillars and stays dark, with a one-time hint to count the dots. A wrong
  crystal after others are awake (possible in co-op) puts them all back to sleep, with a
  clang. Every spot in the room can still reach a crystal or the east door, so the room never
  traps the hero, and walking out and back in resets it.
- **Sword reach:** crystals can't be hit across a raised pillar row (their reach is shorter
  than other sword targets), so the pillars really decide which crystal the hero can reach.
- **Saved:** solving it is saved, so the door and the three lit crystals stay that way.
- **Feedback:** every pillar moves at once, with a low stone thud. An awake crystal has a
  sky-blue ring and its dots glow. The third one plays the puzzle chime.
- **Co-op:** a second player can stand at another crystal and wake it in its turn (the doc's
  "Toggle for a friend").

### 6. Guard Gallery

```
##########d##########
#...................#
#...G...........G...#
#.........S.........#
#...G...............#
#...................#
##########D##########
```

- **What it's for:** a fight that checks the hero can use the sword under pressure.
- **Primitives:** E1 clear the room.
- **Solve:** the doors lock as the hero enters. Three guards come one at a time: the second
  steps out when the first falls, the third when the second falls, so a new player is never
  hit by three at once. The north door opens when the last one falls.
- **Room help:** the mossy stone in the middle is a pillar to dodge around while a guard
  winds up.
- **Use it once:** the puzzle doc warns that clearing a room is the least puzzle-like piece,
  so this is the only E1 room in the dungeon.

### 7. Turning Stones

```
#####################
#.......K...........#
#...T.....T.....T...#
#...................#
#...................||
#.........D.........#
#####################
```

- **What it's for:** the last puzzle before the guardian, and the one that opens the root door.
- **Primitives:** B6 rotating object and K1 written clue. Each sword hit turns a standing
  stone a quarter turn.
- **Solve:** three standing stones each have the Stone gem's symbol carved on one face.
  Maren's carving `K` on the north wall says: "Turn every face to the heart of the roots."
  The heart is the root door in room 1, east through the bars. The hero turns each stone so
  its carved face looks east. When all three face east, the bars open and the root door
  in room 1 starts to glow.
- **Fair clue:** a faint line of moss runs across the floor from the bars toward each stone,
  and it lights up when that stone faces the right way, so the player can check one stone
  at a time.
- **Shortcut:** the open bars connect room 7 to room 1, so a hero who leaves and comes back
  later starts right at the guardian's door.
- **Feedback:** each correct stone glows, the third one plays the chime, and the bars sink
  into the floor.
- **Showing the far door:** the root door is in another room, so the game shows it opening.
  The hero waits while the camera pans to the bars as they sink, on east through them into
  the Mossgate, where the Stone gem's mark lights up and the roots sink away with a cheerful
  tune, then back to the hero. Kit adds: "Hear that? The root door back in the Mossgate just
  woke up. Through the bars, then north!" If the game closes before the cutscene ends, it
  plays in room 1 the next time the hero walks in (unless the Warden is already beaten).

### 8. Warden's Hall (guardian)

```
##########d##########
#...................#
#..S.............S..#
#.........W.........#
#..S.............S..#
#...................#
##########D##########
```

- **What it's for:** the guardian, using what the rooms taught.
- **Primitives:** E5 miniboss and E2 weakness puzzle. Its weakness is a root knot on its
  back, and four mossy standing stones, like the ones in earlier rooms, are part of the fight.
- **The Warden:** a big figure of root and stone, about twice the hero's size. It is the
  Hollow's keeper, still guarding a gem it has forgotten the reason for.
- **Its moves:**
  1. **Stomp:** it lifts a foot and slams the floor. A ring of cracks shows first, so the
     hero has time to step away.
  2. **Charge:** it lowers its head and runs straight at the hero.
- **Weakness:** its front is solid stone, and the sword bounces off with a clang (D1's "tap
  the wall" sound, used here to say "not there"). If it charges into one of the four
  standing stones, it gets stuck for a few seconds with its back turned, and the root knot
  on its back glows. Each sword hit on the knot counts.
- **Phases:**
  1. Three hits on the knot. It only stomps and charges.
  2. Three more hits. Each charge breaks the stone it hits, so the hero has to choose which
     stone to stand in front of. Two small guards drop in when this phase starts.
- **Fair limits:** only two stones break in phase 2, so at least two are always left. If
  the hero falls to 0 hearts here, they start again at the root door in room 1, thanks to
  the room 7 shortcut, not at the dungeon's entrance.
- **End:** after the sixth hit the Warden kneels and turns back into roots, which pull aside
  from the north door. Kit: "It was only doing its job. Same as you, really."

### 9. Heart of the Roots

```
#####################
#........g..........#
#...................#
#.......O...........#
#...................#
#########D###########
```

- **What it's for:** the reward and the way out.
- **Primitives:** F7 teleport pad, and the gem's stand is a small A10 placed-item stand that
  holds the gem until the hero takes it.
- **Solve:**
  1. The Stone gem rests on a stand of roots at the north wall.
  2. Taking it plays the chest fanfare, raises the gem over the hero's head and adds a heart,
     as gems already do.
  3. A ring of root light opens on the floor in front of the stand: the warp pad `O`.
  4. Kit: "Home's that way. Well, every way, if you step in the glowing bit."
  5. Stepping on the pad teleports the hero to the Life Tree glade, beside Maren's statue.
- **After:** back in the glade, the Life Tree's first branch turns green, as the game already
  does for each gem. The dungeon stays solved: the Mossgate stays open, and every door and
  switch stays as the hero left it.

## Puzzles used

| Room | Primitives | Needs the sword |
|---|---|---|
| 1 Mossgate | K2 symbol match | No |
| 2 Mossy Push | B1 push block + A1 held plate; I1 + D1 cracked rock for later | No |
| 3 Old Patrol | E3 enemy as a tool + A1 held plate | No |
| 4 Sword Ring | D3 cut small obstacles | Gets it here |
| R Root Tunnel | D3 cut small obstacles + A2 latching plate, K4 clue | Yes |
| 5 Crystal Pillars | A4 two-state toggle switch + A7 sequence switches, K1 clue | Yes |
| 6 Guard Gallery | E1 clear the room | Yes |
| 7 Turning Stones | B6 rotating object + K1 written clue | Yes |
| 8 Warden's Hall | E5 miniboss + E2 weakness puzzle | Yes |
| 9 Heart of the Roots | A10 placed-item stand, F7 teleport pad | No |

Two things the sword does that no other item does: it hits switches (crystals and turning
stones), and it fights. The dungeon uses both after room 4, so the player can't finish
without it.

## Saved state

What the save file should remember for this dungeon, alongside items, gems and chests:

- Mossgate open.
- Sword taken (the sword's stone stays empty).
- Room 7 solved (bars open, root door glowing).
- Warden beaten.
- Stone gem taken (the stand stays empty, the warp pad stays lit, so the hero can teleport
  out again if they walk back in).

Rooms 2 and 3 don't need saving: their doors open again from the far side, and the push
stone resets when the hero leaves. Room 5 saves that its crystals are solved.

## Co-op

- Every puzzle works for one player. In rooms 2, 3 and 5 a second player can hold a plate or
  hit a crystal for the first.
- The sword is one item for both heroes, like the other items today.
- Moving things (the push stone, the pillars, the turning stones, the Warden) need to look the
  same on both phones, so they should sync through `Coop.shared` like chests, gems and
  blockers do.
- Both heroes are teleported together when one steps on the warp pad.

## New pieces to build

What the game doesn't have yet, roughly in the order the dungeon needs them:

| Piece | Used in | Notes |
|---|---|---|
| Rooms that load one at a time | All | The dungeon is its own map, entered from the Mossgate. The map screen could show the rooms already seen. |
| Doors that open and close | 1-9 | Open when a plate is held, a room is cleared or a puzzle is solved. |
| Push stone that resets | 2 | Slides one tile per push. Goes back to its spot when the hero leaves the room. |
| Held and latching plates | 2, 3, R | Held: open while weighed down (hero, stone or guard). Latching: stays down. |
| Guard on a fixed loop | 3 | A guard whose walk is a loop instead of back and forth. |
| Sword stone | 4 | Like a chest, with the same fanfare, but the item is taken from a stone. |
| Root crystal and pillars | 5 | A sword hit swaps every linked pillar between raised and lowered. Each crystal has order dots and an awake look for the sequence. |
| Locked-in fight | 6 | Doors lock until every guard in the room is gone. |
| Turning stone | 7 | Each sword hit turns it a quarter turn. |
| The Warden | 8 | Stomp, charge, gets stuck on stones, weak spot on its back. |
| Warp pad | 9 | Sends the hero (or both heroes) to the Life Tree glade. |

## Open choices

These are working defaults, easy to change before building:

- The dungeon is under Stone Grove and holds the Stone gem, since that's the area the hero
  can reach first and the sword is already its item in `LORE.md`.
- The five Stone Grove pages open the Mossgate, instead of bringing out the chests.
- The room 2 cracked rock hides a later reward for bombs. What's inside (a heart piece, a
  page, a chest) is open.
