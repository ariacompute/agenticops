#!/usr/bin/env bash
# Network socket stress producing ksoftirqd / NET_RX pressure.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-cpu-softirq
case "${1:-}" in
  inject)
    emit "injecting socket stress to raise softirq activity"
    setsid stress-ng --sock 4 --sock-ops 200000 --timeout 120s >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'stress-ng --sock' >/dev/null
    ;;
  cleanup)
    stop_pattern 'stress-ng --sock'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up socket stress"
    ;;
esac
