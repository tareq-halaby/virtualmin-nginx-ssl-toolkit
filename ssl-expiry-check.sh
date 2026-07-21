#!/bin/bash
# =============================================================================
# ssl-expiry-check.sh - SSL Certificate Expiry Checker for Virtualmin
# Author: tareq-halaby
# Description: Checks SSL certificate expiry dates for all Virtualmin-managed
#              domains and sends alerts for certificates expiring soon.
# Usage: Run as root via cron: 0 8 * * * /opt/scripts/ssl-expiry-check.sh
# =============================================================================

set -euo pipefail

# --- Configuration ---
WARN_DAYS=14          # Alert if cert expires within this many days
CRITICAL_DAYS=3       # Critical alert threshold
PORT=443
LOG_PREFIX="[ssl-expiry]"

# --- Colors for terminal output ---
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $LOG_PREFIX $*"; }

# --- Check dependencies ---
for cmd in virtualmin openssl; do
  if ! command -v "$cmd" &>/dev/null; then
    log "ERROR: '$cmd' not found. Aborting."
    exit 1
  fi
done

log "Starting SSL expiry check (warn at ${WARN_DAYS}d, critical at ${CRITICAL_DAYS}d)"
echo ""

# --- Check each domain ---
OK=0; WARN=0; CRITICAL=0; FAILED=0

virtualmin list-domains --name-only | while read -r DOMAIN; do
  # Get certificate expiry date
  EXPIRY=$(echo | timeout 5 openssl s_client \
    -servername "$DOMAIN" \
    -connect "${DOMAIN}:${PORT}" 2>/dev/null \
    | openssl x509 -noout -enddate 2>/dev/null \
    | cut -d= -f2 || echo "")

  if [ -z "$EXPIRY" ]; then
    printf "${RED}[FAILED]${NC}  %-40s Could not retrieve certificate\n" "$DOMAIN"
    ((FAILED++))
    continue
  fi

  EXP_EPOCH=$(date -d "$EXPIRY" +%s 2>/dev/null || echo 0)
  NOW_EPOCH=$(date +%s)
  DAYS_LEFT=$(( (EXP_EPOCH - NOW_EPOCH) / 86400 ))

  if [ "$DAYS_LEFT" -le "$CRITICAL_DAYS" ]; then
    printf "${RED}[CRITICAL]${NC} %-40s Expires in %d days (%s)\n" "$DOMAIN" "$DAYS_LEFT" "$EXPIRY"
    ((CRITICAL++))
  elif [ "$DAYS_LEFT" -le "$WARN_DAYS" ]; then
    printf "${YELLOW}[WARNING]${NC}  %-40s Expires in %d days (%s)\n" "$DOMAIN" "$DAYS_LEFT" "$EXPIRY"
    ((WARN++))
  else
    printf "${GREEN}[OK]${NC}       %-40s Expires in %d days (%s)\n" "$DOMAIN" "$DAYS_LEFT" "$EXPIRY"
    ((OK++))
  fi
done

# --- Summary ---
echo ""
log "Summary: OK=$OK | WARN=$WARN | CRITICAL=$CRITICAL | FAILED=$FAILED"

# Exit with non-zero if any critical
[ "$CRITICAL" -gt 0 ] && exit 2
[ "$WARN" -gt 0 ] && exit 1
exit 0
