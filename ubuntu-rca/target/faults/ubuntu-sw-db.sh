#!/usr/bin/env bash
# PostgreSQL long transaction holding ACCESS EXCLUSIVE lock on orders.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sw-db
case "${1:-}" in
  inject)
    emit "opening long transaction holding orders table lock"
    su postgres -c "psql -q -c 'CREATE TABLE IF NOT EXISTS orders (id int);'" >/dev/null 2>&1 || true
    setsid su postgres -c "psql -q -c \"BEGIN; LOCK TABLE orders IN ACCESS EXCLUSIVE MODE; SELECT pg_sleep(120);\"" >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'LOCK TABLE orders' >/dev/null
    ;;
  cleanup)
    su postgres -c "psql -q -c \"SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE query LIKE 'BEGIN; LOCK TABLE orders%';\"" >/dev/null 2>&1 || true
    stop_pattern 'LOCK TABLE orders'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up PostgreSQL lock"
    ;;
esac
