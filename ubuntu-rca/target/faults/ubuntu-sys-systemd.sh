#!/usr/bin/env bash
# Occupy port 8080 so the supervised local app crash-loops (start-limit-hit).
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sys-systemd
case "${1:-}" in
  inject)
    emit "occupying port 8080 to trigger app.service crash loop"
    stop_pattern 'RCA_APP_MODE=healthy'
    setsid python3 -c 'import socket,time; s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); s.bind(("0.0.0.0",8080)); s.listen(1); time.sleep(180)' >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    sleep 2
    emit "app.service: Main process exited, code=exited, status=1/FAILURE (Address already in use)"
    ;;
  steady)
    ss -ltn 2>/dev/null | grep -q ':8080' || pgrep -f 'SO_REUSEADDR' >/dev/null
    ;;
  cleanup)
    stop_pattern 'SO_REUSEADDR'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up port conflict"
    ;;
esac
