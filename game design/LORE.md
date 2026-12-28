# Lore: the Keeper of Lanternvale

This is the story and the map plan for RPG Playground. The story is Chad's "The Keeper of
Lanternvale"; every line the game shows is in `story/story_lines.gd`. It sets up a small
metroidvania: four areas, and each one holds an item that opens the next.
It starts as a skeleton build with one area of each kind, to be filled in later.
Names here are working names and can change.

## The story

Lanternvale changed with the seasons, and the Life Tree was the reason. In the shrine among
its roots, at the heart of the forest, sat four Spirit Gems:

| Gem | Element | What it kept |
|---|---|---|
| **Stone** | Earth | The ground firm and the trees growing |
| **Gale** | Wind | The air moving and the weather kind |
| **Tide** | Water | The rivers clear and the lake full |
| **Ember** | Fire | The hearths warm and the caves lit |

Old Maren, a centaur, kept the shrine, and the hero swept its roots each morning. One night
Corvin, her first apprentice, came for the gems: he wanted them pressed into one so that
nothing would ever change again. Maren flung them to the valley's four corners first, and the
spell turned her to stone at the shrine door, lantern raised. The Life Tree began to go grey.
Without the gems the wild crept back: shrubs choked the paths, the cliff
trails cracked open, the lake rose over the roads, and the caves sealed
themselves behind rock.

Guards still walk the old roads, but they no longer know what they guard.

Kit, the grumpy wisp who lives in Maren's lantern, wakes the hero and goes along. The hero
sets out from the Life Tree glade to bring all four gems home. In each area five of Maren's
journal pages (the books) tell Corvin's story, and the last ones, in the Ember Caves, tell her
secret: she chose the hero long ago, because only someone who has walked the whole valley can
carry the gems home without wanting to keep them.

## The areas, in play order

Each area hides five old books. In Stone Grove the five pages wake the Mossgate, opening
**Rootstone Hollow** beneath the grove where the sword and Stone gem wait. In Gale Cliffs,
Tide Lake and Ember Caves, finding all five brings out two treasure chests: one holds the
area's gem, the other an item that opens the next area.

| # | Area | Element | Blocked by | Reward item | What the item does |
|---|---|---|---|---|---|
| 1 | **Stone Grove** (Rootstone Hollow) | Earth | Nothing, open from the start | Sword | Cuts shrubs |
| 2 | **Gale Cliffs** | Wind | Shrubs | Jump boots | Jumps over holes |
| 3 | **Tide Lake** | Water | Holes | Flippers | Swims through deep water |
| 4 | **Ember Caves** | Fire | Deep water at the entrance | Bombs | Break cracked rock |

### 1. Stone Grove (earth)
A quiet wood of mossy standing stones, close to the shrine. It's the first place
the hero can reach. Its five journal pages wake the **Mossgate** at the back of
the clearing, opening **Rootstone Hollow** — an old root-and-stone vault holding
the **sword**, the Warden guardian, and the **Stone gem**.

### 2. Gale Cliffs (wind)
High, windy ledges reached by a path that shrubs have grown over. The path leaves the Life
Tree glade on its east side, where the hero can see it, since a wall of trees stands right
behind the tree. The sword
cuts through them. The chest sits on the highest ledge, with the **jump boots**
and the **Gale gem**.

### 3. Tide Lake (water)
A flooded shore past a broken bridge, where the path drops into holes. The jump
boots clear them. The chest is on a small island, with the **flippers** and the
**Tide gem**.

### 4. Ember Caves (fire)
Warm caves whose mouth sits behind deep water. The flippers get the hero across.
The chest is in the deepest cave, with the **bombs** and the **Ember gem**.

## The ending

A cracked wall has sealed the inner shrine since the night the gems were lost.
Bombs break it open. Corvin waits inside and asks for the gems, to keep everything, and
Maren, as it is. The hero places all four gems on their stands instead: light runs up the
Life Tree to its last leaf, the seasons turn, and Corvin's grey fades, leaving an old man.
Maren does not wake. The hero keeps the shrine now, and Kit lives in the lantern again.

The four gems replace the old goal of collecting books.

## The skeleton build

The first build keeps everything small, so the whole loop works before any area
gets bigger:

- **One map:** the shrine as a hub in the middle, with one path out to each area.
- **One blocker per item:** a shrub tile, a hole tile, a deep water tile and a
  cracked rock tile, each placed where it seals the next area.
- **Five books per area.** Finding all five brings out two chests: one with the area's
  gem, one with its item. A chest opens once.
- **A small save:** which items and gems the hero has, kept between sessions.
- **The shrine ending:** the cracked wall, the four gem stands and the win.
- **Guards stay** as they are, walking the roads.

## Later ideas (not in the skeleton)

- More rooms in each area, with small puzzles that use the items in new ways.
- A boss or guardian at each gem.
- Old items that open shortcuts back to the shrine.
- A guardian fight with Corvin.
