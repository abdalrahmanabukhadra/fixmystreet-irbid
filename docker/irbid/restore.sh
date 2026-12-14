#!/bin/bash
# Restore a backup made by backup.sh. Run with the website stopped:
#
#   docker compose stop app cron
#   docker compose run --rm --entrypoint docker/irbid/restore.sh app \
#       /backups/db-2026-12-01-0215.dump /backups/photos-2026-12-01-0215.tar.gz
#   docker compose up -d
#
# The database is replaced; photos are unpacked over the current ones.
set -euo pipefail
DB_DUMP=${1:?usage: restore.sh DB_DUMP [PHOTOS_TAR]}
PHOTOS=${2:-}
export PGPASSWORD="$DB_PASSWORD"
echo "Restoring the database from $DB_DUMP"
pg_restore -h postgres -U fms -d fixmystreet --clean --if-exists --no-owner "$DB_DUMP"
if [ -n "$PHOTOS" ]; then
    echo "Restoring photos from $PHOTOS"
    tar -C /var/www/data -xzf "$PHOTOS"
    chown -R fms:fms /var/www/data/upload
fi
rm -rf /var/www/fixmystreet/web/photo/* 2>/dev/null || true
echo "Done. Start the site again with: docker compose up -d"
