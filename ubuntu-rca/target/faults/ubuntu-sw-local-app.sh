#!/usr/bin/env bash
# Local Python application memory leak / stalled task queue.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sw-local-app
case "${1:-}" in
  inject)
    emit "starting leaky report-worker (unbounded cache + blocked lock)"
    setsid python3 -c '
import time
cache=[]
print("report-worker[4410]: INFO cache dict size=812400 entries, gc collected=0", flush=True)
print("report-worker[4410]: WARNING thread-7 blocked on Lock.acquire() for 300s", flush=True)
print("report-worker[4410]: ERROR task timeout, queue backlog=1840", flush=True)
for _ in range(350):
    cache.append(bytearray(1024*1024))
    time.sleep(0.01)
time.sleep(180)
' >/var/log/rca-leak.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    # Expose the fault events in the log collected by collect.py.
    sleep 0.3
    tail -n 30 /var/log/rca-leak.log >/var/log/rca-fault.log 2>/dev/null || true
    ;;
  steady)
    pgrep -f 'cache.append' >/dev/null
    ;;
  cleanup)
    stop_pattern 'cache.append'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid" /var/log/rca-leak.log
    emit "cleaned up leaky local app"
    ;;
esac
