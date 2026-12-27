#!/usr/bin/env bash
# Shared helpers for Ubuntu RCA fault-injection scripts (executed inside target).
set -u

STATE_DIR=/var/lib/rca-faults
mkdir -p "$STATE_DIR"

emit() {
  # Structured event visible in /var/log/syslog and journalctl-compatible readers.
  printf '%s ubuntu-rca-target %s[rca]: %s\n' \
    "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "${RCA_FAULT_ID:-fault}" "$*" >>/var/log/syslog
}

stop_pattern() {
  pkill -f "$1" 2>/dev/null || true
}

pct_used() {
  df -P "$1" 2>/dev/null | awk 'NR==2 {gsub("%","",$5); print $5}'
}

inode_pct_used() {
  df -Pi "$1" 2>/dev/null | awk 'NR==2 {gsub("%","",$5); print $5}'
}
