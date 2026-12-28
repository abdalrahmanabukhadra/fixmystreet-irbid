# Rebuilding «بلّغ إربد» from scratch

This guide is for someone who wants to build the same system again with
**different software, on a different computer**. It says *what* to build and
every rule the current version follows, not *how* our code does it, so any
programming language or framework will do.

The current version is built on mySociety's FixMyStreet Platform (AGPL
licence). If you write your own code, you are free to reuse the ideas,
rules, texts and data in this guide. But do not copy code from the current
project unless your project is also AGPL, and do not call the new site
"FixMyStreet".

---

## 1. What the system is

A website where residents of Irbid report street problems from their phone,
and municipality staff follow each report until it is fixed.

* **Residents** report three kinds of problem: potholes (حفرة), rainwater
  drains (مصارف) and waste piles (نفايات). They tap answers instead of
  typing, add a photo, and send. No account is needed.
* **Greater Irbid Municipality (GIM)** receives every report first. Its staff
  review it, pass it to another body if it is not theirs, update its status,
  and close it.
* **Other bodies** get reports only when GIM staff pass them on, by email:
  Yarmouk Water Company, the Public Works directorate, and Irbid Joint
  Services Council.
* **Anyone** can see the map of all reports, and print an "official report"
  of the unresolved problems in an area.

Arabic is the main language and reads right to left. English is second.
Most people will use it on a phone.

---

## 2. Choices to make before you start

| Choice | What we used | What you need from yours |
|---|---|---|
| Language and framework | Perl, Catalyst | Anything with good Arabic (UTF-8) support: Python/Django, PHP/Laravel, Node.js, etc. |
| Database | PostgreSQL | Must store text in UTF-8. PostgreSQL with PostGIS is ideal for "reports within 50 m" and "inside the boundary" |
| Map | OpenStreetMap tiles, shown with OpenLayers | Leaflet or OpenLayers with OpenStreetMap tiles (free; credit "© OpenStreetMap contributors") |
| Address search | Nominatim (OpenStreetMap), limited to Irbid | Same, or Google Places. Limit results to the Irbid area |
| Email | Any SMTP provider | Must let you set SPF and DKIM for your domain |
| Hosting | Docker on one server | A server **in Jordan** (the data must stay in Jordan), with HTTPS |
| Font | IBM Plex Sans Arabic (free licence), served from the site itself | Any good Arabic web font |

Build and test on a computer first (a "preview"), then move to the server.

---

## 3. The data to store

Keep these tables (names are suggestions):

**bodies**: id, name in Arabic, name in English, whether it is the default
(GIM is).

**categories**: id, body, key (`pothole`, `drain`, `waste`), name in
Arabic, name in English, email address, time limit in hours, and
**public or staff-only**. A staff-only category is never offered to
residents; staff use it to pass a report to another body.

**questions**: category, key, question text (Arabic and English), and the
answers (each with a key, Arabic and English text), and whether one or
several answers can be picked. See section 8 for the full list.

**reports**:
* id: this is also the **report number** residents quote when they call;
* category, body, latitude, longitude;
* title and details, both written automatically from the answers;
* the answers picked;
* status (section 6);
* when it was created and when it was sent;
* who reported it (a user, or "anonymous");
* channel: website, phone call, or in person;
* number of supporters;
* public or private (private reports are hidden from the public);
* whether its photos are approved.

**photos**: report, file, approved yes/no, approved by, when.

**users**: email (unique), optional name and phone, optional password,
whether email is confirmed, staff body, role (Coordinator or Supervisor),
last active date.

**updates**: report, text, new status, photo (for the "after" photo), who
wrote it (staff or resident), date, public yes/no.

**supports**: report, and either the user or the browser/session that
supported it, so each person counts only once.

**response_templates**: title, Arabic text, the status it fits.

**email_subscriptions**: user, report (to get updates by email).

**audit log**: who changed what and when, for staff actions.

---

## 4. What residents can do

### 4.1 The home page
* A headline: «أبلغ عن مشكلات حيّك وتابعها».
* A box to search for a street or landmark («أدخل اسم شارع أو معلم أو منطقة
  قريبة»), with examples: «شارع الجامعة»، «دوار القبة».
* A button **«التقط صورة للمشكلة وابدأ البلاغ»**: take a photo and start
  from it (section 4.3).
