#!/usr/bin/env bash
# High load average / runaway CPU-bound process.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-cpu-load
case "${1:-}" in
  inject)
    emit "injecting runaway CPU load with stress-ng"
    setsid stress-ng --cpu 2 --cpu-load 100 --timeout 180s >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'stress-ng --cpu' >/dev/null
    ;;
  cleanup)
    stop_pattern 'stress-ng --cpu'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up CPU load"
    ;;
esac
