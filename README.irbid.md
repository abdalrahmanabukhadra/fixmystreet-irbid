# FixMyStreet for Irbid

[العربية](README.irbid.ar.md)

A street-problem reporting site for a pilot neighbourhood of Greater Irbid
Municipality (GIM), Jordan. Residents report potholes, blocked rainwater
drains and piles of waste on a map, from their phone, in Arabic or English.
The municipality's staff follow each report up, pass it to another body when
it isn't theirs, and publish what happened.

It is built on [FixMyStreet Platform](https://github.com/mysociety/fixmystreet)
by mySociety, as a *cobrand* (a customisation layer), so improvements from
upstream can still be merged. It is free software under the
[GNU Affero GPL v3](LICENSE.txt).

![Report pages in Arabic and English](docs/irbid/screenshots/m3-pages-ar-en.png)

## What it does

**For residents**

* Arabic first, right to left; English at `en.` on the same domain.
  Built for phones: small pages, large tap targets.
* Start from a photo: take a picture on the phone and the report opens at
  the photo's location (or the phone's, for a photo just taken).
* Quick reporting, no typing and no account: pick the type (pothole, waste,
  drains), tap two or three answers, add a photo, press Send. The title and
  description are made from the answers. Signing in is optional, for people
  who want updates and a list of their reports. Reports without an account
  go on the map at once; their photos wait for staff approval. The person
  who sent a report sees its photo straight away on their own phone; others
  see a note that a photo is waiting, and the photo once approved.
* Pins outside Irbid Qasabah District are refused with an explanation.
* Three types of problem: potholes and road damage, rainwater drains, and
  waste piles or missed collection.
* Email updates when the report changes, also without an account: an
  optional email box on the last step (confirmed by a link, not shown on the
  site); an "is it fixed?" email after it is
  marked fixed, with the option to reopen it.
* Works with a weak signal: with no connection the site shows a page to
  start the report (type, location, photo) and keep it on the phone; it
  offers to finish and send it once back online. Pressing Send with no
  connection keeps the form and sends it when the signal returns.
* Emergency mode: during floods, storms or snow a supervisor switches it
  on in the admin (Emergency mode) with a short message. Every page then
  shows the message and 911, five emergency types come first when
  reporting (photo optional), and `/emergency` is a very light page for a
  weak signal. Switched off, residents do not see those types.
* No duplicates: after picking the type, open reports of the same type
  within 50 metres of the pin are shown, with «أؤيد البلاغ – المشكلة قائمة»
  ("I support this report, the problem is still there"). It adds one to that
  report's supporters instead of opening a new one. It works without an
  account (once per browser), and also on every report's page.
* Official report: on the map of all reports, «تصدير التقرير (PDF)» or
  «(Excel)» gathers the unresolved reports in the area shown on the map
  (and the chosen categories) into a dated A4 report with a reference number,
  a summary by category, the list, approved photos and a space to sign on
  receipt, to hand to the municipality, a local council or the education
  directorate. Anyone can make one; it holds no names or contact details.
* Sign in with email; adding a phone number is optional.

**For municipality staff**

* Roles: Coordinator and Supervisor, with an Arabic staff guide
  ([docs/irbid/staff-guide-ar.md](docs/irbid/staff-guide-ar.md)).
* Clear states: New, Under review, Assigned, Fixed, Closed and four kinds of
  rejection. Marking a report fixed needs an "after" photo; rejecting it
  needs a reason for the resident.
* Photos are held until a member of staff approves them, and faces or
  number plates can be covered first.
* Reports can be passed to Yarmouk Water Company, the Public Works directorate
  or Irbid Joint Services Council, who receive them by email.
* Phone and walk-in reports entered on a resident's behalf, recorded by channel.
* A time limit in hours for each category; overdue reports are emailed to
  Coordinators, and reports at one and a half times the limit to Supervisors.
  Fixed reports close by themselves after 14 days.
* A performance page with CSV export and a printable Arabic A4 summary.

![Photo review and "I see it too"](docs/irbid/screenshots/m4-seeit-photoreview.png)

## How it is set up

| Area | How |
|---|---|
| Pilot area | `web/cobrands/irbid/pilot_area.geojson` (Irbid Qasabah District from OpenStreetMap, ODbL; to be confirmed by the municipality) |
| Bodies, categories, states | Created by `bin/irbid/seed`; edited afterwards in the admin |
| Sending | Email to each category's address; Open311 can be switched on per body later |
| Maps | OpenStreetMap tiles, Nominatim address search |
| Translation | `locale/irbid/*.py`, built by `bin/irbid/make-po` |

