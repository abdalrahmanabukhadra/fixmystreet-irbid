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
| `locale/irbid/ar_*.py` | Arabic translations (source tables, one Python dict each) |
| `bin/irbid/make-po` | Builds `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` from those tables, merges it over the core Arabic file into `autoIrbid.po`/`.mo` (the cobrand's gettext domain) |
| `locale/ar.UTF-8/LC_MESSAGES/Irbid.po` | Generated Irbid translations, kept in git so translators can review them |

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

