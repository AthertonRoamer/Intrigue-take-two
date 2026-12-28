# Intrigue take two: design brief

Dec 27, 2026 · @Micah

Take two is a multiplayer engine-building game where each player is a lord with one city and a handful of villages, racing to become the most prosperous. The people run a free market by themselves; the lord steers it by taxing and spending, and competes with other lords through trade, war, spies and letters. It is a separate project from the original Intrigue.

## Read this first, Claude Code

**Everything in this brief is temporary and subject to change.** Build it clean and elegant, so any part can be changed or removed without breaking the rest.

**Replace old systems instead of patching them.** The game starts very small, and systems will keep being added on top of each other. When a new feature does not fit an existing system cleanly:

- Scrap the old system and rewrite it in the most elegant form that covers both the old and new needs.
- Do not bolt special cases, workarounds or half-fitting layers onto old code.
- Delete the code that was replaced. Leave no dead code or duplicate systems behind.

**Include automated tests.** Choose the tests yourself as you build each system, and run them after every rewrite to confirm that what worked before still works. When a design change makes a test outdated, update or delete it.

## Design rules

The original Intrigue got dull because everyone farmed in parallel with no tension. These rules exist to stop that happening again.

1. **Player actions come first.** What can the lord choose, and how does it change the world around him?
2. **Player interactions come second.** How can lords help, hurt and deal with each other?
3. **Systems come third.** A system earns its place by feeding the first two.
4. **No choice is always right.** Every action depends on the situation.
5. **Start thin.** Build every system in its simplest form, see what is fun, then add depth.

The three pillars are production, trade and combat. Economy, population sentiment and spying support them. There is no king for now, and NPC lords play alongside players.

## What the lord can do

The lord never runs the economy directly. He taxes, spends, fights and talks.

| Action | What it does | The catch |
| --- | --- | --- |
| Tax the people | Fills the coffers | Unhappy people work less and pay less |
| Buy goods steadily | Keeps an industry and its know-how alive, such as war gear in peacetime | A constant drain on the coffers |
| Stockpile | Fast protection against losing a supplier | Costs a lot at once and runs out |
| Set tariffs | Pushes his own people to produce what they used to import | Slow to take effect |
| Fund research | Makes every worker in one industry produce more | Slow, but it lasts |
| Fund training | Makes it easier for people to switch jobs | Costs money before it pays off |
| Raise soldiers | Builds an army over a couple of seasons | Costs wages and gear, and spies can see it |
| Raid | Destroys property in a region | Gains no land |
| Possess | Takes a region, which can be sold to his people and taxed | Without soldiers there, an enemy can take it for free |
| Send a spy | Reveals what a rival is building up | Shows the build-up, not the target |
| Send a letter | Says anything to any lord | Takes a season to arrive, and nothing enforces a promise |

**Example: war with your grain supplier.** A lord about to fight the country that grows most of the grain has two options. Tariffs slowly push his own people into farming. Buying up grain is quick but expensive. He can also do both.

## Main screen

The map fills the right side of the screen, and a menu of options sits on the left.

- The menu is split into four tabs, so it does not become a wall of buttons:
  - **Economy:** taxes, tariffs, buying and stockpiling goods, research and training
  - **War:** raising soldiers, raiding and possessing
  - **Spies:** sending spies and reading their reports
  - **Letters:** writing and reading letters
- Clicking a region on the map shows what the lord can do there.
- The player plans his actions, then ends the season.

**This is a debug menu for now, so every stat is visible.** Show everything the game tracks for every lord, town, region, market and agent, including rivals. A debug switch turns this full visibility on and off, and it starts on. With it off, a player sees his own stats but only learns about rivals through his spies, so spying can be playtested. The switch changes what the server sends to each player, not just what the screen shows.

**Season report.** Each season opens with a short list of what changed, such as “two smiths quit” or “grain is up three coins”. Tariffs and research take seasons to pay off, and the report shows players that their choices are working.

## Map

The map is a grid of regions, and each region holds 16 location points in a 4 by 4 layout. Most buildings take one point. A region can mix land types freely.

