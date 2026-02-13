# Zizzys Linux Mint TW404 Home Bin Scripts

Essential shell scripts for TW404 game server management on Linux Mint. Collection of utilities for bootstrapping, server control, and configuration restoration.

## Scripts

### boot-tw404.sh
Bootstrap script for initializing TW404 services. Starts all game servers, web services, and performs health checks.

**Usage:**
```bash
./boot-tw404.sh
```

**What it does:**
- Validates SSH connectivity to Solaris backend
- Starts database server
- Starts all game server instances (jtales0, jtales1, jtales2)
- Launches web services (account creation, admin dashboard)
- Performs health checks
- Logs output to `/tmp/tw404-boot-errors.log`

### multi.sh
Multi-purpose utility for managing multiple server instances simultaneously.

**Usage:**
```bash
./multi.sh [command]
```

**Commands:**
- Start/stop/restart all game servers
- Check status of all instances
- View logs for multiple servers

### run-solaris.sh
Direct SSH trigger to start game servers on Solaris backend.

**Usage:**
```bash
./run-solaris.sh
```

**Requirements:**
- SSH passwordless access configured (`ssh solaris` must work)
- Must be executed from Linux Mint machine

### view-solaris.sh
View running processes and logs on Solaris backend via SSH.

**Usage:**
```bash
./view-solaris.sh
```

**Shows:**
- Currently running jtales processes
- Game server logs in real-time

### restore-defaults.sh
Restore TW404 to default configuration state.

**Usage:**
```bash
./restore-defaults.sh
```

**Caution:** This may reset game data and configurations. Use with care.

## Prerequisites

- **SSH Access**: Passwordless SSH to Solaris backend (user: `root`, host: `192.168.122.35` or alias `solaris`)
- **Bash**: `/bin/bash` shell
- **Network**: LAN connectivity to Solaris backend
- **Permissions**: Execute permissions on scripts

### SSH Setup (if not already done)

```bash
# Generate SSH key
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""

# Copy to Solaris
ssh-copy-id -i ~/.ssh/id_rsa.pub root@192.168.122.35

# Configure SSH alias (~/.ssh/config)
Host solaris
    HostName 192.168.122.35
    User root
    IdentityFile ~/.ssh/id_rsa
    StrictHostKeyChecking no
```

## Installation

1. Copy scripts to your PATH:
```bash
cp *.sh ~/bin/
chmod +x ~/bin/*.sh
```

Or run directly from this directory:
```bash
./boot-tw404.sh
./multi.sh start
```

## Quick Start

```bash
# Bootstrap everything
./boot-tw404.sh

# Check server status
./multi.sh status

# View Solaris logs
./view-solaris.sh
```

## Troubleshooting

### "ssh: solaris: Name or service not known"
```bash
# SSH alias not configured
# Edit ~/.ssh/config and add solaris Host section
nano ~/.ssh/config

# Or use IP directly
ssh root@192.168.122.35 "ls /tw404"
```

### "Permission denied (publickey)"
```bash
# SSH key not copied to Solaris
ssh-copy-id -i ~/.ssh/id_rsa.pub root@192.168.122.35

# Verify key was copied
ssh root@192.168.122.35 "cat ~/.ssh/authorized_keys | grep $(cat ~/.ssh/id_rsa.pub)"
```

### Scripts don't have execute permission
```bash
chmod +x *.sh
```

## Logging

- **Boot logs**: `/tmp/tw404-boot-errors.log`
- **Server logs** (Solaris): `/tw404/jtales0/logs/server.log`

Monitor in real-time:
```bash
tail -f /tmp/tw404-boot-errors.log
```

## See Also

- **Packet Proxy**: https://github.com/wrharper/ZizzysEpolPacketIntercepter
- **Account & Admin Web**: https://github.com/wrharper/ZizzysTWAccountAndAdmin
- **Original TW404**: Game server project