* A button **«شاهد مشكلات المدينة على الخريطة»** that opens the city map.
* The four steps of reporting, the latest reports, and some numbers (reports
  this month, fixed this month, updates).

### 4.2 The map of all reports
* Shows every public report as a pin, with a list beside it (under it on a
  phone).
* Filters by status and by category, and a sort order.
* **Zooming:** residents must be able to zoom out far enough to see the
  whole district on a phone, and in to street level.
* Tapping a pin opens that report.
* The **official report** box is here (section 4.8).
* No sign-in needed.

### 4.3 Reporting a problem: the steps
Keep it fast. **The resident types nothing.**

1. **Location.** Either:
   * tap the map to drop a pin, or search a street; or
   * start from a photo: if the photo has a GPS location, use it; if it
     was just taken, use the phone's location (ask permission).

   Refuse a pin **outside the boundary** (section 7.1) with the message
   «هذا الموقع خارج المنطقة التي يغطيها الموقع».
2. **Type of problem.** Three big buttons, one per line: **حفرة**،
   **مصارف**، **نفايات**. Only public categories are shown.
3. **Already reported?** Look for **open** reports of the **same type within
   50 metres** of the pin. If there are any, show them with:
   * the heading «هل أُبلغ عنها من قبل؟»;
   * the text «هذه مشكلات من النوع نفسه سبق الإبلاغ عنها على بُعد 50 متراً
     من موقعك. إذا كانت مشكلتك واحدة منها، اضغط «أؤيد البلاغ» بدلاً من
     إرسالها مرة أخرى.»;
   * on each report, a button **«أؤيد البلاغ – المشكلة قائمة»**: it adds one
     supporter (section 4.6) and opens that report, and no new report is
     made;
   * at the bottom, «متابعة: الإبلاغ عن مشكلة جديدة» to carry on anyway.

   If there is none, skip this step.
4. **Questions.** Two or three questions for that type (section 8), each
   answer a big tile to tap. Every question must be answered: if one is
   missing, show «يرجى اختيار إجابة.». Above them: «اختر الإجابات المناسبة
   بلمسة، دون أي كتابة.».
5. **Photo.** **Required for residents** («يرجى إضافة صورة للمشكلة.»).
   Staff entering a report for someone else don't need one. Show short tips
   on taking a good photo.
6. **Send.** A big button **«أرسل البلاغ»**: it sends without an account.
   Under it, «أو» and a second button **«سجّل الدخول لمتابعة بلاغاتك»** for
   people who want email updates and a list of their reports.
7. **Thank-you page**, showing the **report number**.

**Written automatically:**
* The **title** is the category name in the resident's language, for
  example «حفرة».
* The **details** are one line per question: the question, then the answer,
  for example «ما حجمها؟ كبيرة».

**Reports without an account:**
* They are stored under one shared "anonymous" user with the name «مقيم
  (دون حساب)».
* They go on the map **at once**.
* Their photo waits for staff approval (section 5.2).
* The browser remembers the last 20 reports it sent, so that person can see
  their own photo straight away.

**Where a report goes:** always to GIM's category for that type. Never to
the other bodies directly.

### 4.4 A report's page
* Category, title, details, date, status, and the report number.
* The map with its pin.
* **Photos:**
  * approved photos are shown to everyone;
  * an unapproved photo is shown only to the person who sent it, with
    «لا يمكن لأحد غيرك رؤية صورتك الآن. ستظهر للجميع بعد أن تتحقق منها
    البلدية.»;
  * everyone else sees «لهذا البلاغ صورة تنتظر مراجعة البلدية، وستظهر هنا
    بعد الموافقة عليها.»;
  * staff see «صور هذا البلاغ ليست علنية بعد.» with a link to review them.
* The updates from staff, newest last.
* The **support box** while the report is open (section 4.6).

### 4.5 Signing in (optional for residents)
* By **email link**: the resident types their email, gets a link, clicks it
  and is signed in. Make this the main option, because residents have no
  password.
* By password: for staff, or residents who set one.
* Check that an email address looks real (the domain must exist). Show a
  clear message if it doesn't.
* Once signed in, the menu shows **«بلاغاتي»**: a list of their own reports
  and their status.

