# Irbid cobrand: files added to FixMyStreet

Everything Irbid-specific lives in its own files, so upstream updates from
mySociety merge cleanly. The few core files changed are listed at the end,
each a small hook or fix to propose upstream.

| File | Purpose |
|---|---|
| `perllib/FixMyStreet/Cobrand/Irbid.pm` | Cobrand module: languages (Arabic default), Nominatim limits for Irbid, pilot-area check, language switcher, duplicate suggestions |
| `web/cobrands/irbid/pilot_area.geojson` | Area the site covers: Irbid Qasabah District from OpenStreetMap (© OpenStreetMap contributors, ODbL), to be confirmed or replaced by the municipality's official boundary |
| `conf/general.yml-irbid` | Development configuration to copy to `conf/general.yml` |
| `bin/irbid/seed` | Creates bodies, categories, states, demo staff and sample reports |
| `templates/web/irbid/header.html` | Sets `dir="rtl"` for Arabic, `dir="ltr"` for English |
| `templates/web/irbid/header/css.html` | Loads the RTL stylesheet for Arabic |
| `templates/web/irbid/site-name.html`, `templates/email/irbid/site-name.txt`, `ar/site-name.txt` | Site name: «بلّغ إربد» in Arabic, "Balligh Irbid" in English (working name) |
| `templates/web/irbid/front/footer-marketing.html` | Language switcher, mySociety credit and AGPL source link |
| `web/cobrands/irbid/*.scss` | Styles; `base-rtl.scss` / `layout-rtl.scss` build the mirrored version |
| `web/cobrands/irbid/fonts/` | IBM Plex Sans Arabic (SIL Open Font License), served locally |
| `SETUP.md` | Development setup |
| `t/cobrand/irbid.t` | Tests: pilot area, Arabic/RTL default, `/reports` redirect, admin access, locale after a failed Gaze lookup |
| `templates/web/irbid/admin/_index_intro.html` | Admin welcome text for municipality staff |
| `locale/irbid/ar_*.py` | Arabic translations (source tables, one Python dict each) |
| `bin/irbid/make-po` | Changes core's Arabic term تقرير to بلاغ (report) in strings the tables don't override, then builds `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` from those tables, merges it over the core Arabic file into `autoIrbid.po`/`.mo` (the cobrand's gettext domain) |
| `templates/web/irbid/about/faq-{ar,en-gb}.html`, `privacy-{ar,en-gb}.html` | Help and privacy pages (privacy is a draft for legal review; data kept two years) |
| `templates/email/irbid/ar/` | Arabic versions of every email residents receive (text and HTML) |
| `templates/email/irbid/_email_rtl.html`, `ar/_email_setting_overrides.html` | Right-to-left layout for Arabic HTML emails, through core's settings hook |
| `templates/email/irbid/_email_color_overrides.html` | Brand colours in emails |
| `templates/email/irbid/submit.{txt,html}` | Arabic report email sent to the bodies |
| `templates/email/irbid/alert-problem-{area,council}.*`, `signature.txt` | English emails that would otherwise name the fake "Everywhere" area or "The FixMyStreet team" |
| `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` | Generated Irbid translations, kept in git so translators can review them |
| **Workflow (milestone 4)** | |
| `perllib/FixMyStreet/App/Controller/Admin/PhotoReview.pm`, `templates/web/irbid/admin/photoreview/index.html` | Admin page "Photos to review": staff approve photos before the public sees them (faces and plates are covered with core moderation's Redact tool) |
| `perllib/FixMyStreet/App/Controller/SeeItToo.pm`, `templates/web/irbid/report/_support.html` | «أؤيد البلاغ – المشكلة قائمة» (`POST /seeit/<id>`): counted once per signed-in person, or once per browser session for residents without an account; also the note that a report's photos are not public yet |
| `templates/web/irbid/report/new/duplicates_message.html`, `web/cobrands/irbid/js.js` | While reporting, open reports of the same type within 50 metres (`nearby_distances`) are listed with a support button instead of core's "get updates" button, so no duplicate is sent |
| `docs/irbid/REBUILD.md` | How to rebuild the system from scratch with other software: every feature, rule, text and check, without reference to this code |
| `templates/web/irbid/report/form/user.html`, `templates/web/irbid/tokens/_extras_confirm.html`, `templates/email/irbid/{,ar/}irbid-follow-confirm.*` | Optional "email me updates" box on the last step for residents without an account: an unconfirmed updates alert and a confirmation email (`follow_by_email` in the cobrand); the report stays anonymous |
| `templates/web/irbid/offline/fallback.html`, `offline/drafts.html`, `web/cobrands/irbid/js.js` | Offline: core's service worker shows this page when there is no connection; residents tap the type, add the location and photo, and keep the report on the phone. Continuing it online picks the type (`offline_types` in the cobrand). Pressing Send with no connection keeps the form and sends it when the connection returns |
| `perllib/FixMyStreet/App/Controller/Admin/Emergency.pm`, `templates/web/irbid/admin/emergency/index.html` | Emergency mode switch (`/admin/emergency`) for municipality supervisors and admins, with the message in Arabic and English; logged in the admin log |
| `perllib/FixMyStreet/App/Controller/Emergency.pm`, `templates/web/irbid/emergency/index.html` | `/emergency`: a light page (about 3 KB, no map) with the message, 911, a report button that uses the phone's location, and the emergency reports of the last 7 days |
| `templates/web/irbid/_emergency_banner.html` | Red banner on every page while emergency mode is on |
| Cobrand: `emergency`, `emergency_categories`, `munge_report_new_category_list`, `munge_mixed_category_groups` | Emergency types (`irbid_emergency` on the category, made by `bin/irbid/seed`) are hidden from residents unless the mode is on; then they come first and need no photo |
| `perllib/FixMyStreet/App/Controller/OfficialReport.pm`, `templates/web/irbid/official_report/index.html`, `templates/web/irbid/reports/cobrand_stats.html` | Public "official report" of unresolved reports in the area shown on the map (`/official-report`): printable A4 page (print or save as PDF) with a summary, the list, approved photos and a space to sign on receipt; or an Excel (CSV) file. No reporter names or contact details |
| `templates/web/irbid/admin/bodies/_type_field.html` | Time limit (hours) on the category admin page (core's optional include) |
| `templates/web/irbid/report/new/extra_name.html` | "Phone call / In person" when staff report for someone else (saved as the report's `service`) |
| `perllib/FixMyStreet/Script/Irbid.pm`, `bin/irbid/workflow` | Hourly job: overdue emails to coordinators, escalation to supervisors, questionnaire on fix, auto-close |
| `templates/email/irbid/irbid-deadlines.*`, `ar/irbid-deadlines.*` | Overdue and escalation emails to staff |
| `templates/email/irbid/questionnaire.*` | The "is it fixed?" email, saying the municipality has marked it fixed |
| `conf/crontab-irbid` | Scheduled jobs for a server |
| **Performance (milestone 5)** | |
| `perllib/FixMyStreet/Irbid/Performance.pm` | The figures: received, fixed within time limit, typical (median) hours to respond and fix, open, overdue, rejected, reopened, "I see it too"; by category (grouped by `irbid_category_key` across bodies), by body, by channel |
| `perllib/FixMyStreet/App/Controller/Admin/Performance.pm`, `templates/web/irbid/admin/performance/` | Admin page "Performance" (`/admin/performance`), CSV download of every report (`?format=csv`, UTF-8 with BOM so Excel shows Arabic) and a printable A4 summary (`?print=1`) |
| **Production (milestone 6)** | |
| `docker/irbid/Dockerfile`, `Dockerfile.dockerignore` | The production image (Ubuntu 24.04, Perl modules, compiled CSS and translations) |
| `docker/irbid/compose.yml` | Caddy (HTTPS), app (Starman), cron, PostgreSQL 16, memcached |
| `docker/irbid/Caddyfile` | HTTPS for the domain and its `ar.`/`en.` subdomains; serves static files and approved photos |
| `docker/irbid/general.yml.template`, `render-config`, `.env.example` | Production configuration, filled in from `docker/irbid/.env` (not in git) at each start |
| `docker/irbid/entrypoint.sh` | Starts the web server (after upgrading the database) or the scheduled jobs |
| `docker/irbid/crontab` | Scheduled jobs in the `cron` container |
| `docker/irbid/backup.sh`, `restore.sh` | Nightly database and photo backups; restore |
| `docker/irbid/phone-windows.ps1` | One-line step that opens port 8080 in the Windows firewall and shows the phone address |
| `docker/irbid/Caddyfile.preview` | Preview only, in place of `Caddyfile`: the site, plus `https://<IP>:8443` (local certificate, so the phone's location works) and `http://<IP>:8080` for phones on the same Wi-Fi |
| `docker/irbid/preview.env`, `compose.preview.yml` | Preview on your own computer: local-only settings and Mailpit to catch emails (README.irbid.md) |
| `bin/irbid/seed --production` | Bodies, categories and states only, without demo staff or sample reports |
| `docs/irbid/DEPLOY.md`, `GO-LIVE.md`, `staff-guide-ar.md` | Server guide, go-live checklist, Arabic guide for staff |
| `docker/irbid/preview-windows.ps1` | One-line start on Windows: downloads, builds and starts the preview, adds demo data, opens the browser |
| **Finishing touches** | |
| `bin/irbid/retention` | Nightly: anonymises closed/fixed reports and unused accounts after two years (core's `FixMyStreet::Script::Inactive`, run with the Irbid cobrand so the warning email is in Arabic under the site's name) |
| `perllib/FixMyStreet/Map/Irbid.pm` | OpenStreetMap tiles with two more zoom-out levels, so the whole district fits on a phone (`MAP_TYPE: 'Irbid'`; the cobrand's `default_map_zoom` of 6 is the same street-level start as core's 4) |
| `templates/web/irbid/footer_extra_js.html`, `web/cobrands/irbid/js.js` | Draws the area the site covers on every map (outside shaded, green edge, from `pilot_area.geojson`); gives staff multi-choice drop-downs an Arabic placeholder instead of the plugin's built-in "-- Select --" |
| `templates/web/irbid/admin/templates/view.html` | Response templates list shows the state's name instead of its code |
| `locale/irbid/en_irbid.py` | The few English wordings Irbid changes ("Report number" instead of "FixMyStreet ref"); `make-po` builds it into `locale/en_GB.UTF-8/LC_MESSAGES/autoIrbid.mo` |
| `Irbid.pm` `feature` | Turns on core's `image_first` ("start a report with a photo" on the home page) unless `COBRAND_FEATURES` turns it off; `t/cobrand/irbid-gps.jpg` is the test photo |
| `bin/irbid/seed` (response templates) | Eight Arabic ready-made replies for staff, linked to states |
| `README.irbid.md`, `README.irbid.ar.md` | Overview in English and Arabic (`README.md` has a one-line pointer to them) |

## Core templates overridden

Only these core templates are replaced by Irbid copies; check them when
pulling from upstream (`git diff upstream/master -- templates/web/base/<file>`):

- `templates/web/base/header.html` (sets `lang`/`dir`)
- `templates/web/base/header/css.html` (RTL stylesheets, font preload)
- `templates/web/base/site-name.html`, `templates/email/default/site-name.txt`
- `templates/web/base/front/footer-marketing.html`
- `templates/web/base/about/faq-en-gb.html`, `about/privacy.html` (new per-language pages)
- `templates/web/base/report/_support.html` (core's staff-only "supporters" count, off by default; Irbid's lets signed-in residents add themselves, using the same `interest_count`)
- `templates/web/base/admin/templates/view.html` (state name instead of code)
- `templates/web/base/report/new/extra_name.html` (UK title field in core; Irbid's has the phone/in-person choice instead)
- `templates/web/base/report/form/user.html` (the last step: one "Send the report" button for people without an account, and "Sign in to follow your reports" under it; core's for signed-in people and updates)
- `templates/web/base/report/new/category_extras_fields.html` (the category questions as large tap buttons, with their wording translated; core shows a drop-down)
- `templates/web/base/report/new/form_title.html` (no title box: the title is the category)
- New, in hooks core already offers: `report/new/after_title.html` and `after_detail.html` (hide the description box, which is filled in from the answers), `after_photo.html` (photo needed notice), `_category_extras_header.html`
- Email: `submit`, `signature.txt`, `alert-problem-area`, `alert-problem-council`, `questionnaire`, and the
  Arabic copies in `templates/email/irbid/ar/` of the resident emails

## Core issues found (candidates for upstream fixes)

| Where | Problem | Worked around in |
|---|---|---|
| `web/cobrands/sass/_base.scss`, `.skiplink` | Hidden with a literal `left: -9999em`, which in a right-to-left page adds ~160,000px of horizontal scroll. Should use `#{$left}` like the rest of the file. | `web/cobrands/irbid/_irbid.scss` |
| `web/cobrands/sass/_base.scss`, `.dev-site-notice` | The "staging site" ribbon uses a literal `left: -5em`, so in a right-to-left page it sticks out past the edge and the page scrolls sideways on phones. | `web/cobrands/irbid/_irbid.scss` |
| `web/cobrands/sass/_base.scss`, `.problem-back` | `width: calc(100% + 2em)` plus padding without `box-sizing: border-box` overflows narrow screens by 32px. | `web/cobrands/irbid/_irbid.scss` |
| `locale/ar.UTF-8/LC_MESSAGES/FixMyStreet.po` | "--Choose a template--" is translated as the garbled `-اختر قالب---`. | `locale/irbid/ar_admin.py` |
| `web/cobrands/fixmystreet/fixmystreet.js`, `make_multi` | Drop-downs without a `data-none` attribute (dashboard, user roles) fall back to the plugin's English "-- Select --". | `web/cobrands/irbid/js.js` |
| `bin/send-cron`/`CronFns` | Cron emails are rendered in the site's default language only and the cobrand is guessed from `BASE_URL`, so the inactive-account warning came out in English with the FixMyStreet name. | `bin/irbid/retention`; `path_to_email_templates` in `Irbid.pm` |
| `templates/web/base/header.html` | The commented RTL example (a second `SET html_att = html_att _ ...`) makes the template engine escape the quotes of the `lang` attribute. | `templates/web/irbid/header.html` |

## Core changes (kept minimal; to propose upstream)

These edit core files. Each is a small, behaviour-neutral fix or hook
(other cobrands are unaffected), so they should go upstream rather than
stay in this fork.

| File | Change | Why |
|---|---|---|
| `perllib/FixMyStreet/Gaze.pm` | `eval` moved inside `in_gb_locale` | If the Gaze call fails, the exception skipped `mySociety::Locale::pop`, so the language stayed English for the rest of the request (the `/around` page rendered half in English). |
| `templates/web/base/maps/_compass.html` | Button text wrapped in `loc()` | "pan up", "zoom in" etc. were hard-coded English. |
| `templates/web/base/around/_skip_key_tools.html` | Link text and `aria-label` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/pagination.html` | `aria-label="Pagination"` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/around/postcode_form.html` | Search box `aria-label` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/report/photo.html` | "zoom" wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/around/postcode_form.html` | Offline draft boxes ("You have a draft report…", "Continue draft report", "To continue draft…", "Cancel") wrapped in `loc()` | Hard-coded English. |
| `web/cobrands/fixmystreet/offline_report.js`, `templates/web/base/js/translation_strings.html` | Offline form's location texts use `translation_strings.offline_*`; draft dates use the page's language; removing a photo no longer stores a draft that did not have it | Hard-coded English; the browser's language was used for dates; resetting the form after "Save draft" left an empty draft in the list. |
| `templates/web/base/js/translation_strings.html` | Added `map_controls` and `hidden_file_upload` | Lets the JS below use translated text. |
| `web/js/map-OpenLayers.js` | Map buttons use `translation_strings.map_controls`, falling back to English | The buttons were labelled in English only. |
| `web/cobrands/fixmystreet/fixmystreet.js` | Photo upload `aria-label` uses `translation_strings.hidden_file_upload`, falling back to English | Hard-coded English. |
| `perllib/FixMyStreet/App/Controller/Report/Update.pm` | New cobrand hook `update_check_for_errors` (like the existing `report_check_for_errors`) | Irbid requires an "after" photo to mark a report fixed and a reason to reject it, when staff change the state with an update. |
| `perllib/FixMyStreet/App/Controller/Report.pm` | New cobrand hook `report_inspect_check_for_errors` | The same rules on the staff inspect form. |
| `perllib/FixMyStreet/Roles/DB/PhotoSet.pm` | New cobrand hook `photo_cacheable` | Photos are cached to `web/photo/`, which the web server serves as plain files: without this, a photo staff had viewed became public before approval. |
| `templates/web/base/dashboard/index.html` | Category names shown with `category_display` (translated); "Area:" wrapped in `loc()` | The summary table listed categories by their stored (English) name, and "Area:" was hard-coded English. |
| `templates/web/base/around/postcode_form.html` | "Or start a report with a photo" wrapped in `loc()` | Hard-coded English. |
| `perllib/FixMyStreet/DB/Result/Contact.pm` | `translation_body` joins on the category's `body_id`, not its own `id` | The body name shown with each category ("These will be sent to …") was looked up with the category's id, so another body's translated name appeared (the pothole category said it went to Public Works). Any multi-language site with translated body names is affected. Test in `t/cobrand/irbid.t`. |
| `perllib/FixMyStreet/DB/Result/Problem.pm` | `meta_line` calls a new cobrand hook `change_service_text` (like the existing `change_category_text`) | The line under a report's title showed "Reported via desktop" or "via phone" with the raw, untranslated `service` value. Irbid shows the channel only for phone and in-person reports, in words. |
