#!/usr/bin/env bash
# Sustained direct writes to raise iowait and D-state processes.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-io-iowait
SPIKE=/var/tmp/iowait-spike
case "${1:-}" in
  inject)
    emit "starting sustained direct I/O writes"
    setsid bash -c '
      end=$(( $(date +%s) + 180 ))
      worker() {
        local n="$1"
        local out="/var/tmp/iowait-spike.$n"
        while [ "$(date +%s)" -lt "$end" ]; do
          dd if=/dev/zero of="$out" bs=1M count=128 oflag=direct status=none 2>/dev/null \
            || dd if=/dev/zero of="$out" bs=1M count=128 status=none 2>/dev/null \
            || sleep 0.2
        done
      }
      for n in 0 1 2 3; do worker "$n" & done
      wait
    ' >/var/log/rca-fault.log 2>&1 &
    echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
    ;;
  steady)
    pgrep -f 'dd .*iowait-spike' >/dev/null || exit 1
    if ps -eo stat= 2>/dev/null | grep -q '^D'; then
      exit 0
    fi
    read -r wait1 total1 < <(awk '/^cpu /{w=$6; t=0; for(i=2;i<=NF;i++) t+=$i; print w, t}' /proc/stat)
    sleep 1
    read -r wait2 total2 < <(awk '/^cpu /{w=$6; t=0; for(i=2;i<=NF;i++) t+=$i; print w, t}' /proc/stat)
    awk -v w1="$wait1" -v t1="$total1" -v w2="$wait2" -v t2="$total2" \
      'BEGIN { dt=t2-t1; exit !(dt>0 && (w2-w1)/dt >= 0.10) }'
    ;;
  cleanup)
    stop_pattern 'iowait-spike'
    rm -f "$SPIKE" "$SPIKE".* "$STATE_DIR/$RCA_FAULT_ID.pid"
    emit "cleaned up I/O spike"
    ;;
esac
