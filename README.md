# Intrigue-take-two
A second attempt to make intrigue

The design is in `game_design_docs`. Built so far: steps 1 and 2 of its build order (map, market, farming, mining, tax, merchants, tariffs, and the lord buying, storing and selling goods).

## Running it

Open the project in Godot 4.8 and run it. Single Player opens a game at once. Multiplayer uses the menus of `multiplayer_template`.

Run the tests from the project folder (open the project in the editor once first, or run with `--import`):

```bash
godot --headless --path . -s tests/run_tests.gd
```

## The web build

The `index.*` files in the project folder are the game exported for browsers. A web host needs all of them; `index.html` doesn't run when opened straight from disk. It isn't updated by itself. After changes, export it again (with Godot's export templates installed):

```bash
godot --headless --path . --export-release Web index.html
```

Single player works. Multiplayer in a browser needs a dedicated server on WebRTC first: see Online Transport in `multiplayer_template/main/configuration/configuration.gd`.

## Where things are

- `game/simulation`: the world as plain data, and the rules that turn one season into the next. `simulation.gd` shows the order things happen in, and `game_settings.gd` has every number there is to tune.
- `game/match`: `match_server.gd` gathers the turns and runs the game, `match.gd` carries turns and views over the network. `match_options.gd` is what players choose on the settings page; a match goes by its host's.
- `game/ui`: the main screen. It only knows the view the server sends, which `game/simulation/world_view.gd` puts together.
- `tests`: the automated tests.
