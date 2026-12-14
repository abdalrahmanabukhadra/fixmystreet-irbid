#!/bin/bash
# Container start-up for the Irbid pilot (see docker/irbid/compose.yml).
#
#   web      the website (Starman on port 3000); first prepares the database
#   cron     scheduled jobs and backups (docker/irbid/crontab)
#   <other>  any command, run as the fms user, e.g.
#            docker compose run --rm app bin/irbid/seed --commit --no-reports
set -e
cd /var/www/fixmystreet

# Configuration from docker/irbid/.env
docker/irbid/render-config docker/irbid/general.yml.template conf/general.yml
chown fms:fms conf/general.yml
chmod 0640 conf/general.yml

mkdir -p /var/www/data/upload /var/www/data/cache
chown fms:fms /var/www/data /var/www/data/upload /var/www/data/cache

as_fms() { setpriv --reuid=fms --regid=fms --init-groups -- env HOME=/home/fms "$@"; }

wait_for_db() {
    for i in $(seq 1 60); do
        PGPASSWORD="$DB_PASSWORD" psql -h postgres -U fms -d fixmystreet -c 'select 1' >/dev/null 2>&1 && return 0
        sleep 2
    done
    echo "The database did not become ready" >&2
    exit 1
}

case "$1" in
web)
    wait_for_db
    # Static files are served by Caddy from the shared "web" volume: refresh
    # it from this image (keeping the photo cache).
    rsync -a --delete --exclude /photo/ /opt/fms-web/ web/
    mkdir -p web/photo && chown fms:fms web/photo
    # Create or upgrade the database schema
    as_fms bin/update-schema --commit
    if [ -n "$SUPERUSER_EMAIL" ] && [ -n "$SUPERUSER_PASSWORD" ]; then
        as_fms bin/createsuperuser "$SUPERUSER_EMAIL" "$SUPERUSER_PASSWORD" >/dev/null
    fi
    exec setpriv --reuid=fms --regid=fms --init-groups -- env HOME=/home/fms \
        bin/cron-wrapper perl local/bin/plackup -s Starman --listen :3000 --workers "${WEB_WORKERS:-4}" \
        --max-requests 1000 -E production app.psgi
    ;;
cron)
    wait_for_db
    # Jobs read their settings from files, but backups need these too.
    printf 'DB_PASSWORD=%q\nBACKUP_KEEP_DAYS=%q\n' "$DB_PASSWORD" "${BACKUP_KEEP_DAYS:-14}" > /etc/irbid-backup.env
    chmod 0600 /etc/irbid-backup.env
    cp docker/irbid/crontab /etc/cron.d/irbid
    chmod 0644 /etc/cron.d/irbid
    mkdir -p /var/log/irbid
    touch /var/log/irbid/cron.log
    chown fms:fms /var/log/irbid/cron.log
    cron
    echo "cron started; job output follows"
    exec tail -n 0 -F /var/log/irbid/cron.log
    ;;
*)
    exec setpriv --reuid=fms --regid=fms --init-groups -- env HOME=/home/fms "$@"
    ;;
esac
