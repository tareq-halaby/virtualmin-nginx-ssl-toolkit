#!/bin/bash
# =============================================================================
# ssl-renew.sh - Automated SSL Certificate Renewal for Virtualmin + Nginx
# Author: tareq-halaby
# Description: Renews Let's Encrypt SSL certificates for all Virtualmin-managed
#              domains and gracefully reloads Nginx on success.
# Usage: Run as root via cron: 0 3 * * * /opt/scripts/ssl-renew.sh >> /var/log/ssl-renew.log 2>&1
# =============================================================================

set -euo pipefail

LOG_PREFIX="[ssl-renew]"
DATE=$(date '+%Y-%m-%d %H:%M:%S')
FAILED_DOMAINS=()

echo "$LOG_PREFIX Starting SSL renewal at $DATE"

# Check dependencies
for cmd in virtualmin nginx; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "$LOG_PREFIX ERROR: '$cmd' not found. Aborting."
    exit 1
  fi
done

# Renew certs for all Virtualmin domains
virtualmin list-domains --name-only | while read -r DOMAIN; do
  echo "$LOG_PREFIX Renewing: $DOMAIN"
  if virtualmin generate-letsencrypt-cert --domain "$DOMAIN" --renew 2>/dev/null; then
    echo "$LOG_PREFIX OK: $DOMAIN renewed successfully."
  else
    echo "$LOG_PREFIX WARN: Failed to renew $DOMAIN (may not have SSL enabled or cert still valid)."
    FAILED_DOMAINS+=("$DOMAIN")
  fi
done

# Test Nginx config and reload
echo "$LOG_PREFIX Testing Nginx configuration..."
if nginx -t 2>/dev/null; then
  systemctl reload nginx
  echo "$LOG_PREFIX Nginx reloaded successfully."
else
  echo "$LOG_PREFIX ERROR: Nginx config test failed! Not reloading."
  exit 1
fi

# Summary
if [ ${#FAILED_DOMAINS[@]} -gt 0 ]; then
  echo "$LOG_PREFIX WARNING: The following domains failed renewal: ${FAILED_DOMAINS[*]}"
else
  echo "$LOG_PREFIX All domains renewed successfully."
fi

echo "$LOG_PREFIX Done at $(date '+%Y-%m-%d %H:%M:%S')"
