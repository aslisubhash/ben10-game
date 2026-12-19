# Project rules

- Read docs/design.md for the requested milestone before changing gameplay.
- `game/` is the Godot root. Pinned engine: **Godot 4.8-stable**, Compatibility renderer. Keep both.
- Use typed GDScript. Keep `art_src/` and `tools/art/` outside `game/`.
- Exclude credentials from exports. Make no paid requests.
- Use primitive test bodies until approved assets exist.
- Content lives in `game/data/*.json`. Regenerate forms with `python3 tools/gen_forms.py`; never hand-edit `forms.json`.
- Only `GameState.grant_reward()` may add XP; every reward has a permanent unique id.
- After a change: run the validator and tests (commands below), list modified files, and report checks that could not run.
- Never report a design target as measured performance.

## Checks (from the repository root)

```
godot --headless --path game --import
godot --headless --path game --script res://tests/check_scripts.gd
godot --headless --path game --script res://tests/run.gd
godot --headless --path game --script res://tests/playthrough.gd
```

Test scripts run before autoloads exist: inside `tests/*.gd`, load classes that
reference autoloads with `load("res://...").new()` rather than by class name.
