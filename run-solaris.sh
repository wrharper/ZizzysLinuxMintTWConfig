#!/bin/bash

echo "Starting Solaris VM..."

# Ensure tap0 exists and is up
if ! ip link show tap0 >/dev/null 2>&1; then
    echo "Creating tap0..."
    sudo ip tuntap add dev tap0 mode tap || { echo "Failed to create tap0"; exit 1; }
fi

sudo ip link set tap0 up
sudo ip link set tap0 master br0

# Disable NetworkManager interference
nmcli device set tap0 managed no 2>/dev/null
nmcli device set br0 managed no 2>/dev/null
nmcli device set enx4cea4168e831 managed no 2>/dev/null

# Launch QEMU (correct command)
qemu-system-x86_64 \
  -enable-kvm \
  -cpu host \
  -smp 4 \
  -m 8192 \
  -drive file=/home/asdf/vm2.qcow2,format=qcow2 \
  -netdev tap,id=net0,ifname=tap0,script=no,downscript=no \
  -device e1000,netdev=net0 \
  -display none \
  -vnc :0 &

QEMU_PID=$!
echo "QEMU started with PID $QEMU_PID"

echo "Waiting 10 seconds before launching multi.sh watch..."
sleep 10

MULTI="/home/asdf/Desktop/tw404/multi.sh"

if [ -f "$MULTI" ]; then
    echo "Launching multi.sh watch..."
    bash "$MULTI" watch
else
    echo "ERROR: multi.sh not found at $MULTI"
fi

exit 0

