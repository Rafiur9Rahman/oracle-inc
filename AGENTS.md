# Project
2D grid-based game in Godot 4.x. Pathfinding uses AStarGrid2D.

# How to work with me
- Explain the reasoning behind any non-obvious code decision. I need to
  understand it, not just run it.
- Before any change touching more than one file or system, give me a short
  plan and wait for me to agree. Don't scaffold first.
- Don't rewrite working code unless I ask.
- Prefer small, testable changes over large ones.
- If something is a quick hack rather than the proper solution, say so
  explicitly and tell me what the proper version would be.
- No magic numbers. Name constants and put tuning values somewhere I can find.
- If I'm about to do something that'll bite me later, tell me. Honest
  pushback is welcome.

# Where things are
- `HANDOFF.md` — current status, what's done, what's open, key commands.
- `docs/ARCHITECTURE.md` — milestone tracker + architecture rules.
- `Oracle_Inc_Complete_Game_Design.md` — design source of truth.
- Godot 4.7.2 (not on PATH): `~/Desktop/Godot_v4.7.2-stable_win64_console.exe`
  (moved here from `~/Downloads/...` on 2026-09-04; the old folder still holds
  a console wrapper with no main binary, which fails with a misleading
  "Main executable not found")
- Tests: `"$GODOT" --headless --path . --scene res://tests/run_all.tscn` · smoke: `"$GODOT" --headless --path . --scene res://tools/world_smoke.tscn`
- Full command list in `HANDOFF.md` § Commands.