The code added for Irbid, and the few small changes to core code, are listed
in [docs/irbid/FILES.md](docs/irbid/FILES.md).

## Documentation

| Document | For |
|---|---|
| [SETUP.md](SETUP.md) | Developers: running it on your own machine, tests, updating from upstream |
| [docs/irbid/DEPLOY.md](docs/irbid/DEPLOY.md) | Running it on a server with HTTPS, email and backups (Docker Compose) |
| [docs/irbid/GO-LIVE.md](docs/irbid/GO-LIVE.md) | The checklist before the site is announced |
| [docs/irbid/staff-guide-ar.md](docs/irbid/staff-guide-ar.md) | Municipality staff (Arabic) |
| [docs/irbid/FILES.md](docs/irbid/FILES.md) | What was added and changed, file by file |
| [docs/irbid/REBUILD.md](docs/irbid/REBUILD.md) | Rebuilding the system from scratch with other software |

## See it on your own computer

**On Windows, the easy way:** install
[Docker Desktop](https://www.docker.com/products/docker-desktop/) and
[Git](https://git-scm.com/download/win), open PowerShell (not as
Administrator) and paste this one line:

```powershell
irm https://raw.githubusercontent.com/abdalrahmanabukhadra/fixmystreet-irbid/irbid/docker/irbid/preview-windows.ps1 | iex
```

It downloads the code, builds and starts the site, adds the demo staff and
sample reports, and opens the site and the email inbox in your browser.

**By hand (any system):** you need Docker and git. Nothing else on the
computer should be using ports 80 and 443. In a terminal:

```bash
git clone https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git
cd fixmystreet-irbid
git checkout irbid
git config submodule.commonlib.url https://github.com/mysociety/commonlib.git
git -c core.autocrlf=false submodule update --init commonlib
cp docker/irbid/preview.env docker/irbid/.env
docker compose -f docker/irbid/compose.yml -f docker/irbid/compose.preview.yml up -d --build
```

The first start takes 15 to 40 minutes (it builds the image). Then add the
demo staff and 20 sample reports:

```bash
docker compose -f docker/irbid/compose.yml -f docker/irbid/compose.preview.yml run --rm app bin/irbid/seed --commit
```

* Open **https://irbid.localhost** (Arabic) or **https://en.irbid.localhost**
  (English). The browser warns that the certificate is not trusted, because
  it is a local test certificate: choose "Advanced" and continue.
* Staff pages: log in as `supervisor@irbid.example` or
  `coordinator@irbid.example`, password `irbid-demo-2026`, then open
  https://irbid.localhost/admin
* Every email the site sends is caught at **http://localhost:8025**.

Stop it with `docker compose -f docker/irbid/compose.yml -f docker/irbid/compose.preview.yml down`
(add `-v` to delete the data too).

### Using it day to day on your own computer

* **Start:** open Docker Desktop. The site starts by itself a minute later.
* **Stop:** quit Docker Desktop (its icon by the clock → Quit). Reports,
  accounts and photos are kept.
* **Get the latest version:** paste the same one line again. Your data is
  kept; the sample reports are not added twice.
* **Backups:** a copy of the database and photos is made every night at
  02:15 into `docker/irbid/backups` in the code folder, if the computer and
  Docker Desktop are on at that time.
* **Phones on the same Wi-Fi:** paste
  `irm https://raw.githubusercontent.com/abdalrahmanabukhadra/fixmystreet-irbid/irbid/docker/irbid/phone-windows.ps1 | iex`
  (again whenever you change Wi-Fi). It opens the Windows firewall for
  phones (click Yes when Windows asks) and shows an address like
  `https://192.168.1.5:8443`. On the phone (same Wi-Fi, not a guest Wi-Fi)
  type it in, tap "Advanced" then "Proceed" at the certificate warning, and
  allow the location when asked. The computer must stay on. Phones
  elsewhere, and residents, need the site on a server (docs/irbid/DEPLOY.md).
* This is a preview: the site emails go to the inbox at http://localhost:8025,
  not to real people.

## Quick start (development)

```bash
git clone https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git
cd fixmystreet-irbid && git checkout irbid
git submodule update --init commonlib
```

Then follow [SETUP.md](SETUP.md). The demo staff accounts it creates use the
password `irbid-demo-2026`; never use them on a public server.

## Licence

FixMyStreet is © mySociety and contributors, released under the GNU Affero
General Public License v3. This fork's additions are under the same licence.
If you run a modified version for the public, you must offer its source code
to its users: keeping this fork public on GitHub does that.
