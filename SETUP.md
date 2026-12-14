# Setting up FixMyStreet for Irbid (development)

This fork adds an `irbid` cobrand to mySociety's FixMyStreet Platform. Changes
to core code are limited to a few small hooks, listed in
[docs/irbid/FILES.md](docs/irbid/FILES.md), so updates from upstream can be merged
(see [Updating from upstream](#updating-from-upstream)).

There are two ways to run it locally:

* **A. Docker Compose** (recommended on your own machine), using the
  development compose file that ships with FixMyStreet.
* **B. Native install** on Ubuntu 24.04, which is what was used to build and
  test the cobrand in a sandbox where Docker Hub could not be reached.

Both run the same code, the same `script/update` step and the same config.

The site is Arabic first. Language is chosen by subdomain:

| URL | Language |
|---|---|
| http://irbid.localhost:3000 | Arabic (default) |
| http://ar.irbid.localhost:3000 | Arabic |
| http://en.irbid.localhost:3000 | English |

`*.localhost` resolves to your own machine in Chrome and Firefox; no
`/etc/hosts` changes needed.

---

## A. Docker Compose

Requirements: Docker with the Compose plugin, git.

```bash
git clone https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git
cd fixmystreet-irbid
git checkout irbid
```

Use the Irbid configuration. The development compose file mounts the whole
checkout into the containers, so `conf/general.yml` is read from here:

```bash
cp conf/general.yml-irbid conf/general.yml
```

In `conf/general.yml`, change the four database lines to the values the
containers use:

```yaml
FMS_DB_HOST: 'postgres.svc'
FMS_DB_USER: 'postgres'
FMS_DB_PASS: 'password'
MEMCACHED_HOST: 'memcached.svc'
```

and point mail at the bundled MailHog container, so you can read every email
the site sends at http://localhost:8025:

```yaml
SMTP_SMARTHOST: 'email.svc'
SMTP_PORT: '1025'
```

Start everything (the first run takes a long time: it builds the image and
installs about 300 Perl modules):

```bash
docker/compose-dev up
```

Watch the setup step in another terminal if you like:

```bash
docker/compose-dev logs -f setup
```

When `fixmystreet` logs that it is listening on port 3000, open
http://irbid.localhost:3000.

Create a superuser (the admin is at `/admin`):

```bash
docker/compose-dev exec fixmystreet bin/createsuperuser admin@irbid.example 'choose-a-password'
```

Load the Irbid bodies, categories, staff users and sample reports
(see [Seed data](#seed-data)):

```bash
docker/compose-dev exec fixmystreet bin/irbid/seed --commit
```

Stop with `Ctrl-C`, or `docker/compose-dev down`. Data is kept in Docker
volumes; `docker/compose-dev down -v` deletes it.

---

## B. Native install (Ubuntu 24.04)

These are the exact commands used in the build sandbox.

### 1. System packages

```bash
sudo apt-get update
sudo apt-get install -y make g++ jhead liblocale-gettext-perl libpng-dev \
  memcached perlmagick libmath-bigint-gmp-perl gettext postgresql \
  postgresql-server-dev-all gnuplot libexpat1-dev libssl-dev zlib1g-dev \
  libxml2-dev libreadline-dev locales
sudo locale-gen en_GB.UTF-8 ar_JO.UTF-8
# Only needed to run core's own test suite, which tests other cobrands' languages:
sudo locale-gen cy_GB.UTF-8 sv_SE.UTF-8 nb_NO.UTF-8 de_CH.UTF-8
```

(`conf/packages.generic` also lists `ttf-bitstream-vera`, which no longer
exists on Ubuntu 24.04; it is only used for admin graphs and can be skipped.)

### 2. Code and submodule

```bash
git clone https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git
cd fixmystreet-irbid
git checkout irbid
```

The `commonlib` submodule points at `git://git.mysociety.org`. If your
network blocks the git protocol, use mySociety's GitHub mirror instead
(this only changes your local config, not `.gitmodules`):

```bash
git config submodule.commonlib.url https://github.com/mysociety/commonlib.git
git submodule update --init commonlib
```

### 3. Database and memcached

```bash
sudo service postgresql start
sudo service memcached start
sudo -u postgres psql -c "CREATE USER fms WITH PASSWORD 'fms' CREATEDB;"
sudo -u postgres createdb -O fms -E UTF8 -T template0 --locale=en_GB.UTF-8 fixmystreet
```

### 4. Configuration

```bash
cp conf/general.yml-irbid conf/general.yml
```

### 5. Perl modules, schema, CSS and translations

`script/update` runs all four steps (`bin/install_perl_modules`,
`bin/update-schema --commit`, `bin/make_css`, `commonlib/bin/gettext-makemo`):

```bash
script/update
```

Then build the Irbid Arabic translations (needs `gettext` and `python3`):

```bash
bin/irbid/make-po
```

The Perl modules are pinned in `cpanfile.snapshot`; some of those versions
are only on `cpan.metacpan.org` and `backpan.perl.org`, so both hosts must
be reachable.

### 6. Users and data

Photos are stored in `../upload` and geocoder results cached in `../cache`
(both next to the checkout, see `PHOTO_STORAGE_OPTIONS` and `GEO_CACHE`):

```bash
mkdir -p ../upload ../cache
bin/createsuperuser admin@irbid.example 'choose-a-password'
bin/irbid/seed --commit
bin/update-all-reports
```

### 7. Run

```bash
script/server
```

Then open http://irbid.localhost:3000.

`script/server` turns on Plack's debug panel, which covers part of the page
on a phone-sized window. To check the mobile layout, run without it:

```bash
FIXMYSTREET_APP_DEBUG=0 script/server
```

On a development site a red "Staging site" ribbon is shown; set
`hide_staging_banner: 1` under `STAGING_FLAGS` in `conf/general.yml` to hide
it. While `STAGING_SITE` is 1, reports are emailed to the reporter instead of
the body, so nothing reaches the municipality by accident.

---

## Default FixMyStreet test data

To see the stock FixMyStreet site with mySociety's own test body and reports
(useful for comparing behaviour with the Irbid cobrand), temporarily set
`ALLOWED_COBRANDS: [ 'fixmystreet' ]` and run:

```bash
bin/fixmystreet.com/fixture --area-id 161 --name 'Test Council' --coords 32.556,35.850 --commit
```

Area 161 is the Fake MapIt's single "Everywhere" area.

---

## Seed data

`bin/irbid/seed` creates the pilot setup. Run it without `--commit` to see
what it would do:

* the four bodies, with Arabic and English names
* the three pilot categories, sent by email, with their time limits
* demo staff users (coordinator, supervisor)
* about 20 sample reports in different states inside the pilot polygon

Re-running it is safe: it updates what is already there.

---

## Useful commands

| What | Command |
|---|---|
| Rebuild CSS after editing `web/cobrands/irbid/*.scss` | `bin/make_css irbid` |
| Rebuild CSS on every save | `bin/make_css --watch irbid` |
| Rebuild Arabic translations after editing `locale/irbid/*.py` | `bin/irbid/make-po` |
| Send queued reports by email | `bin/send-reports` |
| Workflow job, dry run: which reports are overdue, who gets asked "is it fixed?", what would close | `bin/irbid/workflow --verbose` |
| Workflow job, for real (hourly from cron; `--nomail` prints the emails instead) | `bin/irbid/workflow --commit` |
| Run the cobrand's tests | `script/test t/cobrand/irbid.t` |

---

## Scheduled jobs

`conf/crontab-irbid` lists the jobs a server needs: sending reports and
alerts, and the hourly workflow job (overdue and escalation emails to staff,
the "is it fixed?" questionnaire as soon as a report is marked fixed, and
closing reports left fixed for 14 days). In development, run them by hand
when you want to see their emails.

---

## Updating from upstream

```bash
git remote add upstream https://github.com/mysociety/fixmystreet.git
git fetch upstream
git merge upstream/master
script/update
```

Irbid's changes live in files of their own (listed in `docs/irbid/FILES.md`),
so merges should not conflict.
