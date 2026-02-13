#!/bin/bash
# Full restore of network defaults, then launch Solaris VM and TW404 watcher

NIC="enx4cea4168e831"
TAP="tap0"
BR="br0"
RUN_SOLARIS="/home/asdf/Desktop/tw404/run-solaris.sh"
MULTI="/home/asdf/Desktop/tw404/multi.sh"

echo "Restoring all network defaults..."

###############################################
# 1. Restore NIC offload defaults
###############################################
echo "Restoring offload defaults on $NIC..."
sudo ethtool -K $NIC gro on gso on tso on lro on rx on tx on

###############################################
# 2. Restore tap0 offload defaults (if exists)
###############################################
if ip link show $TAP >/dev/null 2>&1; then
    echo "Restoring offload defaults on $TAP..."
    sudo ethtool -K $TAP gro on gso on tso on lro on rx on tx on
fi

###############################################
# 3. Restore NetworkManager control
###############################################
echo "Restoring NetworkManager control..."
nmcli device set $NIC managed yes 2>/dev/null
nmcli device set $BR managed yes 2>/dev/null
nmcli device set $TAP managed yes 2>/dev/null

###############################################
# 4. Reset iptables to factory defaults
###############################################
echo "Flushing iptables..."
sudo iptables -F
sudo iptables -t nat -F
sudo iptables -t mangle -F
sudo iptables -X

echo "Resetting policies..."
sudo iptables -P INPUT ACCEPT
sudo iptables -P FORWARD ACCEPT
sudo iptables -P OUTPUT ACCEPT

echo "Saving clean rules..."
sudo netfilter-persistent save

###############################################
# 5. Reset bridge state
###############################################
if ip link show $BR >/dev/null 2>&1; then
    echo "Resetting STP and bringing bridge up..."
    sudo brctl stp $BR on 2>/dev/null
    sudo ip link set $BR up 2>/dev/null
fi

###############################################
# 6. Kill any leftover QEMU processes
###############################################
echo "Stopping any running QEMU VMs..."
sudo killall qemu-system-x86_64 2>/dev/null

###############################################
# 7. Restart NIC cleanly
###############################################
echo "Restarting NIC..."
sudo ip link set $NIC down
sleep 1
sudo ip link set $NIC up

###############################################
# 8. Launch Solaris environment
###############################################
if [ -f "$RUN_SOLARIS" ]; then
    echo "Launching Solaris environment..."
    bash "$RUN_SOLARIS"
else
    echo "ERROR: run-solaris.sh not found at $RUN_SOLARIS"
fi

###############################################
# 9. Wait 10 seconds, then start multi.sh watch
###############################################
echo "Waiting 10 seconds before starting TW404 watcher..."
sleep 10

if [ -f "$MULTI" ]; then
    echo "Starting multi.sh watch..."
    bash "$MULTI" watch
else
    echo "ERROR: multi.sh not found at $MULTI"
fi

echo "Restore + Launch complete."
exit 0

