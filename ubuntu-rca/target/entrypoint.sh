#!/usr/bin/env bash
# Entrypoint for the isolated Ubuntu 22.04 RCA fault-injection target.
# Starts the local services needed by the scenarios, then stays alive so
# simulate.sh can docker exec inject/cleanup/steady scripts.
set -u

log() { printf '%s %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ') entrypoint: $*" | tee -a /var/log/rca-entrypoint.log; }

mkdir -p /var/log/rca /var/cache/batch /run/postgresql
chmod 0777 /var/log/rca /var/log/rca-app.log 2>/dev/null || true
touch /var/log/rca-app.log
chmod 0666 /var/log/rca-app.log

# Optional loop filesystems: require CAP_SYS_ADMIN, otherwise keep plain dirs.
if mount -o loop /opt/rca/inode.img /var/cache/batch 2>/dev/null; then
  log "mounted /opt/rca/inode.img at /var/cache/batch (512 inodes)"
else
  log "loop mount unavailable; using plain /var/cache/batch"
fi
if mount -o loop /opt/rca/disk.img /var/log/nginx 2>/dev/null; then
  log "mounted /opt/rca/disk.img at /var/log/nginx (512 MiB)"
else
  log "loop mount unavailable; using plain /var/log/nginx"
fi

rsyslogd 2>/dev/null || log "rsyslogd could not start (optional)"
redis-server --daemonize yes --save "" --appendonly no 2>/dev/null || log "redis could not start (optional)"
pg_ctlcluster 14 main start 2>/dev/null || log "postgresql could not start (optional)"
nginx 2>/dev/null || log "nginx could not start (optional)"

# Local app supervisor: restarts a crashlooping app up to 5 times so systemd-like
# failure events are observable in /var/log/rca-app.log and /var/log/syslog.
(
  attempts=0
  while :; do
    python3 /opt/rca/app.py >>/var/log/rca-app.log 2>&1
    attempts=$((attempts + 1))
    printf '%s ubuntu-rca-target supervisor[1]: app.service: Main process exited, code=exited, status=1/FAILURE (attempt %s)\n' \
      "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$attempts" >>/var/log/syslog
    if [ "$attempts" -ge 5 ]; then
      printf '%s ubuntu-rca-target supervisor[1]: app.service: Failed with result start-limit-hit\n' \
        "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" >>/var/log/syslog
      break
    fi
    sleep 1
  done
) &

log "ready (cmd=${*:-supervise})"
exec sleep infinity
