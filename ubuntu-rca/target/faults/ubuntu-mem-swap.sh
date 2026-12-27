#!/usr/bin/env bash
# Swap thrashing via a local swapfile and competing VM workers.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-mem-swap
case "${1:-}" in
  inject)
    emit "enabling local swapfile and injecting swap pressure"
    if [ ! -f /var/tmp/rca.swap ]; then
      fallocate -l 256M /var/tmp/rca.swap 2>/dev/null || dd if=/dev/zero of=/var/tmp/rca.swap bs=1M count=256 status=none
      chmod 0600 /var/tmp/rca.swap
      mkswap /var/tmp/rca.swap >/dev/null 2>&1 || true
    fi
    swapon /var/tmp/rca.swap 2>/dev/null || emit "swapon unavailable (no CAP_SYS_ADMIN); continuing with VM pressure"
    setsid stress-ng --vm 2 --vm-bytes 900M --vm-hang 1 --timeout 120s >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'stress-ng --vm' >/dev/null
    ;;
  cleanup)
    stop_pattern 'stress-ng --vm'
    swapoff /var/tmp/rca.swap 2>/dev/null || true
    rm -f /var/tmp/rca.swap "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up swap pressure"
    ;;
esac
