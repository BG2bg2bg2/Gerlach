# Finds the engine. Other scripts load this file: . "$(dirname "$0")/engine.sh"
# Order: the GODOT variable, .engine/ in this project (made by tools/setup.sh), or the shared folder on James's server.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) ENGINE_FILE=godot.windows.editor.x86_64.exe ;; *) ENGINE_FILE=godot.linuxbsd.editor.x86_64 ;; esac
G="${GODOT:-}"
for d in "$ROOT/.engine" "$HOME/games/tools"; do [ -z "$G" ] && [ -f "$d/$ENGINE_FILE" ] && G="$d/$ENGINE_FILE"; done
if [ -z "$G" ]; then echo "The engine is not installed yet. Run setup first (setup.bat, or tools/setup.sh)."; exit 1; fi
TEMPLATE=""
for d in "$ROOT/.engine" "$HOME/games/tools"; do [ -z "$TEMPLATE" ] && [ -f "$d/godot.windows.template_release.x86_64.exe" ] && TEMPLATE="$d/godot.windows.template_release.x86_64.exe"; done
limit() { if command -v timeout >/dev/null 2>&1; then timeout "$@"; else shift; "$@"; fi; }
export G GODOT="$G" TEMPLATE
