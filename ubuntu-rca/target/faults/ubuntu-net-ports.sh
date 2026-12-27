#!/usr/bin/env bash
# Transient port exhaustion: hold a large number of local sockets.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-net-ports
case "${1:-}" in
  inject)
    emit "binding a large block of local sockets"
    setsid python3 -c 'import socket,time; s=[socket.socket() for _ in range(3000)]; [x.bind(("127.0.0.1",0)) for x in s]; time.sleep(180)' >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'range\(3000\)' >/dev/null
    ;;
  cleanup)
    stop_pattern 'range\(3000\)'
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up local socket block"
    ;;
esac
