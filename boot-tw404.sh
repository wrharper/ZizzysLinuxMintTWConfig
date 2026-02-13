#!/bin/bash
# TW404 Unified Boot Script (Bridge + Real LAN)
# Starts Solaris VM, waits for LAN IP, starts Solaris TW404 services, then Linux web services

ERROR_LOG="/tmp/tw404-boot-errors.log"
BOOT_LOCK="/tmp/tw404-boot.lock"
SOLARIS_IP="10.0.0.172"

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $1" >> "$ERROR_LOG"
}

###############################################
# 0. PREVENT DUPLICATE RUNS (PID reuse safe)
###############################################
if [ -f "$BOOT_LOCK" ]; then
    LOCK_PID=$(cat "$BOOT_LOCK" 2>/dev/null)

    # Only block if the PID is actually THIS script
    if [ -d "/proc/$LOCK_PID" ] && grep -q "boot-tw404.sh" "/proc/$LOCK_PID/cmdline" 2>/dev/null; then
        log_error "Boot already running (PID $LOCK_PID). Exiting."
        exit 0
    fi
fi

echo $$ > "$BOOT_LOCK"
trap "rm -f '$BOOT_LOCK'" EXIT

echo "TW404 Boot: System settling..."
sleep 2

###############################################
# 1. WAIT FOR br0 TO BE READY
###############################################
echo "Waiting for br0 to be fully up..."

for i in {1..20}; do
    if ip link show br0 | grep -q "state UP"; then
        echo "br0 is ready."
        break
    fi
    echo "br0 not ready yet..."
    sleep 1
done

###############################################
# 2. CREATE TAP0 + ATTACH TO BRIDGE
###############################################
echo "Setting up tap0..."

if ! ip link show tap0 >/dev/null 2>&1; then
    echo "Creating tap0..."
    sudo ip tuntap add dev tap0 mode tap || { echo "Failed to create tap0"; exit 1; }
fi

sudo ip link set tap0 up || { echo "Failed to bring tap0 up"; exit 1; }
sudo ip link set tap0 master br0 || { echo "Failed to attach tap0 to br0"; exit 1; }


echo "Disabling STP on br0..."
brctl stp br0 off || true

echo "Forcing no network management"
nmcli device set br0 managed no
nmcli device set enx4cea4168e831 managed no
nmcli device set tap0 managed no 2>/dev/null || true

sudo ethtool -K enx4cea4168e831 gro off gso off tso off lro off rx off tx off
sudo ethtool -K tap0 gro off gso off tso off lro off rx off tx off

###############################################
# 3. START QEMU SOLARIS VM
###############################################
echo "Starting Solaris VM..."

# Bind VNC to :0 to avoid early-IP race condition
qemu-system-x86_64 \
  -enable-kvm \
  -cpu host \
  -smp 4 \
  -m 8192 \
  -drive file=/home/asdf/vm2.qcow2,format=qcow2 \
  -netdev tap,id=net0,ifname=tap0,script=no,downscript=no \
  -device e1000,netdev=net0 \
  -display none \
  -vnc :0 \
  &

QEMU_PID=$!
echo "QEMU PID: $QEMU_PID"

###############################################
# 4. WAIT FOR SOLARIS TO COME ONLINE (PING)
###############################################
echo "Waiting for Solaris ($SOLARIS_IP) to respond..."

for i in {1..90}; do
    if ping -c1 -W1 "$SOLARIS_IP" >/dev/null 2>&1; then
        echo "Solaris is online!"
        break
    fi
    echo "Attempt $i: Solaris not ready..."
    sleep 2
done

if ! ping -c1 -W1 "$SOLARIS_IP" >/dev/null 2>&1; then
    log_error "Solaris never came online"
    exit 1
fi

###############################################
# 5. START SOLARIS TW404 SERVICES (multi.sh)
###############################################
echo "Starting Solaris TW404 services via multi.sh..."

# Wait for Cinnamon session to be ready for GUI terminals
echo "Waiting for Cinnamon session to be ready..."
for i in {1..30}; do
    if pgrep -x "cinnamon-session" >/dev/null; then
        echo "Cinnamon session detected."
        break
    fi
    sleep 1
done

MULTI_SCRIPT="/home/asdf/Desktop/tw404/multi.sh"

if [ ! -f "$MULTI_SCRIPT" ]; then
    log_error "multi.sh not found at $MULTI_SCRIPT"
else
    bash "$MULTI_SCRIPT" watch || log_error "multi.sh watch failed"
fi

###############################################
# 6. START LINUX WEB SERVICES
###############################################
WEB_DIR="/home/asdf/Desktop/tw404/accountweb"

APP_PY="$WEB_DIR/app.py"
ADMIN_PY="$WEB_DIR/admin_app.py"

echo "Starting Linux web services..."

# Start app.py (public 9080)
if ! pgrep -f "python3.*app.py" >/dev/null; then
    echo "Starting app.py..."
    nohup python3 "$APP_PY" > /tmp/app.log 2>&1 &
    sleep 1
else
    echo "app.py already running"
fi

# Start admin_app.py (local-only 8081)
if ! pgrep -f "python3.*admin_app.py" >/dev/null; then
    echo "Starting admin_app.py..."
    nohup python3 "$ADMIN_PY" > /tmp/admin_app.log 2>&1 &
    sleep 1
else
    echo "admin_app.py already running"
fi

###############################################
# 7. FINAL HEALTH CHECK
###############################################
echo "Performing final health checks..."

if ! pgrep -f "python3.*app.py" >/dev/null; then
    log_error "app.py failed to start"
fi

if ! pgrep -f "python3.*admin_app.py" >/dev/null; then
    log_error "admin_app.py failed to start"
fi

echo "TW404 Boot Complete."

if [ -f "$ERROR_LOG" ] && [ -s "$ERROR_LOG" ]; then
    echo "Some errors occurred. See $ERROR_LOG"
else
    rm -f "$ERROR_LOG"
fi

exit 0

