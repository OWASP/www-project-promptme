#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

VENV_DIR="${VENV_DIR:-$SCRIPT_DIR/.venv}"
REQUIREMENTS_FILE="$SCRIPT_DIR/requirements.txt"
APP_FILE="$SCRIPT_DIR/main.py"
# Copy of the requirements last installed successfully; used to detect changes and interrupted installs.
INSTALLED_MARKER="$VENV_DIR/.requirements.installed"

# Supported range is bounded by requirements.txt (e.g. torch==2.7.0 has no wheels for Python 3.14+).
MIN_PYTHON="3.10"
MAX_PYTHON="3.13"

is_supported_python() {
  "$1" -c "import sys; sys.exit(0 if (3, ${MIN_PYTHON#3.}) <= sys.version_info[:2] <= (3, ${MAX_PYTHON#3.}) else 1)" >/dev/null 2>&1
}

find_python() {
  if [ -n "${PYTHON_BIN:-}" ]; then
    if ! command -v "$PYTHON_BIN" >/dev/null 2>&1; then
      echo "Error: PYTHON_BIN='$PYTHON_BIN' was not found." >&2
      return 1
    fi
    if ! is_supported_python "$PYTHON_BIN"; then
      echo "Error: PYTHON_BIN='$PYTHON_BIN' is not Python $MIN_PYTHON–$MAX_PYTHON." >&2
      return 1
    fi
    printf '%s\n' "$PYTHON_BIN"
    return 0
  fi

  # Prefer the most widely tested versions before falling back to generic names.
  local candidate
  for candidate in python3.12 python3.11 python3.13 python3.10 python3 python; do
    if command -v "$candidate" >/dev/null 2>&1 && is_supported_python "$candidate"; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  echo "Error: Python $MIN_PYTHON–$MAX_PYTHON is required by requirements.txt but was not found." >&2
  echo "Install Python 3.12 (e.g. 'brew install python@3.12' on macOS or 'sudo apt install python3.12 python3.12-venv' on Ubuntu/Debian), or set PYTHON_BIN." >&2
  return 1
}

if [ ! -f "$APP_FILE" ]; then
  echo "Error: Application entry point not found at $APP_FILE" >&2
  exit 1
fi

if [ ! -f "$REQUIREMENTS_FILE" ]; then
  echo "Error: Requirements file not found at $REQUIREMENTS_FILE" >&2
  exit 1
fi

if [ ! -x "$VENV_DIR/bin/python" ]; then
  # Never populate (and later clean up) a directory that is not ours.
  if [ -e "$VENV_DIR" ]; then
    echo "Error: $VENV_DIR exists but is not a Python virtual environment. Remove it or set VENV_DIR." >&2
    exit 1
  fi

  PYTHON_CMD="$(find_python)"
  echo "Virtual environment not found at $VENV_DIR. Creating one with $PYTHON_CMD..."

  if ! "$PYTHON_CMD" -m venv "$VENV_DIR"; then
    echo "Error: Failed to create virtual environment." >&2
    echo "On Debian/Ubuntu, you may need to install python3-venv." >&2
    rm -rf "$VENV_DIR"
    exit 1
  fi
elif [ -n "${PYTHON_BIN:-}" ]; then
  echo "Note: reusing existing virtual environment at $VENV_DIR; PYTHON_BIN is only used when creating it." >&2
fi

if ! cmp -s "$REQUIREMENTS_FILE" "$INSTALLED_MARKER"; then
  echo "Installing dependencies from $REQUIREMENTS_FILE..."
  if ! "$VENV_DIR/bin/python" -m pip install --upgrade pip || \
     ! "$VENV_DIR/bin/python" -m pip install -r "$REQUIREMENTS_FILE"; then
    echo "Error: Failed to install dependencies. Fix the error above and re-run $0." >&2
    exit 1
  fi
  cp "$REQUIREMENTS_FILE" "$INSTALLED_MARKER"
fi

echo "Starting PromptMe on http://127.0.0.1:5000 ..."
# main.py launches every challenge with sys.executable, so running it with the venv's Python is enough.
if [ "$#" -gt 0 ]; then
  exec "$VENV_DIR/bin/python" "$APP_FILE" "$@"
else
  exec "$VENV_DIR/bin/python" "$APP_FILE"
fi
