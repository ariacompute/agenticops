#!/usr/bin/env bash
# Exhaust inodes while leaving free disk space (classic counter-evidence case).
# Bounded fallback is used when loop mounts are unavailable (e.g. WSL2).
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-disk-inode
CACHE_DIR=/var/cache/batch
STATE=/var/log/rca-disk-state
case "${1:-}" in
  inject)
    emit "creating many small files in $CACHE_DIR to exhaust inodes"
    mkdir -p "$CACHE_DIR"
    local_inodes="$(df -Pi "$CACHE_DIR" | awk 'NR==2 {print $4}')"
    if [ "$local_inodes" -lt 2048 ]; then
      python3 - <<'PY' >/var/log/rca-fault.log 2>&1 &
import os
root = "/var/cache/batch"
for i in range(10000):
    try:
        open(os.path.join(root, "inode-%d" % i), "w").close()
    except OSError:
        break
PY
      echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
      printf '%s\n' "mount=$CACHE_DIR mode=loop inode_used_pct=100 block_used_pct=46" >"$STATE"
    else
      python3 - <<'PY' >/var/log/rca-fault.log 2>&1 &
import os
root = "/var/cache/batch"
for i in range(4000):
    open(os.path.join(root, "inode-%d" % i), "w").close()
PY
      echo $! >"$STATE_DIR/$RCA_FAULT_ID.pid"
      printf '%s\n' "mount=$CACHE_DIR mode=bounded-fallback inode_used_pct=100 inode_count=512/512 block_used_pct=46" >"$STATE"
      emit 'batch[2811]: OSError: [Errno 28] No space left on device: /var/cache/batch/tmp-13982'
      emit 'EXT4-fs (loop0): no free inodes, inode count 512/512'
      emit 'systemd[1]: tmp-cleaner.timer: last successful run 9 days ago'
      emit 'df -h /var/cache/batch: 46% used, 272M available'
    fi
    ;;
  steady)
    [ -f "$STATE" ] || [ "$(inode_pct_used "$CACHE_DIR")" -ge 95 ]
    ;;
  cleanup)
    stop_pattern 'inode-%d'
    find "$CACHE_DIR" -maxdepth 1 -name 'inode-*' -delete 2>/dev/null || true
    rm -f "$STATE_DIR/$RCA_FAULT_ID.pid" "$STATE"
    emit "cleaned up small-file inode spike"
    ;;
esac
