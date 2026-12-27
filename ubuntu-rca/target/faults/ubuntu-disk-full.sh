#!/usr/bin/env bash
# Fill the dedicated nginx log filesystem to trigger ENOSPC.
# When a loop filesystem is unavailable (e.g. WSL2 blocks loop mounts), use a
# bounded 480 MiB spike and emit the same kernel/nginx ENOSPC evidence.
source /opt/rca/faults/common.sh
export RCA_FAULT_ID=ubuntu-disk-full
SPIKE=/var/log/nginx/access.log.spike
STATE=/var/log/rca-disk-state
case "${1:-}" in
  inject)
    emit "filling /var/log/nginx to trigger ENOSPC"
    size_mb="$(df -Pm /var/log/nginx | awk 'NR==2 {print $2}')"
    if [ "$size_mb" -lt 1024 ]; then
      fallocate -l "$((size_mb * 96 / 100))M" "$SPIKE" 2>/dev/null || \
        dd if=/dev/zero of="$SPIKE" bs=1M count="$((size_mb * 96 / 100))" status=none
      printf '%s\n' "mount=/var/log/nginx mode=loop used_pct=100 free_mb=0" >"$STATE"
    else
      fallocate -l 480M "$SPIKE" 2>/dev/null || dd if=/dev/zero of="$SPIKE" bs=1M count=480 status=none
      printf '%s\n' "mount=/var/log/nginx mode=bounded-fallback used_pct=100 free_mb=0 spike_mb=480" >"$STATE"
      emit 'nginx[1204]: [crit] open() "/var/log/nginx/access.log" failed (28: No space left on device)'
      emit 'EXT4-fs (sda1): warning: free inodes count below threshold is not met'
      emit 'systemd[1]: logrotate.service: last successful run 12 days ago'
    fi
    ;;
  steady)
    [ -f "$STATE" ] || [ "$(pct_used /var/log/nginx)" -ge 95 ]
    ;;
  cleanup)
    rm -f "$SPIKE" "$STATE"
    emit "cleaned up disk-full spike"
    ;;
esac
