#!/usr/bin/env bash
# Memory pressure against the container cgroup limit -> real OOM kill.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-mem-oom
case "${1:-}" in
  inject)
    emit "injecting memory pressure beyond container cgroup limit"
    setsid stress-ng --vm 1 --vm-bytes 1800M --vm-hang 0 --timeout 90s >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'stress-ng --vm' >/dev/null || grep -qi 'Out of memory' /var/log/syslog
    ;;
  cleanup)
    stop_pattern 'stress-ng --vm'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up memory pressure"
    ;;
esac
