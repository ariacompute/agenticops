#!/usr/bin/env bash
# Container cgroup memory limit hit -> OOMKilled (exit 137) and restarts.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sw-container
case "${1:-}" in
  inject)
    emit "pushing container memory to cgroup limit to trigger OOMKilled"
    setsid stress-ng --vm 1 --vm-bytes 1500M --vm-hang 0 --timeout 90s >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'stress-ng --vm' >/dev/null || grep -qi 'Out of memory' /var/log/syslog
    ;;
  cleanup)
    stop_pattern 'stress-ng --vm'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up cgroup memory pressure"
    ;;
esac
