# Running the Irbid pilot on a server

This guide puts the site on one Linux server (a VPS) with HTTPS, email,
scheduled jobs and daily backups, using Docker Compose. Everything it needs
is in `docker/irbid/`.

| Container | What it does |
|---|---|
| `caddy` | HTTPS for the domain and its `ar.` and `en.` subdomains (certificates from Let's Encrypt, renewed automatically); serves CSS, JavaScript, images and approved photos directly |
| `app` | The website (FixMyStreet on Starman, port 3000 inside Docker). Creates or upgrades the database tables each time it starts |
| `cron` | Scheduled jobs (`docker/irbid/crontab`): sends reports and alerts every few minutes, the hourly workflow job (overdue and escalation emails, "is it fixed?", closing), and the nightly backup |
| `postgres` | The database (PostgreSQL 16) |
| `memcached` | Cache |

Data lives in Docker volumes (`pgdata` for the database, `data` for photos)
and backups in a folder on the server (`/srv/irbid/backups` by default).

---

## 1. The server

* Ubuntu 24.04 LTS (any Linux that runs Docker will do), 2 CPU cores, 4 GB
  memory, 40 GB disk. A VPS in or near Jordan keeps the site fast for
  residents on mobile data.
* Open ports 22 (SSH), 80 and 443 (HTTP and HTTPS) in the provider's
  firewall. Port 80 is needed for Let's Encrypt.
* Install Docker with its Compose plugin and git:

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo apt-get install -y git
```

## 2. DNS

Create three `A` records pointing at the server's IP address, for example:

| Name | Points to |
|---|---|
| `irbid.example.jo` | server IP |
| `ar.irbid.example.jo` | server IP |
| `en.irbid.example.jo` | server IP |

The bare domain and `ar.` show Arabic; `en.` shows English.

## 3. Get the code

```bash
sudo mkdir -p /srv/irbid && sudo chown $USER /srv/irbid
cd /srv/irbid
git clone https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git code
cd code
git checkout irbid
git config submodule.commonlib.url https://github.com/mysociety/commonlib.git
git submodule update --init commonlib
```

## 4. Settings

All settings are in one file that git ignores:

```bash
cp docker/irbid/.env.example docker/irbid/.env
chmod 600 docker/irbid/.env
nano docker/irbid/.env
```

Fill in the domain, the email addresses, your email provider's SMTP server
and login, a database password (`openssl rand -hex 24` makes one) and the
first administrator's email and password. Leave `STAGING_SITE=1` until
go-live (see [GO-LIVE.md](GO-LIVE.md)): while it is 1, the site shows a
"test site" banner, and the email that would go to a department about a
report goes to the person who made the report instead. Test with your own
addresses.

Each time a container starts, `docker/irbid/render-config` writes the
app's `conf/general.yml` from `docker/irbid/general.yml.template` and these
values. To change a setting, edit `.env` and run
`docker compose -f docker/irbid/compose.yml up -d`.

**Email.** Use an SMTP service that lets you send from your domain (the
municipality's own mail server, or a provider such as Amazon SES, Mailgun or
Brevo). Ask your DNS administrator to add the provider's SPF and DKIM records
for `EMAIL_DOMAIN`, or messages will go to spam.

## 5. Start

```bash
docker compose -f docker/irbid/compose.yml up -d --build
```

The first build takes 20 to 40 minutes (it compiles the Perl modules); later
builds reuse that step. Then:

```bash
docker compose -f docker/irbid/compose.yml ps          # all "running", app "healthy"
docker compose -f docker/irbid/compose.yml logs -f app # watch it start; Ctrl-C to stop watching
```

To save typing, add an alias to `~/.bashrc`:

```bash
alias irbid='docker compose -f /srv/irbid/code/docker/irbid/compose.yml'
```

The rest of this guide uses `irbid` for that command.

## 6. Bodies, categories and states

Create the four bodies, the three categories (in Arabic and English, with
their time limits) and the report states, without demo users or sample
reports:

```bash
irbid run --rm app bin/irbid/seed --commit --production
```

Then log in at `https://<domain>/auth` as the administrator from `.env` and:

1. **Admin → Bodies → each body → each category**: set the real email
   address that receives that category's reports. The seed uses placeholder
   addresses ending in `irbid.example`.
2. **Admin → Users → Add user**: add the coordinator(s) and supervisor(s),
   with "Body" set to Greater Irbid Municipality and the role Coordinator or
   Supervisor. They set their own password from the login page ("forgot
   password" sends a link).
3. Remove `SUPERUSER_PASSWORD` from `.env` once you have changed the
   administrator's password (otherwise it is reset at each start).

The pilot area is `web/cobrands/irbid/pilot_area.geojson`. To change it, replace that
file (a GeoJSON polygon, longitude/latitude), commit it, and rebuild
(section 9).

### Switching a body to Open311 later

Reports go by email now. When a body has an Open311 (GeoReport v2) service,
switch it over in the admin pages; no code change or rebuild is needed:

1. **Admin → Bodies → the body**: set **Send Method** to `Open311`, and fill
   in **Endpoint** (the service's base address, ending in `/`), **Open311
   Jurisdiction** (if the service uses one) and **Open311 API Key**. Save.
2. **Each category of that body**: replace the email address in
   **Destination** with the `service_code` the body's system uses for that
   category.
3. To have the body's own status changes come back to the site, fill in
   **User ID to attribute fetched comments to** (a staff account of that
   body), and tick **Use Open311 update-sending extension** if the body's
   system also accepts updates from the site. The scheduler already runs `bin/fetch-comments` and
   `bin/send-comments` every 15 minutes.
4. Send one test report and check it on **Admin → Reports**: the report shows
   the body's own reference once it has been accepted. If sending fails, the
   error is shown there and the report is tried again later.

To send only some categories by Open311, leave the body on email, tick **Send
method or endpoints can be devolved to contacts**, and give those categories a
service code in **Destination** and their own send method.

## 7. Backups

Every night at 02:15 the `cron` container writes, to `BACKUP_DIR` on the
server:

* `db-<date>.dump`: the whole database (`pg_dump` custom format);
* `photos-<date>.tar.gz`: all uploaded photos.

Files older than `BACKUP_KEEP_DAYS` (14) are deleted. Run one now and check:

```bash
irbid exec cron docker/irbid/backup.sh
ls -lh /srv/irbid/backups
```

**Copy backups off the server.** A backup on the same disk does not survive
losing the server. Copy the folder daily to another machine or to cloud
storage, for example with `rsync` from another server or with
[rclone](https://rclone.org) to S3-compatible storage, from root's crontab
(`sudo crontab -e`; the backup files are readable by root only, because they
hold residents' personal data):

```cron
45 2 * * * rclone sync /srv/irbid/backups remote:irbid-backups
```

**Restore** (test this once before go-live, on a spare server if you can):

```bash
irbid stop app cron
irbid run --rm --entrypoint docker/irbid/restore.sh app \
    /backups/db-2026-12-01-0215.dump /backups/photos-2026-12-01-0215.tar.gz
irbid up -d
```

## 8. Day to day

| Task | Command |
|---|---|
| See what is running | `irbid ps` |
| Logs (website, jobs, HTTPS) | `irbid logs -f app`, `irbid logs -f cron`, `irbid logs -f caddy` |
| What the workflow job would do now | `irbid exec -u fms cron bin/irbid/workflow --verbose` |
| Restart everything | `irbid restart` |
| A shell inside the app | `irbid exec app bash` |
| Database console | `irbid exec postgres psql -U fms fixmystreet` |

Disk space: `docker system df` and `du -sh /srv/irbid/backups`. Photos are
the part that grows.

## 9. Updating the site

```bash
cd /srv/irbid/code
git pull
git submodule update
irbid up -d --build
```

Database changes are applied automatically when `app` starts. Take a backup
first (section 7) when the update is large, for example after merging a new
mySociety release (see "Updating from upstream" in [SETUP.md](../../SETUP.md)).

## 10. Changing the database password

```bash
irbid exec postgres psql -U fms fixmystreet -c "ALTER USER fms PASSWORD 'new-password'"
# put the same password in DB_PASSWORD in docker/irbid/.env, then:
irbid up -d
```

## Troubleshooting

* **No HTTPS certificate**: `irbid logs caddy`. Usually DNS does not point
  at the server yet, or port 80 is closed.
* **No emails**: `irbid logs cron` shows each sending job. Check the SMTP
  settings; with `STAGING_SITE=1` a report's email to the department goes to
  its reporter instead.
* **"Internal server error"**: `irbid logs app` shows the error.
* **Photos missing after a restore**: they are re-created from the uploads
  on first view; check that the photos archive was restored.
