#!/usr/bin/env bash
# Message backlog simulation (log stream + Redis list depth).
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sw-mq
BACKLOG=/var/log/rca-mq-backlog.log
case "${1:-}" in
  inject)
    emit "generating orders.events backlog"
    python3 - <<'PY' >"$BACKLOG" 2>&1 &
import time
for i in range(20000):
    print("enqueue orders.events seq=%d" % i, flush=True)
    if i % 4000 == 0:
        time.sleep(0.05)
PY
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    redis-cli -n 1 RPUSH rca:orders.events $(seq 1 500) >/dev/null 2>&1 || true
    ;;
  steady)
    [ -f "$BACKLOG" ] && [ "$(wc -l < "$BACKLOG")" -ge 10000 ]
    ;;
  cleanup)
    stop_pattern 'enqueue orders.events'
    rm -f "$BACKLOG" "$STATE_DIR/$RCA_FAULT_ID.pid"
    redis-cli -n 1 DEL rca:orders.events >/dev/null 2>&1 || true
    emit "cleaned up message backlog"
    ;;
esac
