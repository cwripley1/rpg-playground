# Coin upgrades

Ideas for upgrades the hero buys with gold coins. It starts from Chad's first two ideas
(faster boots, and a sword with double and then triple power) and then lists the
**primitives**: the basic kinds of upgrade that top-down adventure games sell or hand
out. They come from the 2D Zelda games (A Link to the Past, Link's Awakening, the
Oracle games, Minish Cap, A Link Between Worlds) and games in the same family (Death's
Door, Tunic, Hyper Light Drifter, Hollow Knight's charms as a reference). Everything is
described in our own words as general mechanics, so we can build our own versions.
Names and prices here are working ideas and can change.

Each primitive is **one number or one rule that changes for good once bought**. A shop
row is one primitive at one tier, with a price.

## How to read an entry

- **What it is:** the kind of upgrade.
- **In other games:** how the family of games does it.
- **For RPG Playground:** a concrete version for our hero, with a rough tier ladder.

## Where we start

What the game has today, so the ideas below fit it:

- **Coins:** about half the guards drop one gold coin when defeated (`items/coin_pickup.gd`).
  Coins are saved in `Progress.coins`. In co-op each phone keeps its own count.
- **Shop:** the goblin's caravan cart sells one heart for 2 coins when the hero is hurt
  (`world/caravan_merchant.gd`).
- **Hero:** walks at 100 pixels a second (`player/player.gd`), starts with 3 hearts and
  gets one more for each Spirit Gem (7 with all four).
- **Sword:** a guard takes 2 hits (`Items.GUARD_SWORD_HITS`). The Warden in Rootstone
  Hollow has 6 HP.
- **Items:** sword, jump boots, flippers, bombs. Each opens the next area, so the shop
  must never sell them. Coins buy *better*, never *access*.

That last rule is the most important one in this doc. The metroidvania loop in
`LORE.md` works because each area's item comes from its chest. A shop that sells the
jump boots would skip Gale Cliffs.

---

## Chad's first ideas

### 1. Swift boots (move speed)
- **What it is:** each tier makes the hero walk faster.
- **In other games:** Death's Door's Haste stat raises walk speed and speeds up the
  dodge. Hollow Knight's Sprintmaster charm is a flat run-speed bonus.
- **For RPG Playground:** the hero's own shoes, sold by the goblin, separate from the
  jump boots so they can be bought before Gale Cliffs.

| Tier | Name | Speed | Price idea |
|---|---|---|---|
| 0 | Worn shoes | 100 px/s | (start) |
| 1 | Swift boots | 115 px/s | 10 coins |
| 2 | Wind boots | 130 px/s | 25 coins |
| 3 | Gale boots | 145 px/s | 50 coins, after the Gale gem |

- **Things to watch:** walk animation speed (`WALK_FPS`) should scale with speed so feet
  don't slide. Faster walking makes timed switches and crumbling floors easier, so tune
  those against tier 3. Holes and ledges should not become easier to fall into; keep the
  same stopping distance.
- **Later twist:** once the hero has the jump boots, the same upgrade could also add a
  little jump distance, so the boots grow with the hero.

### 2. Sword power (double, then triple)
- **What it is:** each tier multiplies the damage of one sword hit.
- **In other games:** almost every 2D Zelda has sword tiers (a stronger blade forged by a
  smith or earned with collectibles). Death's Door's Strength stat raises melee damage.
  Tunic raises Attack with coins plus a found item.
- **For RPG Playground:**

| Tier | Name | Damage | Guard (2 HP) | Warden (6 HP) | Price idea |
|---|---|---|---|---|---|
| 0 | Root sword | 1 | 2 hits | 6 hits | (from Rootstone Hollow) |
| 1 | Honed sword | 2 | 1 hit | 3 hits | 20 coins |
| 2 | Spirit sword | 3 | 1 hit | 2 hits | 60 coins, after 3 gems |

- **Things to watch:** with guards at 2 HP, double power makes every guard a one-hit
  defeat, and triple adds nothing against them. So triple only pays off if later enemies
  are tougher (a 4 or 6 HP guard in Ember Caves, the Corvin fight). Two ways to keep it
  meaningful: give later guards more HP, or make tier 2 add a second effect instead of
  only damage (a longer swing, or a sword beam at full hearts, see A3 and G3).
- **Show it:** each tier should look different (blade color or a glow trail) so the
  player and a co-op partner can see the upgrade.

---

## A. Offense

### A1. Damage
- **What it is:** each hit takes more health. Chad's sword idea above.
- **In other games:** sword tiers in Zelda, Strength in Death's Door, Attack in Tunic,
  Hollow Knight's strength charms.
- **For RPG Playground:** see idea 2. Bombs could get their own damage tier too.

### A2. Attack speed
- **What it is:** a shorter pause between swings, or a faster charge.
- **In other games:** Death's Door's Dexterity shortens the gap between swings.
  Hollow Knight's Quick Slash does the same as a charm.
- **For RPG Playground:** "Quick grip": swing cooldown 20% shorter. Feels great on a
  phone, where button mashing is clumsy.

### A3. Reach
- **What it is:** a longer swing arc or blade.
- **In other games:** Death's Door's Strength also adds reach. Hollow Knight's Longnail.
- **For RPG Playground:** "Long blade": the sword's hit area grows by a few pixels. Makes
  shrub cutting and guard fights forgiving without changing damage.

### A4. Knockback and stun
- **What it is:** hits push enemies farther or freeze them longer.
- **In other games:** Hollow Knight's Heavy Blow. Zelda's stronger swords knock enemies back.
- **For RPG Playground:** guards get pushed back a tile on a hit, which pairs well with
  holes and water (knock a guard into the lake).

---

## B. Movement

### B1. Walk speed
- Chad's Swift boots above.

### B2. Dash or roll
- **What it is:** a new short burst move, then upgrades that make it chain or protect.
- **In other games:** Hyper Light Drifter's dash upgrades let the player chain dashes
  and add a shield that eats bullets during a dash. Death's Door's Haste shortens the
  roll cooldown. Zelda's Pegasus Boots let Link charge in a line.
- **For RPG Playground:** a dash on double-tap of the stick is a big new verb, so it
  belongs to a chest, not the shop. The shop could sell its upgrades: a shorter
  cooldown, then a second dash in a row.

### B3. Item movement upgrades
- **What it is:** the jump boots and flippers get better.
- **In other games:** A Link Between Worlds powers up items in place (the Lamp to Super
  Lamp, the Power Glove to Titan's Mitt).
- **For RPG Playground:** "Long jump" (jump boots clear one more tile), "Strong strokes"
  (swim faster with the flippers). Only sell these after the area that gives the item,
  and never build a required gap that needs the upgraded jump.

---

## C. Defense and survival

### C1. More hearts
- **What it is:** a higher heart maximum.
- **In other games:** Zelda's heart containers and pieces of heart (sometimes sold, more
  often found). Death's Door's vitality shards, four of which make one more heart. Tunic
  raises max HP with coins plus a found flower.
- **For RPG Playground:** gems already add hearts. The shop could sell a "heart piece"
  for a high price, with four pieces making one heart. Limit it to one or two hearts in
  total so gems stay the main source.

### C2. Armor (less damage taken)
- **What it is:** each hit takes less, or only some hits land.
- **In other games:** A Link to the Past's blue and red mail cut damage taken. Tunic's
  Defense stat. Many Zelda shields block projectiles.
- **For RPG Playground:** our hits are whole hearts, so "half damage" is awkward. Two
  options: move hearts to halves (a bigger change), or make armor a chance to shrug a
  hit off, with a clang sound ("Mossweave tunic: 1 in 4 guard hits glance off").

### C3. Longer safety after a hit
- **What it is:** more invincible time after taking damage.
- **In other games:** Hollow Knight's Stalwart Shell.
- **For RPG Playground:** cheap to build, kind to young players, and easy to explain.

### C4. Second chance
- **What it is:** a one-time revive.
- **In other games:** Zelda's fairy in a bottle brings Link back when he falls.
- **For RPG Playground:** "Kit's spark": a consumable bought from the goblin. When the
  hero runs out of hearts, Kit flares and gives back 3 hearts once. Fits the lore.

---

## D. Healing and consumables

### D1. Buy healing (have it)
- The goblin's 1 heart for 2 coins.

### D2. Carried potions
- **What it is:** a healing item the hero carries and uses any time.
- **In other games:** Zelda's bottles hold potions and fairies. Hyper Light Drifter's
  medkits. Tunic's potion flask.
- **For RPG Playground:** a "lantern drop" the hero carries (one slot to start), used
  from the item wheel to heal 2 hearts. Upgrades: more slots (E3) and stronger drops.

### D3. Ammo
- **What it is:** refills for items that use up something.
- **For RPG Playground:** bombs, if they are ever limited. Sell a bundle of 5 bombs for a
  few coins. Never let a required cracked wall need a bomb the player can't afford: keep
  a free bomb plant near each one.

---

## E. Capacity

### E1. Wallet
- **What it is:** a cap on coins the hero can carry, raised by buying a bigger purse.
- **In other games:** Minish Cap sells a bigger wallet for rupees, and other wallets come
  from fairies and side quests. Most Zeldas cap at 999.
- **For RPG Playground:** only needed if coins start to pile up. A cap of 50, then 100,
  then 300 makes the first purchases feel like goals.

### E2. Bomb bag and quiver
- **What it is:** carry more of an ammo item.
- **In other games:** A Link to the Past's fairy pond trades rupees for +5 bombs or
  arrows at a time. Minish Cap sells a bigger bomb bag and quiver.
- **For RPG Playground:** "Bomb satchel": carry 10, then 20 bombs, if bombs become limited.

### E3. Slots
- **What it is:** more room for potions, charms or item wheel spots.
- **In other games:** Hyper Light Drifter sells room for more medkits. Hollow Knight
  sells charm notches.
- **For RPG Playground:** more lantern drop slots (D2), or more charm slots (H1).

---

## F. Item power-ups

### F1. Stronger version of a found item
- **What it is:** an item the hero has gets a second form.
- **In other games:** A Link Between Worlds' "nice" items (a stronger boomerang, bow or
  rods). Minish Cap's remote bombs. Link's Awakening's stronger sword after enough
  secret seashells.
