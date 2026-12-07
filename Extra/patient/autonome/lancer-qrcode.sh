#!/usr/bin/env bash
# Lance le module qrcode_patients.py en mode verification complete.
# Cree le venv et installe les dependances si necessaire.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/venv"
REQUIREMENTS="$SCRIPT_DIR/requirements.txt"

if [ ! -d "$VENV" ]; then
    echo "Creation du venv..."
    python3 -m venv "$VENV"
fi

if ! "$VENV/bin/python" -c "import qrcode, cv2, numpy, pika" 2>/dev/null; then
    echo "Installation des dependances Python..."
    "$VENV/bin/pip" install --retries 10 --timeout 60 -q -r "$REQUIREMENTS"
fi

"$VENV/bin/python" "$SCRIPT_DIR/qrcode_patients.py" "$@"
