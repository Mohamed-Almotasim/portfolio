import 'package:flutter/widgets.dart';

/// The laboratory's Arabic, keyed by the English it replaces. The lab's
/// logic keeps working in English (log lines, leg labels, task names) and
/// widgets translate at the moment they show text, so a language change
/// never resets the race or loses the log. A string with no entry stays
/// in English; `test/automation_copy_test.dart` keeps the screens covered.
///
/// DRAFT: written for the owner's review (Phase 6C).
extension LabCopy on BuildContext {
  /// [en] in the bench's current language.
  String lab(String en) =>
      Localizations.localeOf(this).languageCode == 'ar' ? labArabic(en) : en;
}

/// [en] in Arabic: an exact entry, else the first template that matches
/// (its parts translated in turn), else [en] itself.
String labArabic(String en) {
  final exact = _ar[en];
  if (exact != null) return exact;
  for (final (pattern, ar) in _patterns) {
    final m = pattern.firstMatch(en);
    if (m == null) continue;
    return ar.replaceAllMapped(
      _slot,
      (s) => labArabic(m.group(int.parse(s[1]!) + 1)!),
    );
  }
  return en;
}

final _slot = RegExp(r'\{(\d)\}');

/// `{0}`, `{1}`… in the English become captures, in order.
final _patterns = [
  for (final MapEntry(:key, :value) in _templates.entries)
    (
      RegExp(
        '^${key.split(_slot).map(RegExp.escape).join('(.+?)')}\$',
        dotAll: true,
      ),
      value,
    ),
];

/// Templates: the slots must appear in the English in order 0, 1, 2…
const _templates = {
  'Waiting for the {0}': 'بانتظار {0}',
  'Connected: the {0} now flows from "{1}" to "{2}"':
      'تم التوصيل: {0} ينتقل الآن من «{1}» إلى «{2}»',
  '{0}: stays with a person, now inside the workflow':
      '{0}: يبقى مع شخص، لكنه صار داخل سير العمل',
  '{0}: handed to the workflow': '{0}: سُلّمت إلى سير العمل',
  '−{0} waiting, −{1} by hand. The approval still took {2}: a person decides.':
      '−{0} انتظار، −{1} عمل يدوي. الاعتماد ما زال يستغرق {2}: شخص يقرر.',
  'A tie: {0} units each.': 'تعادل: {0} وحدة لكل منهما.',
  'Car B wins by {0} units.': 'السيارة B تفوز بفارق {0} وحدة.',
  'Car A wins by {0} units.': 'السيارة A تفوز بفارق {0} وحدة.',
  'Previous run: A {0} · B {1}': 'الجولة السابقة: A {0} · B {1}',
  'Time {0} units': 'الوقت {0} وحدة',
  'Miniature delivery town: two vans race from the {0} to the {1}.':
      'بلدة توصيل مصغّرة: شاحنتان تتسابقان من {0} إلى {1}.',
  '{0} has delivered.': '{0} سلّمت الطرد.',
  '{0} waits at the starting line.': '{0} تنتظر عند خط البداية.',
  '{0} is driving.': '{0} في الطريق.',
  '{0} is stopped at {1}: {2}.': '{0} متوقفة عند {1}: {2}.',
  '{0} checkpoint. Show it in the process.': 'نقطة {0}. اعرضها في العملية.',
  'Unwire the {0} from {1} to {2}': 'افصل {0} من {1} إلى {2}',
  'Wire the {0} from {1} to {2}': 'وصّل {0} من {1} إلى {2}',
  'No automation page at {0}': 'لا توجد صفحة أتمتة في {0}',
  'Desk lamp: {0}': 'مصباح المكتب: {0}',
  // Last: it matches any line ending in units.
  '{0} units': '{0} وحدة',
};

