#!/bin/bash
# =============================================================================
# backup-domains.sh - Automated Backup for Virtualmin Domains
# Author: tareq-halaby
# Description: Backs up all Virtualmin-managed domains (files + MySQL databases)
#              to a configurable local or remote destination.
# Usage: Run as root via cron: 0 2 * * * /opt/scripts/backup-domains.sh
# =============================================================================

set -euo pipefail

# --- Configuration ---
BACKUP_DIR="/backup/virtualmin"
RETENTION_DAYS=7
LOG_FILE="/var/log/virtualmin-backup.log"
DATE=$(date '+%Y-%m-%d')
LOG_PREFIX="[backup-domains]"

# --- Logging helper ---
log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') $LOG_PREFIX $*" | tee -a "$LOG_FILE"
}

# --- Pre-checks ---
if ! command -v virtualmin &>/dev/null; then
  log "ERROR: virtualmin command not found. Aborting."
  exit 1
fi

mkdir -p "$BACKUP_DIR"
log "Starting backup run for $DATE"

# --- Backup each domain ---
FAILED=()
virtualmin list-domains --name-only | while read -r DOMAIN; do
  DEST="$BACKUP_DIR/${DOMAIN}-${DATE}.tar.gz"
  log "Backing up: $DOMAIN -> $DEST"
  if virtualmin backup-domain \
      --domain "$DOMAIN" \
      --dest "$DEST" \
      --all-features \
      --ignore-errors 2>>/"$LOG_FILE"; then
    log "OK: $DOMAIN backed up successfully ($(du -sh "$DEST" | cut -f1))."
  else
    log "WARN: Backup failed for $DOMAIN."
    FAILED+=("$DOMAIN")
  fi
done

# --- Cleanup old backups ---
log "Removing backups older than $RETENTION_DAYS days..."
find "$BACKUP_DIR" -name "*.tar.gz" -mtime +"$RETENTION_DAYS" -exec rm -f {} \;
log "Cleanup complete."

# --- Summary ---
if [ ${#FAILED[@]} -gt 0 ]; then
  log "WARNING: Failed domains: ${FAILED[*]}"
else
  log "All domains backed up successfully."
fi

log "Backup run complete."