Each lord starts with one city of about 100 people and four villages of about 25 people each. He also starts with a small trained and equipped army of 30: 10 soldiers in the city and 5 in each village, counted as part of those populations. These numbers are first guesses, so keep them easy to change.

| Land | Produces | Can become |
| --- | --- | --- |
| Field | Grain | Built-up land |
| Pasture | Nothing for now | Field, fairly easily |
| Forest | Nothing for now | Field, with a lot of effort |
| Mine | Iron, when people work it | Not decided |

- Pasture and forest are just non-field land for now. They produce nothing, there is no wood in the game, and their only use is being turned into fields.
- Mines take up a set number of location points, and everyone knows where they are. A mine makes no iron by itself: people have to work it, the same way farmers work a field.
- Each location point of field or mine can only hold a set number of workers, so one mine cannot employ everyone. Keep the limits easy to change.
- Iron is the most important resource because it feeds combat.
- There is a lot of open space between cities and villages, so people do not run out of room to reinvest for a very long time.
- There are no roads yet. Anyone can cross country in any direction for free.

## Economy

The market should emerge from a few simple rules per agent, the way flocking emerges from boids. The game runs one tick per season.

### Agent rules

1. **Eat.** Everyone consumes a set amount of food each season.
2. **Chase profit.** Move toward the work that pays best after costs.
3. **Reinvest.** Spend spare money on growing the business.
4. **Invest to produce.** Each industry needs its own equipment, and farming also needs land. Land is limited and equipment is not.
5. **Train to switch.** Each agent has a skill per job, and a new job takes training. Skills fade slowly when they are not used, so an industry nobody pays for gradually loses its know-how.

There is no separate rule against switching jobs. The cost of equipment and training should make people stay put naturally. Agents have no personality stats for now.

Smiths make war gear straight from iron, with no steps in between.

### How prices are set

Every village and city has its own market, so prices differ from place to place. Each market clears once per season for each good. Buyers and sellers name their limits, and everyone who trades pays the same price.

Hungry people bid whatever they can afford for food. Producers bid up to the extra profit the equipment should earn them.

1. Sort buyers from highest bid to lowest, and sellers from lowest ask to highest.
2. Pair them in order until a buyer’s bid is below the seller’s ask.
3. Find the range of prices that suits everyone. The floor is the higher of the last matched ask and the first unmatched bid. The ceiling is the lower of the last matched bid and the first unmatched ask.
4. Charge the midpoint.

**Worked example.** Three farmers bid 10, 6 and 2 for a plow. Two smiths ask 4 and 8. Only 10 and 4 match. The price must fall between 6 and 8, so the plow sells for 7.

Sorting is the slowest step, so each good costs O(n log n) per season. That is cheap for thousands of agents.

## Merchants

A merchant is an ordinary agent whose job is hauling goods. Trade should arise by itself when one city is better at grain and another at iron.

- Each season he compares last season’s prices in every village and city, including those of his own lord, and picks the best gap after trip costs.
- He buys in the cheap town this season and sells in the expensive one next season.
- Every trip takes one season, whatever the distance.
- The trip cost is cart wear, charged per region crossed.
- Prices can move while he travels, so he can lose money.

## Combat

Combat is either destroying property or taking it over.

1. The lord trains and equips soldiers over a couple of seasons and pays them each season.
2. He sends soldiers he already has to a target region. The march takes one season.
3. Strength comes from soldiers and their gear, with a small bonus for defenders. The larger total wins, and each side loses men according to the other’s strength.
4. The winner chooses to raid or possess the region.

**Holding land.** A lord does not have to leave soldiers in a region he takes, and he keeps it either way. But if no soldiers are there, an enemy can send his own and take it without a fight or any losses. The same rule applies to every region, including a lord’s home land.

**Two armies, one region.** If two lords march into the same empty region in the same season, their armies fight and the winner takes it. Neither side gets the defender’s bonus. If the region has defenders, the attackers fight each other first, and the winner’s surviving soldiers then fight the defenders, who get their bonus as usual. There are no alliances in the code yet, so this applies to everyone.

