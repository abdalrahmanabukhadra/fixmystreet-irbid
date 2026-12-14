#!/bin/bash
# Daily backup: the database (pg_dump custom format) and the uploaded
# photos, into /backups (a folder on the server, see compose.yml).
# Keeps BACKUP_KEEP_DAYS days (default 14). Copy /backups off the server too:
# see docs/irbid/DEPLOY.md, "Backups".
set -euo pipefail
# Backups hold personal data: readable by their owner only.
umask 077
[ -f /etc/irbid-backup.env ] && source /etc/irbid-backup.env
KEEP=${BACKUP_KEEP_DAYS:-14}
STAMP=$(date +%Y-%m-%d-%H%M)
DEST=/backups
mkdir -p "$DEST"

PGPASSWORD="$DB_PASSWORD" pg_dump -h postgres -U fms -Fc fixmystreet > "$DEST/db-$STAMP.dump.part"
mv "$DEST/db-$STAMP.dump.part" "$DEST/db-$STAMP.dump"
tar -C /var/www/data -czf "$DEST/photos-$STAMP.tar.gz.part" upload
mv "$DEST/photos-$STAMP.tar.gz.part" "$DEST/photos-$STAMP.tar.gz"

find "$DEST" -maxdepth 1 \( -name 'db-*.dump' -o -name 'photos-*.tar.gz' \) -mtime +"$KEEP" -delete
echo "Backup $STAMP done: $(du -sh "$DEST" | cut -f1) in $DEST"
