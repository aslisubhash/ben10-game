# Halvern Rift

An open-world rescue adventure greybox for low-end PCs, built in **Godot
4.8-stable** with the Compatibility renderer. This is the first playable:
chapter 01, "The stranded bus", with five forms, a team of allies, saves,
settings and a test suite. Bodies are primitive shapes until approved art
exists.

See [docs/design.md](docs/design.md) for what is built and how it maps to the
design guide.

## Run

```bash
godot --path game
```

The first launch imports the project. Start **New game**, watch or skip the
prologue, then follow the objective panel at the top right.

## Web build

The game also runs in a browser (single-threaded Web export). You need the
Godot 4.8 Web export template (`web_nothreads_release.zip`) installed:

```bash
godot --headless --path game --export-release "Web" ../builds/web/index.html
```

```bash
python3 tools/package_web.py builds/web
```

The second step wraps `index.pck` into `index.pck.js` for hosts that refuse
`.pck` files. Click the game once to capture the mouse for camera look.

## Controls

| Action | Keyboard and mouse |
| --- | --- |
| Move, look, jump, dodge | WASD, mouse, Space, Shift |
| Primary, secondary | LMB, RMB |
| Utility, travel (hold), burst | E, Q, R |
| Interact (hold for levers) | F |
| Partner assist | C |
| Form wheel (hold), revert | Tab, T |
| Team, map, pause | Z, M, Esc |

All actions can be rebound in Settings, which also has comfort options
(reduced flash, camera shake, wheel pause) and quality presets.

## Checks

From the repository root:

```bash
godot --headless --path game --import
```

```bash
godot --headless --path game --script res://tests/check_scripts.gd
```

```bash
godot --headless --path game --script res://tests/run.gd
```

```bash
godot --headless --path game --script res://tests/playthrough.gd
```

`run.gd` covers the rules, the content validator and the save service.
`playthrough.gd` plays chapter 01 end to end in the real world twice, once with
powers and once by the manual route. It takes a few minutes.

## Content

Content lives in `game/data/*.json`. `forms.json` is generated:

```bash
python3 tools/gen_forms.py
```
