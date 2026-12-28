# Go-live checklist

Work through this list before the site is announced to residents. Each item
says who usually does it and how to check it. The deployment steps are in
[DEPLOY.md](DEPLOY.md); the guide for municipality staff is
[staff-guide-ar.md](staff-guide-ar.md).

## Decisions and content

- [ ] **The area the site covers.** `web/cobrands/irbid/pilot_area.geojson` is now
  Irbid Qasabah District (لواء قصبة إربد, 241.7 km²) from OpenStreetMap. It
  is not the official boundary of Greater Irbid Municipality: ask the
  municipality to confirm it, or to supply the official boundary (a GeoJSON
  `Polygon` or `MultiPolygon`, coordinates as longitude, latitude) to put in
  its place. If the new area is centred elsewhere, also update `centre` and
  `bounds` in `perllib/FixMyStreet/Cobrand/Irbid.pm`.
  *Check:* a pin just inside the boundary is accepted and one just outside
  gets "That location is outside the area this site covers".
- [ ] **The site's name.** The working name is «بلّغ إربد» / "Balligh
  Irbid". To confirm or change it, edit `templates/web/irbid/site-name.html`
  (header and page titles), `templates/email/irbid/site-name.txt` and
  `templates/email/irbid/ar/site-name.txt` (emails), and `CONTACT_NAME` in
  `docker/irbid/general.yml.template` (the sender name on emails).
- [ ] **How long data is kept.** The working rule is two years: names and
  contact details are removed from closed or fixed reports two years after
  their last activity, and accounts unused for two years are anonymised
  after a warning email a month before (`bin/irbid/retention`, run nightly).
  To change it, edit the privacy pages
  (`templates/web/irbid/about/privacy-ar.html`, `privacy-en-gb.html`) and
  the `--months` given to `bin/irbid/retention` in `docker/irbid/crontab`.
- [ ] **Legal review.** The municipality's legal adviser reads the privacy
  page, the FAQ and the terms on the report form, in both languages,
  against Jordan's Personal Data Protection Law (No. 24 of 2023).
- [ ] **Category texts and time limits.** Confirm the Arabic and English
  names of the three categories and their time limits in hours (Admin →
  Bodies → Greater Irbid Municipality → each category). The seed sets 168
  hours (7 days) for potholes, 72 for drains and 48 for waste.
- [ ] **Response templates.** The seed adds eight Arabic ready-made replies
  (under review, team assigned, fixed, passed to another body, and four
  reasons for rejecting). Review their wording (Admin → Templates) and add
  any the departments need.

After changing files, commit, push and rebuild (DEPLOY.md, "Updating").

## Email

- [ ] **Real addresses for every category**, for all four bodies (Admin →
  Bodies → each body → each category). No address should still end in
  `irbid.example`.
- [ ] **SPF and DKIM** records for `EMAIL_DOMAIN`, from your SMTP provider,
  added to DNS. *Check:* send a test report to a Gmail address and open
  "Show original": SPF and DKIM both say `PASS`.
- [ ] **Mailboxes are watched.** Each department that receives reports
  knows the emails will arrive and who answers them.
- [ ] `CONTACT_EMAIL` reaches a person who reads the contact form.

## Staff

- [ ] **Coordinator and supervisor accounts** created (Admin → Users), each
  with Body "Greater Irbid Municipality" and the right role. Overdue emails
  go to Coordinators and escalations to Supervisors, so each role needs at
  least one person.
- [ ] **Two-factor login** for staff and administrators: each sets it up from
  "Your account" → "Security".
- [ ] **Training.** Staff have read the Arabic staff guide and practised on
  the staging site: reviewing and covering photos, changing state, adding an
  "after" photo, reassigning to another body and entering a phone report.
- [ ] The administrator has changed their password and `SUPERUSER_PASSWORD`
  has been removed from `.env`.

## Server

- [ ] HTTPS works on the domain and on `ar.` and `en.` (a padlock, no
  warnings).
- [ ] `irbid ps` shows every container running and `app` healthy.
- [ ] `irbid logs cron` shows jobs running with no errors.
- [ ] **Backups copied off the server** each day (DEPLOY.md, "Backups").
- [ ] **A restore has been tested**: restore last night's backup onto a
  test server (or locally) and open a report with a photo.
- [ ] The server gets security updates (`unattended-upgrades` on Ubuntu)
  and someone is named to apply Docker image updates monthly.
- [ ] Uptime monitoring checks `https://<domain>/` and alerts a person
  (for example UptimeRobot or Better Stack, both have free plans).

## Switching on

- [ ] Delete test reports made on the staging site (Admin → Reports →
  each report → state "Hidden"), or start from a fresh database.
- [ ] Set `STAGING_SITE=0` in `.env` and run `irbid up -d`. From now on,
  reports go to the departments' real addresses and the "test site" banner
  goes away.
- [ ] Make one real report end to end: report, receive the confirmation,
  department receives the email, staff change the state, resident gets
  the update, staff mark it fixed, the "is it fixed?" email arrives.
- [ ] Announce the site.

## First weeks

- [ ] The supervisor looks at Admin → Performance weekly, and prints the
  monthly summary for the municipality.
- [ ] Photos waiting for review are cleared every working day (Admin →
  Photos to review).
- [ ] Collect what residents and staff find confusing and adjust the texts
  (they are in `locale/irbid/` and `templates/web/irbid/`).
