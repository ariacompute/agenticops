#!/usr/bin/env bash
# Silent upstream on port 8080 -> nginx upstream timeout / 502.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-sw-web
case "${1:-}" in
  inject)
    emit "starting silent upstream on 8080 to trigger nginx 502"
    stop_pattern 'RCA_APP_MODE=healthy'
    setsid python3 -c 'import socket,time; s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); s.bind(("0.0.0.0",8080)); s.listen(16); time.sleep(180)' >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    curl -s -m 7 http://127.0.0.1/ >/dev/null 2>&1 || emit "nginx upstream timed out (502)"
    ;;
  steady)
    ss -ltn 2>/dev/null | grep -q ':8080' || pgrep -f 'listen\(16\)' >/dev/null
    ;;
  cleanup)
    stop_pattern 'listen\(16\)'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up silent upstream"
    ;;
esac
