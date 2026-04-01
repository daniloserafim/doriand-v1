# Debugging And Fix Iteration Rules

Strict rule: every debugging or bug-fixing workflow for this project must begin by reading `logs/current.log`.

Do not guess the current failure mode from memory, code inspection alone, or old terminal output. Read `logs/current.log` first, then decide what to fix.

Every automated or manual fix iteration must follow this loop exactly:

1. Run the project with `/usr/local/bin/godot4`, using headless mode when possible for validation.
2. Read `logs/current.log` immediately after the run finishes.
3. Identify the single highest-priority issue recorded in that log.
4. Fix that issue without changing gameplay rules or adding unrelated features.
5. Rerun the project.
6. Read `logs/current.log` again.
7. Repeat until the project is stable.

Enforcement notes:

- Always prefer `/usr/local/bin/godot4 --headless --path . --quit` for validation unless a graphical run is required.
- Do not make code changes after a validation run until `logs/current.log` has been inspected.
- Treat `logs/current.log` as the canonical project-code runtime log.
- Engine/editor/debugger messages are not always capturable directly from project code. When those messages matter, preserve CLI stdout/stderr and append it to `logs/current.log` with `scripts/debug/run_headless_validation.sh`.
