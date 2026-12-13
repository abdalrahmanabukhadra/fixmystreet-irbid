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

## Core issues found (candidates for upstream fixes)

| Where | Problem | Worked around in |
|---|---|---|
| `web/cobrands/sass/_base.scss`, `.skiplink` | Hidden with a literal `left: -9999em`, which in a right-to-left page adds ~160,000px of horizontal scroll. Should use `#{$left}` like the rest of the file. | `web/cobrands/irbid/_irbid.scss` |
| `web/cobrands/sass/_base.scss`, `.problem-back` | `width: calc(100% + 2em)` plus padding without `box-sizing: border-box` overflows narrow screens by 32px. | `web/cobrands/irbid/_irbid.scss` |
| `templates/web/base/header.html` | The commented RTL example (a second `SET html_att = html_att _ ...`) makes the template engine escape the quotes of the `lang` attribute. | `templates/web/irbid/header.html` |