### 4.6 Supporting a report («أؤيد البلاغ – المشكلة قائمة»)
* It is on every open report's page, and in step 3 of reporting.
* **Without an account:** it counts once per browser (remember it in the
  session or cookie). Say plainly that clearing the browser allows another
  vote, so staff should treat the number as a guide.
* **Signed in:** it counts once per person, and subscribes them to email
  updates. The person who made the report cannot support it.
* Protect it against forged requests (a CSRF token).
* After supporting, show «شكراً لك. تم احتساب تأييدك، فلا حاجة لإرسال هذه
  المشكلة مرة أخرى.».
* Show the count, for example «أيّد 3 أشخاص آخرين البلاغ». Arabic has
  different forms for 0, 1, 2, 3–10, 11–99 and 100 and over: use all of
  them.

### 4.7 Emails to residents (signed-in only)
* When a report's status changes or staff add a public update.
* After it is marked **fixed**: "Is it fixed?", with a link to say it has
  come back, which reopens it.
* Emails are in the resident's language, right to left for Arabic.

### 4.8 The official report (تقرير رسمي)
On the map of all reports, a box:

* the heading «تقرير رسمي بالمشكلات غير المحلولة»;
* the text «حرّك الخريطة وكبّرها على المنطقة التي تريدها، ثم صدّر بلاغاتها
  غير المحلولة لتسليمها للبلدية أو المجلس المحلي أو مديرية التربية.»;
* two buttons: **«تصدير التقرير (PDF)»** and **«تصدير التقرير (Excel)»**.

