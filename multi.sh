#!/bin/bash

# ===========================
#   CONFIGURATION
# ===========================

SOLARIS_HOST="solaris"
TW404_DIR="/tw404"

# ===========================
#   SOLARIS PROCESS SCANNER
# ===========================

scan_solaris() {
    ssh $SOLARIS_HOST "
        echo '--- Solaris TW404 Scan ---'

        echo 'DB:'
        ps -ef | grep '[d]b -d'

        echo
        echo 'jtales:'
        ps -ef | grep '[j]tales'

        echo
        echo 'start scripts:'
        ps -ef | grep '[s]tart[0-9]'

        echo
        echo 'wrappers:'
        ps -ef | grep '[c]d /tw404'

        echo '---------------------------'
    "
}

# ===========================
#   SOLARIS CLEANUP
# ===========================

cleanup_solaris() {
    echo "Requesting graceful shutdown on Solaris..."

    ssh $SOLARIS_HOST "
        pkill -f '[d]b -d' 2>/dev/null
        pkill -f '[j]tales' 2>/dev/null
        pkill -f '[s]tart[0-9]' 2>/dev/null
    "

    echo "Waiting for Solaris processes to exit gracefully..."
    for i in {1..20}; do
        SOLARIS_PROCS=$(ssh $SOLARIS_HOST "pgrep -f 'db -d|jtales|start[0-9]' | wc -l")
        if [ "$SOLARIS_PROCS" -eq 0 ]; then
            echo "Solaris processes exited cleanly."
            break
        fi
        echo "Still shutting down... ($SOLARIS_PROCS remaining)"
        sleep 1
    done

    if [ "$SOLARIS_PROCS" -ne 0 ]; then
        echo "Forcing kill of remaining Solaris processes..."
        ssh $SOLARIS_HOST "
            pkill -9 -f '[d]b -d' 2>/dev/null
            pkill -9 -f '[j]tales' 2>/dev/null
            pkill -9 -f '[s]tart[0-9]' 2>/dev/null
        "
    fi

    echo "Solaris cleanup complete."
}

# ===========================
#   LINUX PROCESS SCANNER
# ===========================

scan_linux() {
    echo "--- Linux TW404 Scan ---"

    echo "SSH wrappers:"
    pgrep -af "ssh .*${SOLARIS_HOST}"

    echo
    echo "Gnome-terminal shells:"
    pgrep -af "bash -c ssh"

    echo "------------------------"
}

# ===========================
#   LINUX CLEANUP
# ===========================

cleanup_linux() {
    echo "Killing Linux-side SSH wrappers and terminals..."

    pkill -f "bash -c ssh .*${SOLARIS_HOST}" 2>/dev/null
    pkill -f "ssh .*${SOLARIS_HOST}" 2>/dev/null

    echo "Linux cleanup complete."
}

# ===========================
#   STATUS COMMAND
# ===========================

status() {
    scan_linux
    scan_solaris
}

# ===========================
#   STOP COMMAND
# ===========================

stop() {
    echo "Stopping TW404 servers..."
    cleanup_linux
    cleanup_solaris
    echo "All TW404 servers stopped."
}

# ===========================
#   START COMMAND
# ===========================

start() {
    echo "Ensuring no old TW404 processes are running..."
    stop

    echo "Waiting for all Solaris and Linux TW404 processes to fully exit..."
    for i in {1..20}; do
        SOLARIS_PROCS=$(ssh $SOLARIS_HOST "pgrep -f 'db -d|jtales|start[0-9]' | wc -l")
        LINUX_PROCS=$(pgrep -f "ssh .*${SOLARIS_HOST}" | wc -l)

        if [ "$SOLARIS_PROCS" -eq 0 ] && [ "$LINUX_PROCS" -eq 0 ]; then
            echo "All processes fully stopped."
            break
        fi

        echo "Still waiting... (Solaris: $SOLARIS_PROCS, Linux: $LINUX_PROCS)"
        sleep 1
    done

    echo "Launching TW404 terminals..."

    gnome-terminal --title="TW404 DB" --window-with-profile=minimized -- bash -c '
        ssh solaris "cd /tw404/db && ./db -d 12";
        read -p "Press Enter to close..."
    '

    gnome-terminal --title="TW404 jtales0" --window-with-profile=minimized -- bash -c '
        ssh solaris "cd /tw404/jtales0 && ./start0";
        read -p "Press Enter to close..."
    '

    gnome-terminal --title="TW404 jtales1" --window-with-profile=minimized -- bash -c '
        ssh solaris "cd /tw404/jtales0 && ./start1";
        read -p "Press Enter to close..."
    '

    gnome-terminal --title="TW404 jtales2" --window-with-profile=minimized -- bash -c '
        ssh solaris "cd /tw404/jtales0 && ./start2";
        read -p "Press Enter to close..."
    '

    echo "TW404 servers launched."
}

# ===========================
#   WATCH MODE
# ===========================

watch_mode() {
    echo "Starting TW404 watch mode..."
    echo "This will monitor Solaris and Linux processes and auto-restart if needed."
    echo "Press Ctrl+C to exit."
    echo

    OTHER_WATCHERS=$(pgrep -f "multi.sh watch" | grep -v $$)

    if [ -n "$OTHER_WATCHERS" ]; then
        echo "Another watcher is running. Killing it..."
        echo "$OTHER_WATCHERS" | xargs kill -9 2>/dev/null
        echo "Old watcher terminated."
    fi

    # Initial cleanup + start
    echo "Launching clean TW404 stack..."
    start

    while true; do
        # Count Solaris processes
        SOLARIS_PROCS=$(ssh $SOLARIS_HOST "pgrep -f 'db -d|jtales|start[0-9]' | wc -l")

        # Count Linux SSH wrappers
        LINUX_PROCS=$(pgrep -f "ssh .*${SOLARIS_HOST}" | wc -l)

        # Detect missing processes (crash)
        if [ "$SOLARIS_PROCS" -lt 4 ] || [ "$LINUX_PROCS" -lt 4 ]; then
            echo "[$(date)] TW404 crash detected!"
            echo "Solaris: $SOLARIS_PROCS"
            echo "Linux:   $LINUX_PROCS"
            echo "Restarting TW404 stack..."
            start
            continue
        fi

        sleep 5
    done
}

# ===========================
#   COMMAND DISPATCH
# ===========================

case "$1" in
    start) start ;;
    stop) stop ;;
    status) status ;;
    watch) watch_mode ;;
    *)
        echo "Usage: $0 {start|stop|status|watch}"
        ;;
esac

