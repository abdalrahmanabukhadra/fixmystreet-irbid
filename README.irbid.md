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
* Report in three steps: place a pin, choose the type, describe it and add
  photos. Pins outside the pilot area are refused with an explanation.
* Three types of problem: potholes and road damage, rainwater drains, and
  waste piles or missed collection.
* Email updates when the report changes; an "is it fixed?" email after it is
  marked fixed, with the option to reopen it.
* "I see it too" on other people's reports (once per person, signed in).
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
| Pilot area | `data/irbid/pilot_area.geojson` (a placeholder rectangle around downtown until the real boundary is supplied) |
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