const _ar = {
  // Bench fixtures and shell.
  'Automation laboratory': 'مختبر الأتمتة',
  'Automation Laboratory, back to the bench':
      'مختبر الأتمتة، العودة إلى طاولة العمل',
  'MA · Lab': 'MA · المختبر',
  'MA · Automation Laboratory': 'MA · مختبر الأتمتة',
  'Hire me: contact the engineer': 'وظّفني: تواصل مع المهندس',
  'Hire me': 'وظّفني',
  'Switch to Flutter Engineering': 'الانتقال إلى هندسة Flutter',
  'Switch to Automation Laboratory': 'الانتقال إلى مختبر الأتمتة',
  'Automation Lab': 'مختبر الأتمتة',

  // Console.
  'Same process. Who wins?': 'العملية نفسها. من يفوز؟',
  'Car B has your process. Race it.': 'السيارة B تعمل بعمليتك. ابدأ السباق.',
  'Wiring car B…': 'جارٍ توصيل السيارة B…',
  'Racing…': 'السباق جارٍ…',
  'Race again': 'سباق آخر',
  'Race': 'سباق',
  'Automate it': 'أتمِتها',
  'Back to the start': 'العودة إلى البداية',
  'Car A': 'السيارة A',
  'Car B': 'السيارة B',
  'u': 'و',

  // The race and the process.
  'At the starting line': 'عند خط البداية',
  'Delivered': 'تم التسليم',
  'a checkpoint': 'نقطة تفتيش',
  'Driving': 'في الطريق',
  'Driving to the customer': 'في الطريق إلى العميل',
  'A person decides': 'شخص يقرر',
  'Done by the workflow': 'أنجزه سير العمل',
  'Package delivery': 'توصيل طرد',
  'Warehouse': 'المستودع',
  'Customer': 'العميل',
  'warehouse': 'المستودع',
  'customer': 'العميل',
  'Enter the order': 'إدخال الطلب',
  'Order entry': 'إدخال الطلب',
  'Typing the order': 'يكتب الطلب',
  'Someone copies each order from an email into a spreadsheet.':
      'شخص ينسخ كل طلب من البريد إلى جدول بيانات.',
  'The order is captured from the shop the moment it arrives.':
      'يُلتقط الطلب من المتجر لحظة وصوله.',
  'Confirm payment': 'تأكيد الدفع',
  'Payment check': 'فحص الدفع',
  'Checking the bank': 'يراجع البنك',
  'Someone opens the bank account and looks for the transfer.':
      'شخص يفتح الحساب البنكي ويبحث عن التحويل.',
  'The payment provider confirms it. If confirmation never comes, the run '
          'pauses and asks a person.':
      'مزوّد الدفع يؤكده. وإن لم يصل التأكيد، يتوقف التشغيل ويسأل شخصًا.',
  'Approve large orders': 'اعتماد الطلبات الكبيرة',
  'Approval': 'الاعتماد',
  'Manager approving': 'المدير يعتمد',
  'A manager checks large orders before they leave.':
      'مدير يراجع الطلبات الكبيرة قبل خروجها.',
  'Large orders still wait for the manager. The workflow brings them the '
          'order and the payment, so the decision is quick.':
      'الطلبات الكبيرة ما زالت تنتظر المدير. يأتيه سير العمل بالطلب والدفع، '
      'فيكون القرار سريعًا.',
  'Book the courier': 'حجز شركة الشحن',
  'Courier booking': 'حجز الشحن',
  'Booking the courier': 'يحجز شركة الشحن',
  'Someone fills in the courier form and waits for a reply.':
      'شخص يملأ نموذج شركة الشحن وينتظر الرد.',
  'The courier is booked through its API with the address.':
      'تُحجز شركة الشحن عبر واجهتها البرمجية مع العنوان.',
  'Tell the customer': 'إبلاغ العميل',
  'Customer email': 'بريد العميل',
  'Writing the email': 'يكتب البريد',
  'Someone writes the same shipping email again.':
      'شخص يكتب رسالة الشحن نفسها من جديد.',
  'The customer gets the tracking link as soon as it exists.':
      'يصل العميلَ رابطُ التتبع فور توفّره.',
  'order details': 'تفاصيل الطلب',
  'paid order': 'الطلب المدفوع',
  'approved order': 'الطلب المعتمد',
  'tracking number': 'رقم التتبع',

  // Automate it, car B's log.
  'Nothing left to automate: every task is already in the workflow.':
      'لا شيء بقي للأتمتة: كل مهمة صارت في سير العمل.',
  'Examining the process…': 'جارٍ فحص العملية…',
  'Done. Car B now runs this workflow. Start the experiment to compare.':
      'تم. السيارة B تعمل الآن بسير العمل هذا. ابدأ التجربة للمقارنة.',

  // Process blueprint.
  'By hand': 'يدويًا',
  'Workflow': 'سير العمل',
  'Person': 'شخص',
  'Car B is here': 'السيارة B هنا',
  'passed by hand': 'يُمرَّر يدويًا',
  'not wired: B waits': 'غير موصول: B تنتظر',
  'tap to wire': 'اضغط للتوصيل',

  // Desk tools and panels.
  'Process': 'العملية',
  'Results': 'النتائج',
  'Projects': 'المشاريع',
  'Contact': 'التواصل',
  "Open the process blueprint: car B's workflow":
      'افتح مخطط العملية: سير عمل السيارة B',
  'Open the results receipt': 'افتح إيصال النتائج',
  'Open the project drawer': 'افتح درج المشاريع',
  'Contact the engineer': 'تواصل مع المهندس',
  "Process · car B's workflow": 'العملية · سير عمل السيارة B',
  'Wire car B for me': 'وصّل السيارة B عنّي',
  'Everything back to by hand': 'أعد كل شيء إلى اليدوي',
  'Close': 'إغلاق',
  'Closer': 'أقرب',
  'Back to bench': 'إلى الطاولة',
  'Bring the race closer': 'قرّب السباق',
  'Back to the bench': 'العودة إلى طاولة العمل',
  'Back to the race': 'العودة إلى السباق',
  'All projects': 'كل المشاريع',
  'What to send': 'ما الذي ترسله',
  'Bring one process you repeat →': 'أحضر عملية واحدة تكررها ←',
  'Simulated units, not measurements of a real business.':
      'وحدات محاكاة، لا قياسات من عمل حقيقي.',
  "Car B's tasks. Switch one, tap a gap to wire it, then race.":
      'مهام السيارة B. بدّل إحداها، واضغط على فجوة لتوصيلها، ثم ابدأ السباق.',
  'Race first.': 'ابدأ السباق أولًا.',
  'Nothing filed yet.': 'لا شيء في الأرشيف بعد.',
  'The automation projects are being built, and they go here when they '
          'are real. Until then, the race above is the working sample.':
      'مشاريع الأتمتة قيد البناء، وستوضع هنا حين تصبح حقيقية. حتى ذلك الحين، '
      'السباق أعلاه هو النموذج العامل.',
  'Bring one process you repeat. I will wire it.':
      'أحضر عملية واحدة تكررها، وسأتولى توصيلها.',

  // Results receipt.
  'Work by hand': 'عمل يدوي',
  'Waiting for hand-overs': 'انتظار التسليمات',
  'A person deciding': 'شخص يقرر',
  'NO RACE YET': 'لا سباق بعد',
  'LAB RECEIPT · SIMULATION': 'إيصال المختبر · محاكاة',
  'by hand': 'يدوي',
  'workflow': 'سير عمل',

  // The website's own workflow (Automate it).
  'Placing the parts of this page.': 'وضع أجزاء هذه الصفحة.',
  'Connecting what each part hands the next.':
      'توصيل ما يسلّمه كل جزء للذي يليه.',
  'One test pulse through the whole graph.':
      'نبضة اختبار واحدة عبر المخطط كله.',
  'Done. This page just ran its own workflow.':
      'تم. هذه الصفحة شغّلت سير عملها للتو.',
  'Experiment: two vans, the same package.': 'التجربة: شاحنتان، والطرد نفسه.',
  "Process: wiring car B's workflow.": 'العملية: توصيل سير عمل السيارة B.',
  'Execution: the race runs on the simulation.':
      'التنفيذ: السباق يجري على المحاكاة.',
  'Results: printed from the race that just ran.':
      'النتائج: مطبوعة من السباق الذي جرى للتو.',
  'Projects: the archive of real work.': 'المشاريع: أرشيف العمل الحقيقي.',
  'Contact: bring one process you repeat.': 'التواصل: أحضر عملية واحدة تكررها.',
  'placed': 'وُضعت',
  'connected': 'موصولة',
  'armed': 'جاهزة',
  'running': 'تعمل',
  'done': 'تمت',
  'Next': 'التالي',
  'Stop': 'إيقاف',
  'Replay': 'إعادة',
  'Explore:': 'استكشف:',
  'Experiment': 'التجربة',
  'Execution': 'التنفيذ',
  'Two vans, one package': 'شاحنتان وطرد واحد',
  "Car B's workflow": 'سير عمل السيارة B',
  'Run the race': 'شغّل السباق',
  'Print the receipt': 'اطبع الإيصال',
  'The archive': 'الأرشيف',
  'Bring a process': 'أحضر عملية',
  'question': 'سؤال',
  'timings': 'توقيتات',
  'evidence': 'دليل',
  'next step': 'خطوة تالية',

  // Automation pages.
  'Footer': 'التذييل',
  'Email': 'البريد الإلكتروني',
  'Automation Engineering': 'هندسة الأتمتة',
  'Flutter Engineering': 'هندسة Flutter',
  'Automation enquiry': 'استفسار عن الأتمتة',
  'Email about a workflow': 'راسلني عن سير عمل',
  'Open the project form': 'افتح نموذج المشروع',
  'Start with one process': 'ابدأ بعملية واحدة',
  'Describe a task your team repeats. I will map it as a workflow and tell '
          'you plainly whether automating it is worth doing.':
      'صِف مهمة يكررها فريقك. سأرسمها سيرَ عمل وأخبرك بوضوح إن كانت أتمتتها '
      'تستحق.',
  'Useful to include': 'من المفيد ذكره',
  'The process, in a few sentences': 'العملية، في بضع جمل',
  'The tools and systems it touches': 'الأدوات والأنظمة التي تمسّها',
  'How often it runs and who is involved today':
      'كم مرة تجري ومن يشارك فيها اليوم',
  'What must never happen without a person checking':
      'ما يجب ألا يحدث أبدًا دون مراجعة شخص',
  'Back to Automation': 'العودة إلى الأتمتة',
};
