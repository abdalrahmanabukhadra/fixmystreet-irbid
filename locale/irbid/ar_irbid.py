# -*- coding: utf-8 -*-
# Irbid cobrand: strings added by the cobrand, and overrides of core Arabic
# translations whose wording does not fit Jordan (mostly "council", which the
# core file translates as المجلس; here it is the municipality or the body
# responsible, الجهة المختصة).

T = {
    # ---- strings added by the Irbid cobrand
    'Enter a nearby street name, landmark or area': 'أدخل اسم شارع أو معلم أو منطقة قريبة',
    'That location is outside the pilot area. Please choose a spot inside the marked neighbourhood.': 'هذا الموقع خارج منطقة التجربة. يرجى اختيار مكان داخل حدود الحي المحدد.',
    'This site runs on the <a href="https://fixmystreet.org/">FixMyStreet Platform</a> by <a href="https://www.mysociety.org/">mySociety</a>.': 'يعمل هذا الموقع على <a href="https://fixmystreet.org/">منصة FixMyStreet</a> من تطوير <a href="https://www.mysociety.org/">mySociety</a>.',
    'It is free software under the GNU Affero General Public License: <a href="https://github.com/abdalrahmanabukhadra/fixmystreet-irbid">get the source code</a>.': 'وهو برنامج حر مرخّص بموجب رخصة غنو أفيرو العامة: <a href="https://github.com/abdalrahmanabukhadra/fixmystreet-irbid">احصل على الشيفرة المصدرية</a>.',

    # ---- overrides: council -> municipality / responsible body
    'Council ref:&nbsp;%s': 'رقم المرجع لدى الجهة:&nbsp;%s',
    'Council:': 'الجهة:',
    'Create reports/updates as the council': 'إنشاء بلاغات وتحديثات باسم الجهة المختصة',
    'Fixed - Council': 'تم الإصلاح (الجهة المختصة)',
    'Fixed - User': 'تم الإصلاح (حسب المواطن)',
    'Have you ever reported a problem to a council before, or is this your first time?': 'هل أبلغت البلدية عن مشكلة من قبل، أم هذه أول مرة؟',
    'If you submit a problem here the problem will <strong>not</strong> be reported to the council.': 'إذا أرسلت المشكلة هنا <strong>فلن</strong> تُبلَّغ بها الجهة المختصة.',
    'Invalid location. New location must be covered by the same council.': 'موقع غير صحيح. يجب أن يكون الموقع الجديد ضمن الجهة المختصة نفسها.',
    'It’s on its way to the council right now.': 'البلاغ في طريقه إلى الجهة المختصة الآن.',
    'No council selected': 'لم تُحدَّد جهة',
    'Not reported to council': 'لم يُرسل إلى الجهة المختصة',
    'Please note that updates are not sent to the council.': 'يرجى ملاحظة أن التحديثات تُنشر على الموقع ولا تُرسل إلى الجهة المختصة.',
    "Please say whether you've ever reported a problem to your council before": 'يرجى الإجابة: هل أبلغت البلدية عن مشكلة من قبل؟',
    'That location does not appear to be covered by a council; perhaps it is offshore or outside the country. Please try again.': 'لا يبدو أن هذا الموقع ضمن منطقة تغطيها الخدمة. يرجى المحاولة مرة أخرى.',
    'We send it to the council on your behalf': 'نرسله إلى الجهة المختصة نيابةً عنك',
    'council': 'الجهة المختصة',
    'the local council': 'البلدية',

    # ---- clearer wording for the main reporting flow
    'Report a problem': 'أبلغ عن مشكلة',
    'Report': 'إبلاغ',
    'Menu': 'القائمة',
    'Go': 'بحث',
    'Report, view, or discuss local problems': 'أبلغ عن مشكلات حيّك وتابعها',
    '(like graffiti, fly tipping, broken paving slabs, or street lighting)': '(مثل الحفر، ومصارف مياه الأمطار المسدودة، وتراكم النفايات)',
    'How to report a problem': 'كيف تبلغ عن مشكلة',
    'Enter a nearby UK postcode, or street name and area': 'أدخل اسم شارع أو معلم أو منطقة قريبة',
    'Locate the problem on a map of the area': 'حدد موقع المشكلة على الخريطة',
    'Enter details of the problem': 'أدخل تفاصيل المشكلة',
    'We send it to the council on your behalf': 'نرسله إلى الجهة المختصة نيابةً عنك',
    'Fixed': 'تم الإصلاح',
    'Open': 'جديد',
    'Closed': 'مغلق',
    # Strings wrapped in loc() by the Irbid i18n patch to core templates.
    'Open main navigation': 'افتح القائمة الرئيسية',
    'Close main navigation': 'أغلق القائمة الرئيسية',
    'pan up': 'تحريك للأعلى',
    'pan down': 'تحريك للأسفل',
    'pan left': 'تحريك لليسار',
    'pan right': 'تحريك لليمين',
    'zoom in': 'تكبير',
    'zoom out': 'تصغير',
    'zoom': 'تكبير',
    'Skip report tools': 'تخطَّ أدوات البلاغات',
    'Skip report tools at the bottom of the page and go to report filters': 'تخطَّ أدوات البلاغات في أسفل الصفحة وانتقل إلى عوامل التصفية',
    'Pagination': 'التنقل بين الصفحات',
    'Add a postcode or address. Alternatively, there is a geolocate button at the end of this form': 'أدخل عنوانًا أو اسم شارع، أو استخدم زر تحديد الموقع في نهاية النموذج',
    'hidden file upload': 'رفع ملف (مخفي)',
    'the pilot area': 'منطقة المشروع التجريبي',
    'Open menu to navigate this page content': 'افتح قائمة التنقل في محتوى هذه الصفحة',
    'Frequently asked questions': 'الأسئلة الشائعة',
    'View private reports': 'عرض البلاغات الخاصة',
    'Mark private reports': 'تعليم البلاغات كخاصة',
    'View the dashboard': 'عرض لوحة المتابعة',
    # Dashboard (core's Arabic for 'Date range' is wrong: it says 'Save changes').
    '<h2>Reports, Statistics and Actions for</h2> <h1>%s</h1>': '<h2>البلاغات والإحصاءات والإجراءات لـ</h2> <h1>%s</h1>',
    'Date range': 'الفترة الزمنية',
    'Group by:': 'التجميع حسب:',
    'Category and State': 'الفئة والحالة',
    'Device and Site': 'الجهاز والموقع',
    'Export as CSV': 'تصدير بصيغة CSV',
    'Group by %s': 'التجميع حسب %s',
    'Currently grouped by %s': 'مجمّعة حاليًا حسب %s',
    '-- Select --': '-- اختر --',
    # Core Arabic mistranslations.
    '%s currently does not accept reports from FixMyStreet.': 'لا تستقبل %s البلاغات من هذا الموقع حاليًا.',
    "Please provide some explanation as to why you're reopening this report": 'وضّح لماذا تعيد فتح هذا البلاغ',
    'Back to all reports': 'العودة إلى كل البلاغات',
}
