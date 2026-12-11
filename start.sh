#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

VENV_DIR="${VENV_DIR:-$SCRIPT_DIR/.venv}"
REQUIREMENTS_FILE="$SCRIPT_DIR/requirements.txt"
APP_FILE="$SCRIPT_DIR/main.py"

find_python() {
  if [ -n "${PYTHON_BIN:-}" ]; then
    if command -v "$PYTHON_BIN" >/dev/null 2>&1; then
      printf '%s\n' "$PYTHON_BIN"
      return 0
    fi
    echo "Error: PYTHON_BIN='$PYTHON_BIN' was not found." >&2
    return 1
  fi

  local candidate
  for candidate in python3.12 python3.11 python3.13 python3.10 python3 python; do
    if command -v "$candidate" >/dev/null 2>&1; then
      if "$candidate" -c 'import sys; sys.exit(0 if (3, 10) <= sys.version_info < (3, 14) else 1)' >/dev/null 2>&1; then
        printf '%s\n' "$candidate"
        return 0
      fi
    fi
  done

  echo "Error: A compatible Python version (3.10–3.13) is required by requirements.txt (e.g. torch==2.7.0) but was not found." >&2
  echo "Install Python 3.12 (e.g. 'brew install python@3.12' on macOS or 'sudo apt install python3.12 python3.12-venv' on Ubuntu/Debian), or set PYTHON_BIN." >&2
  return 1
}

if [ ! -f "$APP_FILE" ]; then
  echo "Error: Application entry point not found at $APP_FILE" >&2
  exit 1
fi

if [ ! -x "$VENV_DIR/bin/python" ]; then
  PYTHON_CMD="$(find_python)"
  echo "Virtual environment not found at $VENV_DIR. Creating one with $PYTHON_CMD..."

  if ! "$PYTHON_CMD" -m venv "$VENV_DIR"; then
    echo "Error: Failed to create virtual environment." >&2
    echo "On Debian/Ubuntu, you may need to install python3-venv." >&2
    rm -rf "$VENV_DIR"
    exit 1
  fi

  if [ ! -f "$REQUIREMENTS_FILE" ]; then
    echo "Error: Requirements file not found at $REQUIREMENTS_FILE" >&2
    rm -rf "$VENV_DIR"
    exit 1
  fi

  echo "Installing dependencies from $REQUIREMENTS_FILE..."
  if ! "$VENV_DIR/bin/python" -m pip install --upgrade pip || \
     ! "$VENV_DIR/bin/python" -m pip install -r "$REQUIREMENTS_FILE"; then
    echo "Error: Failed to install dependencies." >&2
    rm -rf "$VENV_DIR"
    exit 1
  fi
fi

# shellcheck disable=SC1091
source "$VENV_DIR/bin/activate"

echo "Starting PromptMe on http://127.0.0.1:5000 ..."
if [ "$#" -gt 0 ]; then
  exec python "$APP_FILE" "$@"
else
  exec python "$APP_FILE"
fi