- **For RPG Playground:**
  - **Bombs:** a bigger blast, or remote bombs that go off when the player taps the button
    again (great for co-op: one plants, the other triggers).
  - **Jump boots:** long jump (B3).
  - **Flippers:** dive under logs, or swim faster (B3).
  - **Kit's lantern:** a wider light circle for the dark rooms in Ember Caves.

---

## G. Techniques (new moves for the same item)

### G1. Spin attack
- **What it is:** hold the button to charge, release to hit everything around the hero.
- **In other games:** Zelda's spin attack. Minish Cap teaches sword moves from scrolls.
  Hyper Light Drifter sells a charged slash.
- **For RPG Playground:** taught by a sword master NPC for coins. Hold the sword button
  on the phone, release to spin.

### G2. Dash slash
- **What it is:** an attack that moves the hero forward while hitting.
- **In other games:** Hyper Light Drifter's slash dash and dash strike.
- **For RPG Playground:** pairs with a dash (B2) if we add one.

### G3. Sword beam
- **What it is:** at full hearts, each swing also fires a short beam.
- **In other games:** a classic Zelda reward for full health.
- **For RPG Playground:** a good second effect for the tier 2 sword, and our first
  projectile, which would open the target switch puzzles (A5 in PUZZLE_PRIMITIVES.md).

