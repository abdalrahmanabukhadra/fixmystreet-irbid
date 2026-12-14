# Irbid cobrand: files added to FixMyStreet

Everything Irbid-specific lives in its own files, so upstream updates from
mySociety merge cleanly. No core file is modified.

| File | Purpose |
|---|---|
| `perllib/FixMyStreet/Cobrand/Irbid.pm` | Cobrand module: languages (Arabic default), Nominatim limits for Irbid, pilot-area check, language switcher, duplicate suggestions |
| `data/irbid/pilot_area.geojson` | Pilot polygon (placeholder around downtown Irbid until the real boundary is supplied) |
| `conf/general.yml-irbid` | Development configuration to copy to `conf/general.yml` |
| `bin/irbid/seed` | Creates bodies, categories, states, demo staff and sample reports |
| `templates/web/irbid/header.html` | Sets `dir="rtl"` for Arabic, `dir="ltr"` for English |
| `templates/web/irbid/header/css.html` | Loads the RTL stylesheet for Arabic |
| `templates/web/irbid/site-name.html`, `templates/email/irbid/site-name.txt` | Site name (`[APP_NAME]` placeholder) |
| `templates/web/irbid/front/footer-marketing.html` | Language switcher, mySociety credit and AGPL source link |
| `web/cobrands/irbid/*.scss` | Styles; `base-rtl.scss` / `layout-rtl.scss` build the mirrored version |
| `web/cobrands/irbid/fonts/` | IBM Plex Sans Arabic (SIL Open Font License), served locally |
| `SETUP.md` | Development setup |
| `t/cobrand/irbid.t` | Tests: pilot area, Arabic/RTL default, `/reports` redirect, admin access, locale after a failed Gaze lookup |
| `templates/web/irbid/admin/_index_intro.html` | Admin welcome text for municipality staff |
| `locale/irbid/ar_*.py` | Arabic translations (source tables, one Python dict each) |
| `bin/irbid/make-po` | Changes core's Arabic term تقرير to بلاغ (report) in strings the tables don't override, then builds `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` from those tables, merges it over the core Arabic file into `autoIrbid.po`/`.mo` (the cobrand's gettext domain) |
| `templates/web/irbid/about/faq-{ar,en-gb}.html`, `privacy-{ar,en-gb}.html` | Help and privacy pages (privacy is a draft for legal review; `[RETENTION_PERIOD]` to fill in) |
| `templates/email/irbid/ar/` | Arabic versions of every email residents receive (text and HTML) |
| `templates/email/irbid/_email_rtl.html`, `ar/_email_setting_overrides.html` | Right-to-left layout for Arabic HTML emails, through core's settings hook |
| `templates/email/irbid/_email_color_overrides.html` | Brand colours in emails |
| `templates/email/irbid/submit.{txt,html}` | Arabic report email sent to the bodies |
| `templates/email/irbid/alert-problem-{area,council}.*`, `signature.txt` | English emails that would otherwise name the fake "Everywhere" area or "The FixMyStreet team" |
| `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` | Generated Irbid translations, kept in git so translators can review them |

## Core templates overridden

Only these core templates are replaced by Irbid copies; check them when
pulling from upstream (`git diff upstream/master -- templates/web/base/<file>`):

- `templates/web/base/header.html` (sets `lang`/`dir`)
- `templates/web/base/header/css.html` (RTL stylesheets, font preload)
- `templates/web/base/site-name.html`, `templates/email/default/site-name.txt`
- `templates/web/base/front/footer-marketing.html`
- `templates/web/base/about/faq-en-gb.html`, `about/privacy.html` (new per-language pages)
- Email: `submit`, `signature.txt`, `alert-problem-area`, `alert-problem-council`, and the
  Arabic copies in `templates/email/irbid/ar/` of the resident emails

## Core issues found (candidates for upstream fixes)

| Where | Problem | Worked around in |
|---|---|---|
| `web/cobrands/sass/_base.scss`, `.skiplink` | Hidden with a literal `left: -9999em`, which in a right-to-left page adds ~160,000px of horizontal scroll. Should use `#{$left}` like the rest of the file. | `web/cobrands/irbid/_irbid.scss` |
| `web/cobrands/sass/_base.scss`, `.problem-back` | `width: calc(100% + 2em)` plus padding without `box-sizing: border-box` overflows narrow screens by 32px. | `web/cobrands/irbid/_irbid.scss` |
| `templates/web/base/header.html` | The commented RTL example (a second `SET html_att = html_att _ ...`) makes the template engine escape the quotes of the `lang` attribute. | `templates/web/irbid/header.html` |

## Core changes (kept minimal; to propose upstream)

These edit core files. Each is a small, behaviour-neutral fix that any
non-English cobrand needs, so they should go upstream rather than stay in
this fork.

| File | Change | Why |
|---|---|---|
| `perllib/FixMyStreet/Gaze.pm` | `eval` moved inside `in_gb_locale` | If the Gaze call fails, the exception skipped `mySociety::Locale::pop`, so the language stayed English for the rest of the request (the `/around` page rendered half in English). |
| `templates/web/base/maps/_compass.html` | Button text wrapped in `loc()` | "pan up", "zoom in" etc. were hard-coded English. |
| `templates/web/base/around/_skip_key_tools.html` | Link text and `aria-label` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/pagination.html` | `aria-label="Pagination"` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/around/postcode_form.html` | Search box `aria-label` wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/report/photo.html` | "zoom" wrapped in `loc()` | Hard-coded English. |
| `templates/web/base/js/translation_strings.html` | Added `map_controls` and `hidden_file_upload` | Lets the JS below use translated text. |
| `web/js/map-OpenLayers.js` | Map buttons use `translation_strings.map_controls`, falling back to English | The buttons were labelled in English only. |
| `web/cobrands/fixmystreet/fixmystreet.js` | Photo upload `aria-label` uses `translation_strings.hidden_file_upload`, falling back to English | Hard-coded English. |