## Spying

A spy reports that a rival is building up an army, but not who it is meant for. The warning comes from the build-up, because a marching army arrives as fast as news of it. All spies are equally good for now. Each one costs a flat wage every season and cannot be caught yet.

## Sentiment

Unhappy people work less and pay less tax. The same rule covers a lord’s own people and conquered ones. There are no revolts yet.

## Research

The lord pays into one industry, such as farming, mining, smithing or soldiering. Everyone in that industry then produces more. This will be adjusted after it is built.

## Letters

A lord can send free text to any other lord, and it arrives a season later. Deals, threats and lies are left to the players.

There are also a few set letters, such as “trade with me”, “back off” and “ally against him”. NPC lords can read, answer and send these, because they cannot read free text. Players can send them too.

## NPC lords

Build a simple NPC lord early, because most playtesting will be done alone. He uses the same actions as a player and follows a few rules:

- Keep taxes at a medium level.
- Buy war gear when a neighbour’s army grows.
- Attack land that has no soldiers.

## Multiplayer

Build the game as multiplayer from the start, on the existing Godot multiplayer template. Single player and multiplayer run the same game code, and single player is just a game with one human lord.

The season advances once every player has ended his turn.

### Coding rules

1. **The server owns the game.** Players only send what they want to do, such as “set tax to 20%” or “attack this region”. The server checks that each action is legal, runs the season and sends back the results. A client never changes the game state itself. In single player, the player’s own machine acts as the server.
2. **Send each player only what he is allowed to see.** Never send hidden stats and rely on the screen to hide them, because players could dig them out and spying would be pointless. The debug visibility switch changes what the server sends.
3. **Keep the simulation separate from Godot’s scenes.** The world is plain data, and the simulation is code that turns one season into the next. The interface only reads the data it is given. This makes saving, testing and NPC lords much easier.
4. **NPC lords use the same action messages as players.** They get no special access, so anything an NPC lord can do, a player can do too.
5. **Resolve all actions together in a fixed order.** When two lords’ actions conflict, a written rule decides the result. It must never depend on whose message arrived first.
6. **All randomness comes from one seeded generator on the server.** A whole game can then be replayed from its seed and the list of actions, which makes bugs much easier to track down.

## End of the game

The game names no winner for now. It runs for 40 seasons, which is ten years, and ends with a screen comparing every lord’s stats side by side, including coffers, the people’s wealth, sentiment, land owned and everything else the game tracks. Players decide for themselves who did best.

- Record every lord’s stats each season, so the end screen can show how each one rose and fell. The same history helps with tuning the economy.
- Land owned counts every region under a lord’s rule, including land he has sold to his own people.
- Keep the number of seasons easy to change.

## Build order

Build one step at a time, each in its thinnest form and working in both single player and multiplayer. After each step, stop so it can be played and tuned before the next one starts. The debug menu and season report grow with every step.

1. **Core:** the map, the market, farming and mining, a tax control and a button to end the season. Taxes affect sentiment from the start.
2. **Trade:** merchants, tariffs, and the lord buying and stockpiling goods.
3. **War:** soldiers, war gear, raiding and possessing land.
4. **NPC lord:** one simple computer-run lord to play against.
5. **Letters and spies:** free text letters, set letters, spies and the switch that hides rivals’ stats.
6. **Research and training.**
7. **End screen:** the comparison of every lord’s stats after the last season. Record the stats each season from step 1, so the history is there when this is built.

Do not perfect the economy alone before a player has anything to do.

## Saved for later

- Lords only know things through their spies.
- Travel time depends on distance for merchants, soldiers and news. A merchant’s trip then costs the food he eats on the way.
- Roads.
- Revolts.
- Deeper agents, with stats and possibly interviews.
- Something for the rich to spend on, but only if playtests show money piling up. Comfort goods are out.
- Uses for pasture and forest. The idea for forests is endless wood until they are cleared, with harvesting and clearing as separate actions.
- Alliances, so allied armies can camp in the same region without fighting.