### G4. Deflect
- **What it is:** a well-timed swing sends a projectile back.
- **In other games:** Hyper Light Drifter's sword deflection.
- **For RPG Playground:** only useful once enemies shoot. Keep for later.

---

## H. Charms (choose a few)

### H1. Slot charms
- **What it is:** small passive bonuses, of which the hero can only wear a few at a time.
  The choice is the fun part.
- **In other games:** Hollow Knight's charms cost notches, and the knight can only change
  them on a bench. The Oracle games have magic rings, worn a few at a time.
- **For RPG Playground:** charms swapped at the shrine, two slots to start, more slots for
  sale (E3). Good first charms: coin magnet (I1), longer safety after a hit (C3), slightly
  faster walking, a book compass (I2). Kids can mix and match without any wrong answer.

### H2. Trade-off charms
- **What it is:** a strong bonus with a cost.
- **In other games:** Hollow Knight's fragile charms break when the knight falls, and
  wearing too many charms doubles damage taken.
- **For RPG Playground:** "Glass blade": triple sword damage, but the charm cracks if the
  hero runs out of hearts and the goblin sells repairs. Use sparingly with young players.

---

## I. Economy and information

### I1. Coin magnet and coin luck
- **What it is:** pick up coins from farther away, or get more of them.
- **In other games:** Hollow Knight's Gathering Swarm collects dropped money.
- **For RPG Playground:** "Goblin's lucky charm": guards drop a coin 75% of the time
  instead of 50%. Pays for itself, which makes it a nice first buy.

### I2. Map and compass
- **What it is:** shows where the hero is, or where unfound things are.
- **In other games:** Zelda dungeon maps and compasses. Hollow Knight's Wayward Compass,
  sold in a shop.
