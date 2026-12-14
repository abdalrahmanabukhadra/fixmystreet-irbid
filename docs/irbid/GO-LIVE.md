# Go-live checklist

Work through this list before the site is announced to residents. Each item
says who usually does it and how to check it. The deployment steps are in
[DEPLOY.md](DEPLOY.md); the guide for municipality staff is
[staff-guide-ar.md](staff-guide-ar.md).

## Decisions and content

- [ ] **The real pilot area.** Replace `data/irbid/pilot_area.geojson`
  with the neighbourhood boundary agreed with the municipality (a GeoJSON
  `Polygon` or `MultiPolygon`, coordinates as longitude, latitude). The
  current file is a placeholder rectangle around downtown Irbid. If the new
  area is centred elsewhere, also update `centre` in
  `perllib/FixMyStreet/Cobrand/Irbid.pm`.
  *Check:* a pin just inside the boundary is accepted and one just outside
  gets "That location is outside the pilot area".
- [ ] **The site's name.** Replace `[APP_NAME]` in
  `templates/web/irbid/site-name.html` (it appears in the header, page
  titles and emails). If the Arabic and English names differ, the file can
  test `lang_code == 'ar'`.
- [ ] **How long data is kept.** Replace `[RETENTION_PERIOD]` in
  `templates/web/irbid/about/privacy-ar.html` and `privacy-en-gb.html`.
- [ ] **Legal review.** The municipality's legal adviser reads the privacy
  page, the FAQ and the terms on the report form, in both languages,
  against Jordan's Personal Data Protection Law (No. 24 of 2023).
- [ ] **Category texts and time limits.** Confirm the Arabic and English
  names of the three categories and their time limits in hours (Admin →
  Bodies → Greater Irbid Municipality → each category). The seed sets 168
  hours (7 days) for potholes, 72 for drains and 48 for waste.
- [ ] **Response templates.** Review the ready-made replies staff use
  (Admin → Templates) and add any the departments need.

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
