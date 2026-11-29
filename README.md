# Features

Different towers, enemies, upgrades, saving and loading, etc.

# Adding content

All game data lives in `globals_and_resources/game_const.gd` (the `GameC` autoload). Its header lists what to add for a new tower, enemy, level or upgrade. Menus and the HUD build their buttons from that data.

# Smoke test

Plays both levels automatically with every tower type, plus a loss, the menus, and save conversion. It never touches your real save file.

```
<path to Godot>_console.exe --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```

It prints `ALL SMOKE TESTS PASSED` and exits with code 0 when everything works. `tests/screenshots.tscn` saves screenshots of the menus and a level (run it without `--headless`).

# Tools

`tools/slime_generator/slime.py` draws the procedural slime sprite sheets (32×32 and 64×64). Godot ignores the `tools` folder.