It includes **only unresolved, public reports** inside **the area shown on
the map** when the button is pressed (send the map's corners), in the chosen
categories. With no area, it covers the whole site. Limit it to 2000 reports
and say so if it was cut.

**The PDF page** (A4, printable, in the page's language) shows:
* the title «تقرير بالمشكلات غير المحلولة», the site name and «بلدية إربد
  الكبرى»;
* a **reference number** made from the date and time, like
  `IRB-20261228-1344`;
* the date and time it was made;
* the area (the map's corners, or "the whole area");
* the categories;
* the total, and the total number of supporters;
* a summary table by category: how many, and the oldest in days;
* the list, oldest first: report number (a link), category, details, date
  reported, **days without a fix**, status, supporters, location (latitude
  and longitude), and the approved photo (small);
* at the bottom, lines for «اسم المستلم»، «التوقيع»، «التاريخ»;
* a note: «مأخوذ من سجلات الموقع في الوقت المبيّن أعلاه. يمكن التحقق من كل
  بلاغ عبر الإنترنت برقمه أو رابطه. لا يتضمن التقرير أسماء مقدّمي البلاغات
  أو بيانات التواصل معهم.»;
* a button «طباعة أو حفظ بصيغة PDF» that opens the browser's print window.
  The browser makes the PDF, which handles Arabic letters correctly.

**The Excel file** has the same list as a CSV file. It must start with a
UTF-8 "byte-order mark" so Excel shows the Arabic correctly. Name it like
`irbid-unresolved-2026-12-28.csv`.

**Never include** reporters' names, emails or phone numbers, or unapproved
photos.

---

## 5. What municipality staff can do

### 5.1 Roles
* **Coordinator** (منسق البلاغات): handles reports day to day. They can:
  * change status, category and priority;
  * pass reports to another body;
  * mark reports private;
  * review photos;
  * enter reports for callers and walk-ins;
  * use the response templates;
  * see the dashboard.
* **Supervisor** (المشرف): everything a Coordinator can do, and they
  receive the escalation emails (section 6.3).
* An **admin** manages bodies, categories, users and templates.
* Staff of one body must not see or change another body's private data.

### 5.2 Photo review
* A page listing the photos waiting for approval, oldest first.
* For each: approve, or reject. Before approving, staff can **cover faces
  or number plates** by drawing boxes that are blacked out on the image.
* Only approved photos are shown to the public or saved in the public cache.

### 5.3 Handling a report
* Change status (section 6). The response templates for that status are
  suggested.
* Write a public update for the resident.
* **Pass to another body:** move it to that body's staff-only category, and
  the report is emailed to them. Example: a blocked drain that belongs to
  Yarmouk Water.
* **Rules:**
  * marking a report **fixed** needs an **"after" photo**;
  * **rejecting** a report needs a reason written for the resident.
* **Reports by phone or in person:** staff enter the report for the
  resident, choose the channel (phone call, or in person), and don't need a
  photo.
* Hide fake or abusive reports, by hand.

### 5.4 Dashboard and performance
* For a chosen period:
  * reports received;
  * first response time;
  * time to fix;
  * the share fixed within the time limit;
  * reports overdue now;
  * reports reopened;
  * supporters;
  * all of these by category and by channel.
* The **typical** time is the median: half took less, half took more.
* Downloads: a CSV file of every report, and a printable A4 summary in
  Arabic.

---

## 6. The rules for status and time

### 6.1 Statuses

| Internal name | English | Arabic | Type |
|---|---|---|---|
| confirmed | New | جديد | open |
| investigating | Under review | قيد المراجعة | open |
| in progress | Assigned | مُسند إلى فريق العمل | open |
| fixed | Fixed | تم الإصلاح | fixed |
| closed | Closed | مغلق | closed |
| not responsible | Rejected: not our responsibility | مرفوض: ليس من اختصاص الجهة | closed |
| duplicate | Rejected: duplicate | مرفوض: بلاغ مكرر | closed |
| unable to fix | Rejected: cannot be fixed | مرفوض: لا يمكن معالجته | closed |
| insufficient information | Rejected: not enough information | مرفوض: معلومات غير كافية | closed |

The normal path is: New → Under review → Assigned → Fixed → Closed.
"Unresolved" means one of the open statuses.

### 6.2 Time limits (per category, in calendar hours, editable by admin)

| Category | Hours |
|---|---|
| Potholes | 168 (7 days) |
| Drains | 72 (3 days) |
| Waste | 48 (2 days) |

### 6.3 The job that runs by itself (every hour)
* A report still open after its time limit is **overdue**: email the
  Coordinators of its body, once.
* A report still open at **1.5 × the time limit** is escalated: email the
  Supervisors, once.
* A report marked **fixed** closes by itself after **14 days**, unless the
  resident said the problem came back. Add the public note «أُغلق هذا البلاغ
  تلقائيًا: مضى على إصلاحه 14 يومًا ولم يُفد مقدّم البلاغ بعودة المشكلة.»
* Keep all these numbers as settings, not written into the code.

### 6.4 Data retention (to confirm with the municipality)
* Every night, remove names and contact details from fixed or closed
  reports **two years** after their last activity.
* Anonymise accounts unused for two years, after a warning email one month
  before.
* Write the same rule on the privacy page.

---

## 7. Area, map and language

### 7.1 The boundary
* Use the Irbid Qasabah District boundary (لواء قصبة إربد, about 242 km²)
  from OpenStreetMap until the municipality gives its **official** boundary.
* Store it as GeoJSON (longitude, latitude). Every new report must fall
  inside it.

### 7.2 Map
* Centre on Irbid city (about 32.556 N, 35.85 E).
* Address search returns only places near Irbid.

### 7.3 Arabic and right to left
* Arabic is the default. English lives on a separate address (for example
  `en.` before the domain), with a language switch in the footer.
* Set `lang="ar" dir="rtl"` on Arabic pages and `lang="en" dir="ltr"` on
  English ones. Mirror the whole layout: menus, arrows and form fields.
* **Check these, which went wrong for us:**
  * drop-down arrows must sit on the **left** in Arabic, or they cover the
    text;
  * numbers, dates, coordinates and email addresses inside Arabic text must
    be shown left to right (`<bdi dir="ltr">`), or they come out reversed;
  * every button and message must be translated, including small ones like
    the menu's «إغلاق».
* Keep all texts in translation files, never in the code.

### 7.4 Design
* **Phone first:**
  * large buttons, each at least 44 pixels high;
  * the type and answer tiles full width;
  * short pages.
* **Colours:** dark green `#00463c` for the brand, a lime colour to show a
  chosen answer, and a coral top strip.
* **Laptop:** the top menu has «تسجيل الدخول»، «كل البلاغات»، «التنبيهات
  المحلية»، «المساعدة». Check that **every menu link can be clicked on a
  wide screen**: our site name was once an invisible full-width block
  covering the menu.
* **Phone:** a «القائمة» button opens the menu.

---

## 8. Content to enter

### Bodies
| English | Arabic | Gets reports |
|---|---|---|
| Greater Irbid Municipality | بلدية إربد الكبرى | All reports from residents |
| Yarmouk Water Company | شركة مياه اليرموك | Drains, when staff pass them on |
| Public Works directorate | مديرية الأشغال العامة | Roads, when staff pass them on |
| Irbid Joint Services Council | مجلس الخدمات المشتركة | Waste, when staff pass them on |

### Categories
| Key | Arabic (shown) | GIM (public) | Staff-only, other body |
|---|---|---|---|
| pothole | حفرة | yes | Public Works |
| drain | مصارف | yes | Yarmouk Water |
| waste | نفايات | yes | Joint Services Council |

The real email addresses must come from the municipality.

### Questions (each answer is one tap)

**Pothole**
* How big is it? Small / Medium / Large (ما حجمها؟ صغيرة / متوسطة / كبيرة).
* Where is it? Middle of the road / Edge of the road / Pavement (أين هي؟ وسط
  الطريق / طرف الطريق / الرصيف).
* Is it dangerous for cars or people? Yes / No (هل هي خطرة على السيارات أو
  المشاة؟ نعم / لا).

**Waste**
* What kind of waste? Household rubbish / Building rubble / Furniture or
  large items / Other.
* How much? A little / A lot / Blocking the road or pavement.
* What about the bin? It is full / It is broken / It is missing / There is
  no bin here.

**Drain**
* What is the problem? Blocked / Cover broken or missing / Standing water /
  Bad smell.
* Is there water on the road? Yes / No.

Ask the municipality's teams to check these questions are the ones they
need.

### Ready-made staff replies (Arabic)

| Title | Status | Text |
|---|---|---|
| قيد المراجعة | Under review | شكرًا لبلاغك. وصل البلاغ إلى بلدية إربد الكبرى ويراجعه الفريق المختص الآن، وسنبلغك بأي تقدم. |
| تم تكليف فريق العمل | Assigned | تم تكليف الفريق المختص بمعالجة المشكلة، وسنبلغك عند الانتهاء منها. |
| تم الإصلاح | Fixed | تم إصلاح المشكلة، والصورة المرفقة تُظهر الموقع بعد الإصلاح. شكرًا لمساهمتك في تحسين حيّك. |
| تحويل إلى جهة أخرى | (any) | هذه المشكلة من اختصاص جهة أخرى، وقد حوّلنا البلاغ إليها وسنتابع معها ونبلغك بأي تقدم. |
| مرفوض: بلاغ مكرر | Duplicate | سبق الإبلاغ عن هذه المشكلة نفسها، وسنتابع العمل عليها في البلاغ الأصلي. يمكنك متابعته على الموقع والضغط على «أؤيد البلاغ». |
| مرفوض: معلومات غير كافية | Not enough information | لم نتمكن من تحديد مكان المشكلة أو طبيعتها من المعلومات المرسلة. نرجو إرسال بلاغ جديد مع تحديد الموقع بدقة على الخريطة وإرفاق صورة إن أمكن. |
| مرفوض: ليس من اختصاص الجهة | Not responsible | هذه المشكلة ليست من اختصاص بلدية إربد الكبرى ولا الجهات المرتبطة بالموقع. ننصح بالتواصل مع الجهة المختصة مباشرة. |
| مرفوض: لا يمكن معالجته | Cannot be fixed | درس الفريق المختص المشكلة ولا يمكن معالجتها حاليًا للسبب الآتي: |

### Pages
Help (FAQ), privacy and terms, in both languages. The privacy page must be
checked by the municipality's legal adviser against Jordan's Personal Data
Protection Law (No. 24 of 2023).

---

## 9. Privacy and security rules

* Never show a reporter's name, email or phone in public, in the official
  report, or in any export made for the public.
* Photos are not public until staff approve them. Remove the GPS location
  and other hidden data (EXIF) from photos before showing them. Let staff
  black out faces and number plates.
* Use HTTPS everywhere.
* Store passwords only as strong hashes (bcrypt or argon2).
* Protect every form that changes data with a CSRF token.
* Limit how often someone can send reports, sign-in emails or supports.
* Staff pages need sign-in and the right role, and staff see only their own
  body's private data.
* **Keep secrets out of the code**: email passwords, database passwords and
  keys go in a settings file that is never uploaded to GitHub.
* **Never send passwords in chat or email.**
* Host the server in Jordan.
* Keep an audit log of staff actions.

---

## 10. Running it

* **Server:**
  * Linux, in Jordan;
  * a domain name;
  * an HTTPS certificate (Let's Encrypt is free, and renew it
    automatically);
  * the firewall open only for ports 80 and 443.
* **Email:**
  * an SMTP account;
  * SPF and DKIM records in the domain's DNS;
  * check that a test email to Gmail shows SPF and DKIM as `PASS`.
* **Backups:**
  * every night, back up the database and the photos;
  * keep 14 days of backups;
  * keep a copy off the server;
  * **test that a restore works.**
* **Scheduled jobs:**
  * the hourly status job (section 6.3);
  * the nightly retention job (section 6.4);
  * the nightly backup.
* **For testing on a computer:** send all emails to a test inbox such as
  Mailpit, so no real person gets them.
* **Phones on the same Wi-Fi** can open the computer's address for a demo;
  real residents need the server.

---

## 11. Order of work

Build in this order, and check each step before going on.

1. **Basics.** Project, database, Arabic and English, right-to-left layout,
   home page, the map with the boundary.
   *Check:* the page reads right to left; a pin outside the boundary is
   refused.
2. **Reporting.** Category tiles, the questions, the required photo, sending
   without an account, the thank-you page with the number, title and details
   written automatically.
   *Check:* a full report on a phone takes under a minute, with no typing.
3. **Report pages and the city map.** Pins, the list, filters, the photo
   rules.
   *Check:* the sender sees their photo; another phone sees the "waiting"
   note.
4. **Sign-in** by email link, «بلاغاتي», email updates.
5. **Staff.** Roles, status changes with the fixed and rejection rules,
   templates, passing to other bodies by email, reports by phone, photo
   review with blacking out.
6. **Duplicates and support.** The 50 m check and the support button.
   *Check it on a phone as well as a laptop.*
7. **Time limits.** The hourly job: overdue, escalation, auto-close.
8. **Dashboard and the official report.** CSV, printable pages.
9. **Privacy and retention.** Privacy page, the nightly job, removing photo
   data.
10. **Server.** HTTPS, email, backups, then the go-live list (section 13).

---

## 12. Final checks (do them on a real phone and a laptop)

* [ ] Reporting a pothole with no account: pick «حفرة», tap the answers,
  add a photo, send. It shows a number, and the pin appears on the map.
* [ ] Sending with no photo is refused with «يرجى إضافة صورة للمشكلة.».
* [ ] A question left unanswered is refused with «يرجى اختيار إجابة.».
* [ ] A pin outside the district is refused.
* [ ] About 30 m from an open pothole, the "already reported?" step shows it
  with «أؤيد البلاغ – المشكلة قائمة». At 200 m it doesn't.
* [ ] Support counts once per browser and once per signed-in person; a
  second tap doesn't count.
* [ ] The photo is shown only to its sender until staff approve it, then to
  everyone.
* [ ] Staff cannot mark a report fixed without a photo, or reject one
  without a reason.
* [ ] Passing a drain to Yarmouk Water sends them an email.
* [ ] An overdue report emails the Coordinators, and at 1.5 × the limit the
  Supervisors. A fixed report closes itself after 14 days.
* [ ] The official report for a map area lists only that area's unresolved
  reports, with no names. The Excel file shows Arabic correctly.
* [ ] Every menu link works on a wide laptop screen and on a phone.
* [ ] No English is left on the Arabic pages, and no Arabic on the English
  ones.
* [ ] Emails arrive in the right language, with SPF and DKIM passing.
* [ ] The nightly backup restores correctly.

---

## 13. Still needed from the municipality

* The **official boundary**. The current one is from OpenStreetMap.
* The real **email address** for each category, for all four bodies.
* **Staff accounts** (names, emails, roles).
* Confirmation of the **site name** «بلّغ إربد» and of the **two-year**
  retention period.
* A **legal review** of the privacy page and terms.
* A **server in Jordan**.
* Confirmation that the **questions** suit their teams.
* Agreement that staff will **hide fake reports by hand**, since reports
  don't need an account.
