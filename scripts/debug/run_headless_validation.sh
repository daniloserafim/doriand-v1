#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PROJECT_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)"
TEMP_OUTPUT="$(mktemp)"

cleanup() {
	rm -f "$TEMP_OUTPUT"
}
trap cleanup EXIT INT TERM

/usr/local/bin/godot4 --headless --path "$PROJECT_ROOT" --quit >"$TEMP_OUTPUT" 2>&1
STATUS=$?

LOG_FILE="$PROJECT_ROOT/logs/current.log"
if [ -f "$LOG_FILE" ]; then
	{
		printf '\n[CLI_CAPTURE] appended after Godot exit code %s\n' "$STATUS"
		cat "$TEMP_OUTPUT"
	} >>"$LOG_FILE"
else
	mkdir -p "$PROJECT_ROOT/logs"
	mv "$TEMP_OUTPUT" "$LOG_FILE"
	TEMP_OUTPUT=""
fi

exit "$STATUS"