- **For RPG Playground:** "Maren's compass": the map marks areas with unfound books or
  chests. Saves a lot of wandering, and young players love it.

### I3. Hints
- **What it is:** pay for a clue.
- **For RPG Playground:** Kit gives a hint about the current room for 1 coin. Cheap, and
  better than getting stuck.

---

## J. Looks (cosmetic)

### J1. Tunics, hats and colors
- **What it is:** a new look that changes no numbers.
- **In other games:** Zelda's tunic colors started as armor tiers. Many modern games sell
  outfits.
- **For RPG Playground:** we already tried several hats for the hero. Sell them, plus
  tunic colors. In co-op, two players can be told apart at a glance, which is useful as
  well as fun. Cosmetics are a good sink for extra coins late in the game.

---

## K. Paid access (side content only)

### K1. Tolls and keys for extras
- **What it is:** pay to open something optional.
- **In other games:** Hollow Knight sells a key that opens more shop stock. Many games
  charge to cross a bridge or open a side room.
- **For RPG Playground:** a goblin who rebuilds a shortcut back to the shrine for coins,
  or opens a bonus room with a chest. Never the main path.

---

## Pricing and pacing

Coins are scarce today (about one per two guards), so prices should start low.

- **Rising costs:** each tier of the same upgrade costs more. Death's Door's stat points
  go up at every step, which keeps each purchase feeling earned.
- **Coins plus a found thing:** Tunic asks for coins *and* a specific item found in a
  chest for each stat point. We could do the same: the tier 2 sword needs coins and a
  "spirit shard" from a hidden chest. That turns shopping into exploring.
- **Gate tiers by gems:** the top tier of each upgrade only appears after a set number
  of gems, so the hero can't over-power the first area.
- **Keep the first buy cheap and visible:** Swift boots at 10 coins, shown on the cart
  from the start, gives players a goal from the first guard.
- **More coin sources:** if upgrades cost 10 to 60 coins, guards alone are slow. Add
  coins under shrubs and pots, small coin piles in hidden chests, and a coin for each
  book found.

A first shop list for the goblin cart:

| Upgrade | Primitive | Price | When it appears |
|---|---|---|---|
| Heart | D1 | 2 | Now |
| Swift boots | B1 | 10 | Start |
| Goblin's lucky charm | I1 | 8 | Start |
| Honed sword (x2) | A1 | 20 | After the sword |
| Kit's spark | C4 | 6 | After 1 gem |
| Maren's compass | I2 | 15 | After 1 gem |
| Wind boots | B1 | 25 | After 2 gems |
| Spirit sword (x3) | A1 + G3 | 60 | After 3 gems |
| Gale boots | B1 | 50 | After the Gale gem |

## Co-op notes

- Each phone keeps its own coins today, so each player buys their own upgrades. That
  feels fair and needs no syncing for prices.
- Upgrades that change what the other phone sees (sword color, boots trail, hats) need
  to be sent the same way positions are, so the partner sees them.
- Damage upgrades must count on the phone that owns the guard, the way guard hits
  already sync, so both phones agree when a guard falls.

## Good upgrade habits

- **Coins buy better, never access.** Items that open areas come from chests.
- **Every upgrade is felt at once.** A sound, a look change and a quick try right after
  buying ("try your new boots!").
- **Show the goal.** Put things on the cart before the player can afford them.
- **No wrong buys for kids.** Avoid upgrades that make the game harder or can be wasted.
- **Change one number per upgrade.** Easier to tune and to explain on a phone.
- **Keep the old feel reachable.** Faster walking must not break timed puzzles.

## Sources

Research for this doc, read on Dec 28, 2026:

- Zelda Wiki (Fandom), "Upgrading": https://zelda.fandom.com/wiki/Upgrading
- Zelda Universe, "A Link to the Past: Equipment Upgrades": https://zeldauniverse.net/guides/a-link-to-the-past/sidequests/equipment-upgrades/
- Thonky, "Minish Cap gear upgrades": https://www.thonky.com/zelda-minish-cap/gear-upgrades
- EIP Gaming, "Death's Door Upgrades Guide": https://dev.eip.gg/deaths-door/guides/upgrades-guide
- Gamepressure, "Tunic: Character development": https://www.gamepressure.com/tunic/character-development/z7f96b
- Hyper Light Drifter Wiki, "Abilities and Upgrades": https://hyperlightdrifter.fandom.com/wiki/Abilities_and_Upgrades
- Hollow Knight Wiki, "Charms": https://hollowknight.wiki/w/Charms
