#!/bin/bash
# Robust startup for Camoufox under a virtual display.
#
# Preferred mode (default): HEADLESS=virtual
#   → Camoufox starts/stops its own Xvfb via VirtualDisplay.
# Fallback: HEADLESS=false + external Xvfb managed here.
set -euo pipefail

# Clean leftover Xvfb locks from previous crashed containers
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99 2>/dev/null || true
mkdir -p /tmp/.X11-unix
chmod 1777 /tmp/.X11-unix 2>/dev/null || true

# Default to Camoufox-managed virtual display (most reliable in containers)
export HEADLESS="${HEADLESS:-virtual}"

# Give Camoufox a usable screen size (1x1 default can break widget layout)
export CAMOUFOX_VIRTUAL_DISPLAY_SIZE="${CAMOUFOX_VIRTUAL_DISPLAY_SIZE:-1280x900x24}"

if [ "${HEADLESS}" = "false" ] || [ "${HEADLESS}" = "0" ]; then
    # User explicitly wants external Xvfb + headed browser
    if [ -z "${DISPLAY:-}" ]; then
        echo "[entrypoint] starting external Xvfb on :99 ..."
        Xvfb :99 -screen 0 1280x900x24 -ac +extension GLX +render -noreset -nolisten tcp &
        XVFB_PID=$!
        export DISPLAY=:99

        # Wait until the display is actually ready (max ~5 s)
        for i in $(seq 1 50); do
            if xdpyinfo -display :99 >/dev/null 2>&1; then
                echo "[entrypoint] Xvfb ready (pid=$XVFB_PID)"
                break
            fi
            if ! kill -0 "$XVFB_PID" 2>/dev/null; then
                echo "[entrypoint] ERROR: Xvfb died during startup" >&2
                exit 1
            fi
            sleep 0.1
        done

        if ! xdpyinfo -display :99 >/dev/null 2>&1; then
            echo "[entrypoint] ERROR: Xvfb failed to become ready" >&2
            exit 1
        fi
    fi
else
    echo "[entrypoint] HEADLESS=${HEADLESS} (Camoufox will manage virtual display)"
fi

exec python3 -m app
