
# حالة مشروع CHALLENGE

آخر تحديث: 30 نوفمبر 2026 بعد إعادة فحص GitHub وVercel ومشروعَي Supabase ومطابقة Migrations للقراءة فقط.

## المستودع والتقنية
- المستودع: fatehmoh300-arch/Challenge، والفرع الافتراضي main.
- رأس main: 17c534106920c53547f72527ec2db8486245d7fa، آخره دمج توثيق README في PR #11.
- المكدس الفعلي: Next.js 16، React 19، TypeScript 5.9، Tailwind CSS 4، Supabase SSR/JS، PostgreSQL، Playwright، GitHub Actions وVercel.
- package-lock.json موجود بإصدار lockfile v3، لذلك تستخدم CI أمر npm ci.
- فرع PR #7 (`chore/professional-workspace-setup`) هو مسار التوثيق وبيئة العمل الجاري؛ رأسه عند بدء هذه الدفعة `322326234a4ad0857a269aac04f452320398b4a6`.
- تم إجراء تدقيق قراءة فقط عبر موصل Supabase على بيئة نشطة PostgreSQL 17.12.0.000، مع مراجعة 14 migration وامتيازات الجداول وRLS وAdvisors؛ التفاصيل في docs/SUPABASE_READ_ONLY_AUDIT.md. لم يتم تنفيذ أي SQL تغييري أو تطبيق migration. لم يتم التحقق مما إذا كانت البيئة المتصلة Production أو Preview.

## main والتحقق
- main ما زال يحمل النسخة الأولية ذات التحدي الثابت لشهر ديسمبر 2026. لا تعتبر ميزات تعدد التحديات موجودة على main قبل دمج PR #5 وسلسلة الإصلاحات التابعة له.
- فحوص جودة main وتشغيل Playwright E2E نجحت على commit 17c5341، run IDs: 46154674154 و46154674204.

## طلبات الدمج المفتوحة عند آخر فحص
| PR | الفرع إلى الهدف | الحالة | آخر رأس / الملاحظة |
|---|---|---|---|
| #5 | feat/challenge-platform-foundation إلى main | مفتوح، Draft، قابل للدمج تقنياً | الرأس 8c3cb17666e004f84a80f0d9159affefd946d4ac؛ تمت مزامنة main في merge commit، behind_by=0/ahead_by=68 وmergeable=true. حُلّ README، حُفظت روابط التوثيق وأزيل ادعاء اعتماد عتبات XP. Quality run 46165837430 وPlaywright E2E run 46165837432 نجحا، وVercel Preview Success. لم يُدمج إلى main. |
| #6 | fix/challenge-security-scoring-integrity إلى feat/challenge-platform-foundation | مفتوح، Draft، قابل للدمج تقنياً مع قاعدة PR #5 الحالية | الرأس `f17884771e1d86449ebd70491b9264bb27e5e284`؛ أضيفت اختبارات تعاقد أمني لـmigration 015، وأزيلت العلامة الدعائية الثابتة لديسمبر من شاشة الدخول مع اختبار انحدار. Quality push `46169179891` وPR `46169184023` نجحا، وPlaywright E2E PR `46169184010` نجح، وVercel Preview Success. migration 015 لم تُطبق ولم تختبر في PostgreSQL معزول. |
| #7 | chore/professional-workspace-setup إلى main | مفتوح، غير Draft، قابل للدمج تقنياً | الرأس عند بدء هذه الدفعة `322326234a4ad0857a269aac04f452320398b4a6`؛ Quality run `46166453481` وPlaywright E2E run `46166453472` كلاهما Success، وVercel status Success. لم يُدمج. |

## آخر دفعة عمل على PR #7
أُعيد تأسيس PR #7 على أحدث main دون تعديل main:
- أضيفت تعليمات العمل وسجل القرارات وحالة المشروع وخريطة البناء وسياق المنتج وبوابات الجودة.
- أضيف Node.js 22 وnpm run doctor وأمر npm run check.
- حُدث Quality workflow لاستخدام npm ci من lockfile الفعلي، ثم فحص البيئة والتدقيق الأمني واختبارات القواعد وTypeScript والبناء.
- حُدث README ليصف أن main ما زال النسخة القديمة وأن PR #5 وPR #6 لم يُدمجا.
- آخر commit قبل تحديث الحالة في هذه الدفعة كان `322326234a4ad0857a269aac04f452320398b4a6`، ورسائله توثيقية.
- على ذلك الرأس: Quality run `46166453481` نجح، وPlaywright E2E run `46166453472` نجح، وVercel status كان Success.
- نتائج CI المذكورة تخص الرأس السابق للتحديث التوثيقي الحالي؛ يجب فحص CI مجدداً على commit الحالة الناتج قبل اعتباره متحققاً.
- لم يتم تشغيل الاختبارات محلياً بصورة مستقلة في هذه الدفعة؛ النتائج أعلاه من GitHub Actions.

## حالة النشر
- Vercel Production الحالي READY ويخدم الفرع main على commit 17c534106920c53547f72527ec2db8486245d7fa (دمج PR #11). النطاقات المرتبطة بالمشروع: challenge-six-puce.vercel.app وchallenge-challenge16.vercel.app وchallenge-git-main-challenge16.vercel.app.
- Vercel Preview للفرع chore/professional-workspace-setup على الرأس `322326234a4ad0857a269aac04f452320398b4a6` أعاد status Success. لم يُنشر PR #7 إلى Production.
- إعداد Vercel العام يعرض Node 26.x، لكن سجل بناء Preview يثبت أن محرك Vercel اختار Node 22.x بسبب engines في package.json؛ لا حاجة إلى تغيير الإعداد الخارجي الآن.
- لا نملك دليلاً على أن مشروع Supabase الذي دُقق هو نفسه المُستخدم في متغيرات Vercel Production. إذا كان كذلك، فقاعدة البيانات تحتوي مخططاً أحدث من تطبيق Production الحالي؛ يجب تأكيد الارتباط قبل أي ترحيل أو نشر ميزة تعتمد عليه.

## مراجعة PR #6: ما تحقق وما بقي
تمت مراجعة أجزاء من migrations والواجهة والاختبارات:
- تضييق امتيازات جدول challenges، وحماية ربط التعليقات بالمنشور والتحدي، والفصل بين صلاحيات تعديل القواعد وإنهاء التحدي وأرشفته.
- سحب الكتابات المباشرة إلى challenge_members وhabits وطلبات الانضمام، مع إبقاء تدفقات الكتابة عبر RPC.
- مسارات الإنشاء وتحديث الأهداف ومراجعة طلبات الانضمام تستخدم RPC، وتسجيل الإنجازات يستخدم سياسات RLS بحسب المسارات التي تمت مراجعتها.
- يلزم اختبار الأدوار بحسابات منفصلة وعمليات Supabase الحية؛ نجاح CI أو محاكاة JWT داخل SQL لا يحل محل ذلك.

### فصل XP وفق D-019 — إصلاح الكود اجتاز CI، والتنفيذ على قاعدة البيانات لم يُختبر بعد
كان التعارض الأصلي أن refresh_user_achievements وget_my_progress تحسبان XP من SUM(habit_completions.points_awarded)، مع عتبات مستويات وشارة xp_500 غير معتمدة. وُثق ذلك في تعليق المراجعة 7241649200. أُضيف إلى PR #6 commit `b11520c` ثم ضُمّت قاعدة PR #5 المحدثة في merge commit `7b5e757`، وأضيف تشغيل E2E للفرع المتسلسل في commit `f043995`:
- جدول `user_xp_ledger` بدفتر مستقل وفريد لكل حدث ومستخدم، مع RLS وقراءة المالك فقط ومنع الكتابة المباشرة من أدوار API.
- تسجيل أحداث إكمال التحدي والإنجازات بحالة `pending_policy` دون مقدار XP رقمي.
- `get_my_progress` يجمع فقط قيم XP التي أصبحت `awarded` من الدفتر، ولا يجمع `points_awarded`.
- إزالة مستويات 0/100/300/700/1500/3000 وشارة `xp_500` من الواجهة والاختبار والتوثيق.
- استبدال الاختبار الذي كان يدّعي اعتماد العتبات باختبار فصل المصدر والصلاحيات وعدم وجود قيم غير معتمدة.
- أضيف migration `20261128172000_separate_general_xp_from_competition.sql` بعد الإصدارات الأربعة عشر الموجودة. هي غير مطبقة على قاعدة البيانات.
- أضيف `tests/xp-ledger-migration.test.mjs` لاختبار RLS/GRANT وidempotency ومنع منح XP غير المعتمد وفصل XP عن نقاط المنافسة. اجتاز الاختبار ضمن Quality CI على الرأس f178847.
- Quality CI على رأس الإصلاح الأصلي b11520c: push run 46165161809 وPR run 46165165502، وكلاهما Success.
- بعد المزامنة مع PR #5 على الرأس 7b5e757: push run 46165919523 وPR run 46165924831، وكلاهما Success وتشمل npm audit واختبارات القواعد وTypeScript وبناء الإنتاج.
- Vercel Preview على الرأس الحالي f043995 Success، لكنه لا يثبت توافق migration مع قاعدة البيانات الحية.
- Playwright E2E أصبح يعمل على PRs التي تستهدف main أو feat/challenge-platform-foundation. نجح على PR #6 عبر run 46166278033 بعد تحديث workflow.

تظل أوزان XP، عتبات المستويات، ومعايير الأهلية الدقيقة للحدث المعلّق بحاجة إلى قرار/مراجعة. تسجيل جميع عضويات التحدي كأحداث مرشحة لا يعني أن جميع الأعضاء سيحصلون على XP؛ الحدث لا يتحول إلى رصيد حتى اعتماد قواعد الأهلية والقيم.


### إزالة آخر علامة ثابتة لديسمبر من واجهة الفرع
- فحص فرع `fix/challenge-security-scoring-integrity` كشف بقاء banner ثابت `DECEMBER · 2026` و`31 يوماً` في `src/app/login/page.tsx` رغم مرونة صفحات التحديات الأخرى.
- استُبدل بمحتوى عام يعبّر عن تعدد مسارات التحديات، وأضيف `tests/no-fixed-period-regressions.test.mjs` لفحص صفحات الدخول والتهيئة ولوحة التحكم والتقويم والإحصائيات.
- التغيير على رأس `f17884771e1d86449ebd70491b9264bb27e5e284`، واجتاز Quality push `46169179891` وQuality PR `46169184023` وPlaywright E2E PR `46169184010`، كما أن Vercel Preview أعاد Success.
- نطاق E2E الحالي smoke checks للمسارات وعدم ظهور 500 وأخطاء runtime على الصفحة الرئيسية؛ لا يمثل اختبار قبول للمصادقة أو الأدوار الحية.

## تدقيق Supabase للقراءة فقط
تمت مراجعة البيئة النشطة عبر موصل Supabase. سجلها يحتوي 14 migration متوافقة مع تسلسل ترحيلات منصة التحديات والأمان. جميع جداول public وعددها 13 لديها RLS. جدول invitations لا يملك سياسات ولا امتيازات anon/authenticated المباشرة، لذا فهو مغلق افتراضياً. لم تُنفذ أي كتابة أو DDL أو migration. أظهر Advisor 22 تحذيراً لدوال SECURITY DEFINER قابلة لـauthenticated؛ الاستعلام المباشر أكد عدم وجود EXECUTE لـanon، وأن search_path مضبوط، لكن يلزم اختبار سلوكي مستقل لكل RPC. كما أن حماية كلمات المرور المسرّبة معطلة، وظهر 11 فهرساً غير مستخدم. راجع docs/SUPABASE_READ_ONLY_AUDIT.md.

## مقارنة المرفق مع المستودع
- فُحص `challenge-platform-1.zip` المرفق؛ الملفات مؤرخة في 27 نوفمبر 2026 وتحتوي لقطة أقدم من منصة التحديات المرنة.
- يتضمن المرفق نصوصاً وقواعد ثابتة لتحدي ديسمبر 2026، ولا يحتوي ملفات التوثيق الدائمة `AGENTS.md` و`DECISIONS.md` و`PROJECT_STATE.md` و`ROADMAP.md` أو إعدادات Playwright وبيئة العمل الموجودة في فروع GitHub الأحدث.
- لم تُنسخ ملفات المرفق إلى المستودع؛ المرجع التنفيذي هو GitHub، والمرفق محفوظ كمرجع تاريخي فقط.

## قيود ومخاطر قائمة
1. PR #6 مبني على PR #5؛ حافظ على ترتيب الاعتماد ومراجعة سلسلة migrations.
2. تقرير PR #6 يذكر أن دور الترحيل لم يستطع تعديل default ACL لمالكي postgres وsupabase_admin؛ يجب تدقيق GRANT لأي جدول أو دالة جديدة.
3. تحذير حماية كلمات المرور المسربة في Supabase Auth يحتاج معالجة إعداد خارجية؛ لا ترقِّ الخطة أو تفعّل خدمة مدفوعة بلا موافقة.
4. لا توجد نتيجة اختبار حمل موثوقة لنحو 50 مشاركاً.
5. الخصوصية الشاملة للملف الشخصي D-062، وPush، ورفع الصور، واختبار Android لم تثبت كوظائف مكتملة.
6. لم تُشغّل migrations أو SQL تغييري على البيئة المتصلة، ولم تُعدّل بيانات المستخدمين أو التحديات. لم يتم إثبات ما إذا كانت البيئة المتصلة Production أو Preview.

## آخر نقطة توقف مؤكدة
- `main` ما زال عند `17c534106920c53547f72527ec2db8486245d7fa`؛ لم يحدث دمج إلى main.
- PR #5 مفتوح وDraft إلى main، رأسه `8c3cb17666e004f84a80f0d9159affefd946d4ac`، ويظل أساس التغيير متعدد التحديات.
- PR #6 مفتوح وDraft وmergeable=true، وهدفه PR #5 (ليس main). الرأس الحالي `f17884771e1d86449ebd70491b9264bb27e5e284`.
- PR #6 على الرأس الحالي اجتاز Quality push run `46169179891`، Quality PR run `46169184023`، وPlaywright E2E PR run `46169184010`. Vercel Preview أعاد Success/Ready. تغطي فحوص E2E الحالية smoke routes فقط.
- PR #7 مفتوح وغير Draft إلى main. رأسه وقت تحديث الوثائق السابق `0646f61f29db487a1eeb5c08f945c08505d28310`؛ Quality `46168928473` وPlaywright `46168928522` وVercel Preview كلها Success. سيؤدي تحديث الحالة الحالي إلى commit جديد ويلزم فحص CI على رأس PR #7 الجديد.
- لم تُطبق migration 015 على Supabase ولم يُنفذ اختبار PostgreSQL معزول لها. لم يتم تعديل بيانات المستخدمين أو التحديات أو إعدادات Auth.
- لم تنفذ بعد اختبارات قبول بأكثر من حساب مستقل، أو اختبار Android، أو اختبار حمل موثوق لـ50 مشاركاً.

## المهمة التالية
1. استكمال مراجعة migration 015 ثم تشغيلها في PostgreSQL معزول عبر Supabase CLI/pgTAP؛ لا تطبقها على أي قاعدة مشتركة أو إنتاجية قبل موافقة صريحة.
2. إجراء اختبار أدوار بحسابات منفصلة للمالك والمساعد والمشرف والمشارك وغير العضو، مع اختبار الوصول الخاص والمنشورات والتعليقات.
3. التحقق من D-061 وD-062 وD-078 وD-079 في الواجهات وسياسات القراءة ودوال الخادم. خصوصاً أن خيار «للأصدقاء فقط» يحتاج نظام علاقات أصدقاء حقيقياً قبل اعتباره منفذاً.
4. إعادة تدقيق سلسلة migrations 001–015 وGRANT/default ACL قبل أي تطبيق خارج بيئة اختبار.
5. لا تدمج PR #5 أو #6 أو #7 إلى main دون موافقة، ولا تطبق migrations على قاعدة الإنتاج دون موافقة.


## استكمال 28 نوفمبر 2026 — الملف التنافسي الشخصي
- استُعيدت حالة GitHub مباشرة: `main` ما زال عند `17c534106920c53547f72527ec2db8486245d7fa`، وPR #5 و#6 و#7 ما زالت مفتوحة؛ لم يحدث دمج لأي منها في هذه الدفعة.
- أُنشئ PR #12 كفرع متسلسل فوق رأس PR #6، وليس فوق main: `feat/competitive-self-profile`، والرأس الحالي بعد إضافة إعدادات CI هو `d42950a0451f1ff51f71be572ecc14c01669daba`.
- PR #12 يضيف صفحة `/profile` خاصة بصاحب الحساب فقط. تعرض الاسم والصورة إن توفرت، مؤشرات التقدم وXP الممنوحة، الشارات، جوائز المراكز، وسجل تحديات الحساب مع دور العضوية وحالة التحدي.
- أُضيف رابط الصفحة إلى قائمة التنقل، واختبار عقد ساكن للصفحة، ومسارها إلى Playwright smoke checks.
- لم تُضف صفحة ملفات عامة أو عرض ملفات مستخدمين آخرين. القرار D-062 لا يزال غير منفذ؛ لا يوجد حتى الآن إثبات لنظام أصدقاء أو سياسات رؤية عامة/للأصدقاء/خاصة مطبقة على مستوى الخادم وقاعدة البيانات.
- عُدّلت فلاتر GitHub Actions في PR #12 لتسمح بتشغيل اختبارات الجودة وPlaywright على الفرع المتسلسل، لأن فلاتر الـworkflow السابقة لم تكن تشمل قاعدة PR #12.
- GitHub Actions بدأت التشغيل على الرأس `d42950a0451f1ff51f71be572ecc14c01669daba`: Quality run `46170746221` وPlaywright run `46170746205`. كانت حالة كليهما In progress عند آخر استعلام؛ لا تسجل نجاحهما قبل إعادة فحص النتيجة النهائية.
- Vercel أظهر حالة Pending أثناء إنشاء Preview؛ لا يُعتبر النشر جاهزاً قبل إعادة فحص الحالة.
- لا يوجد تنفيذ لأي migration أو SQL أو تغيير في حسابات المستخدمين/قاعدة البيانات ضمن هذه الدفعة.
- لا دمج إلى main، ولا إغلاق لأي PR. PR #12 بقي Draft ومبنياً على PR #6، الذي يعتمد على PR #5.

## نقطة الاستمرار التالية
1. تحقق من النتيجة النهائية لـQuality run `46170746221` وPlaywright run `46170746205`، وأصلح أي إخفاق على PR #12.
2. تحقق من Vercel Preview وmergeability، مع احترام تسلسل PR #5 ثم #6 ثم #12.
3. استكمل تدقيق D-061/D-062: لا تجعل الملف عاماً قبل تصميم وتنفيذ privacy levels وfriend relationships مع اختبار RLS بحسابين مستقلين.
4. بعد ذلك راجع D-078/D-079: نموذج المجموعات، الدعوات الجماعية، وصفحة المجموعة الأساسية.
5. لا تطبق migration 015 على أي قاعدة مشتركة أو إنتاجية دون موافقة صريحة؛ لا تزال بحاجة إلى تحقق PostgreSQL معزول.


### نتائج التحقق النهائية للملف الشخصي — 28 نوفمبر 2026
تم استكمال التشغيلات التي كانت قيد التنفيذ على رأس PR #12 `d42950a0451f1ff51f71be572ecc14c01669daba`:
- Quality run `46170750988`: Success. اجتاز npm audit، واختبارات `npm run test:rules` (بما فيها اختبار عقد صفحة الملف الشخصي)، وTypeScript، وبناء الإنتاج.
- Playwright run `46170746205`: Success.
- Playwright run `46170751017`: Success.
- Vercel Preview status على commit نفسه: Success، والرابط: https://vercel.com/challenge16/challenge/DX9s4xDfGLvUEkm4JCACLMmrq5n6
- PR #12 حالته Open/Draft وmergeable=true وmergeable_state=clean، وهدفه PR #6؛ لم يدمج.
- PR #7 جرى تحديث ملفي الحالة والخريطة فيه. آخر رأس موثق وقت هذا التحديث هو `d19d9a394d0e3436f4c4e354ebe91491d19e213a`، وما تزال Quality/Playwright له قيد التشغيل عند آخر فحص؛ لا تفترض نجاحها قبل التحقق.
- لم يتم تشغيل اختبار قبول بحسابات حقيقية متعددة، أو اختبار Android، أو اختبار سعة 50 مشاركاً. لا يغيّر نجاح CI هذه القيود.


## استعادة تنفيذية محدثة — 28 نوفمبر 2026

هذا القسم أحدث من اللقطات التاريخية السابقة في الملف، وهو المرجع الحالي عند وجود اختلاف.

### حالة المستودع والفروع

آخر `main`: `17c534106920c53547f72527ec2db8486245d7fa`، ولم يتغير في هذه الدفعة. فروع GitHub الحالية وعددها 11:

| الفرع | آخر Commit |
|---|---|
| audit/product-gap-2026-11-27 | `386243c10a84a4798378f3b4f9798235abcdaf14` — تدقيق فجوات المنتج |
| chore/ci-playwright-setup | `2b97c088e101007a24bea397f88c1ab1dc39dc6c` — إعداد Playwright وCI |
| chore/professional-workspace-setup | `54f1af6b9edc4b4cd841ca4f4b6f5090cc753f84` — التوثيق وبيئة العمل |
| feat/challenge-platform-foundation | `8c3cb17666e004f84a80f0d9159affefd946d4ac` — أساس تعدد التحديات |
| feat/competitive-self-profile | `703df2d1e659d2c5ca2c1bcc7b54de31a3e2e8c8` — الملف الشخصي الذاتي، متزامن مع رأس PR #6 الحالي |
| feat/flexible-challenges-progression | `f9e8275c56418bac098f46eb5e5396c01fb6ad2c` — إصلاح أرشفة التحديات المكتملة |
| feature/challenge-platform-v1 | `0db94ec074286fa1e41fea9321a6857cfefaad8d` — تحديث تقرير التنفيذ |
| fix/challenge-security-scoring-integrity | `b896df6319b522d50ef255b575714ffca04c2eac` — اختبارات عقود الأدوار والأمان |
| fix/scoring-security-regressions | `67e84c62f68d11c50dd1e9599d1524b318994f28` — تحديث حالة الإصلاحات وملاحظات migrations |
| fix/supabase-advisor-hardening | `eada4f9bd513d9cb7edcd7c552c17692fdd4ba13` — توثيق تقوية Advisor |
| main | `17c534106920c53547f72527ec2db8486245d7fa` |

### طلبات الدمج المفتوحة — الحالة الفعلية

| PR | الحالة | الفرع الأساسي | الرأس | العلاقات |
|---|---|---|---|---|
| #5 | Open / Draft / mergeable | main | `8c3cb17666e004f84a80f0d9159affefd946d4ac` | أساس PR #6 |
| #6 | Open / Draft / mergeable | feat/challenge-platform-foundation | `b896df6319b522d50ef255b575714ffca04c2eac` | يعتمد على #5 |
| #7 | Open / Ready for review / mergeable | main | `54f1af6b9edc4b4cd841ca4f4b6f5090cc753f84` | توثيق مستقل |
| #12 | Open / Draft / mergeable | fix/challenge-security-scoring-integrity | `703df2d1e659d2c5ca2c1bcc7b54de31a3e2e8c8` | يعتمد على #6؛ تمت مزامنته عبر merge commit ذي الوالدين #6 وPR #12. compare: ahead 3 / behind 0 |

لم يُدمج أي PR إلى main. رأس PR #12 السابق `d42950a` كان متباعداً عن رأس PR #6 الجديد؛ جرى دمج تاريخ الفرع الأساسي داخل فرع PR #12 بإنشاء commit `703df2d`، دون دمج PR نفسه. أصبح PR #12 متقدماً بثلاثة commits عن PR #6 ولا يتأخر عنه.

### الاختبارات بعد إضافة عقود الأمان

في PR #6 أُضيف `tests/role-security-contract.test.mjs`، وهي عشرة اختبارات ساكنة لقيود الأدوار والهويات والعضوية والطلبات والتعليقات ودفتر XP. فشل التشغيل الأول في assertion واحد بسبب اختلاف شكل COALESCE في SQL، وتم تصحيح regex في commit `b896df6`.

على رأس PR #6 الحالي:
- Quality run `46171903672`: Success؛ 46/46 اختبار قواعد، npm audit دون ثغرات عالية، TypeScript Success، وProduction Build Success.
- Playwright run `46171903661`: Success؛ 9/9 smoke checks.
- Vercel Preview status: Success على `https://vercel.com/challenge16/challenge/2jgkzWiUJakUNhsL8U5AdzcFEL9K`.
- هذه اختبارات ساكنة وsmoke فقط. لم تُنفذ اختبارات PostgreSQL أو اختبار حسابات مستقلة.

بعد مزامنة PR #12 إلى الرأس `703df2d`:
- Quality run `46172086343` وPlaywright run `46172086317` كانا In progress عند آخر قراءة.
- Vercel Preview status أعاد Success. أعد التحقق من نتيجتي Actions قبل اعتبار PR #12 متحققاً على رأسه الجديد.

### تدقيق أحدث للخصوصية والمجموعات

- جدول `profiles` في قاعدة البيانات الحية يحوي فقط `id`, `display_name`, `avatar_url`, `created_at`, `updated_at`. سياسة القراءة تسمح لصاحب الملف أو للمستخدم الذي يشاركه تحدياً. لا يوجد نموذج صداقة، وهذا لا ينفذ مستويات D-062 (عام/أصدقاء/خاص).
- PR #12 يقدم صفحة حساب ذاتية فقط؛ لا توجد صفحة ملف عام لمستخدم آخر. لا يجوز توسيع القراءة إلى مستخدمين آخرين قبل سياسات D-062.
- لا توجد جداول مجموعات أو عضويات مجموعات أو علاقات أصدقاء. `challenge_members` يخص التحديات فقط، و`invitations` تحوي `challenge_id` وليس `group_id`. لذا D-078 وD-079 غير منفذين، ولا توجد بعد قاعدة بيانات أو واجهة يمكن التحقق منها لهذه القرارات.
- Migration 015 `20261128172000_separate_general_xp_from_competition.sql` غير موجودة في سجل Supabase الحي؛ `user_xp_ledger` غير موجود. جميع 14 migrations السابقة مسجلة. لم نطبق أي SQL تغييري.
- آخر Advisor أظهر تحذير 22 دالة SECURITY DEFINER قابلة لـauthenticated، من دون EXECUTE لـanon في نتائج الفحص، وتنبيه leaked-password protection معطل. تمت مراجعة مجموعة من دوال RPC الحساسة ووجدنا checks وsearch_path، لكن يلزم إتمام الاختبار السلوكي.
- لم تتوفر في بيئة التنفيذ أدوات `psql` أو `postgres/initdb` أو Docker أو Supabase CLI. لم ننشئ فرع قاعدة بيانات أو مشروعاً جديداً. لم تُنفذ اختبارات PostgreSQL المعزولة أو اختبارات القبول بحسابات حقيقية.

### آخر ما تم تنفيذه في هذه الدفعة

1. إضافة عشرة اختبارات عقود أمان ساكنة إلى PR #6 وإصلاح assertion حتى نجح CI.
2. إعادة مزامنة فرع PR #12 مع أساس PR #6 الجديد، مع الحفاظ على التغييرات الستة الخاصة بالملف الشخصي وCI.
3. إضافة `docs/SECURITY_TEST_MATRIX.md` إلى فرع PR #7؛ يفصل الاختبار الساكن عن فحص DB الحي واختبارات PostgreSQL وقبول الحسابات المتعددة، ويسجل فجوات D-062 وD-078/D-079.
4. لا تغييرات على main، ولا دمج PR، ولا DDL/DML أو migrations في Supabase، ولا تغييرات Auth أو بيانات.

### الخطوة التالية

- انتظر نتائج Quality وPlaywright النهائية على PR #12 commit `703df2d` ثم أصلح أي إخفاق.
- نفذ الخطوة التالية المستقلة في D-062 بعد حسم تعريف علاقة الأصدقاء؛ لا تخمن نموذج صداقة نيابة عن صاحب المنتج.
- ابدأ تصميم D-078/D-079 بعد حسم ما إذا كانت المجموعة كياناً مستقلاً وعضويتها منفصلة عن عضوية التحدي.
- أبقِ migration 015 غير مطبقة حتى يتوفر PostgreSQL معزول دون تكاليف غير معتمدة، وتبقى أي قاعدة مشتركة خارج نطاق التطبيق دون موافقة صريحة.


## استكمال تنفيذي — اختبار PostgreSQL معزول ومزامنة PR #12 — 28 نوفمبر 2026

### أحدث حالة الفروع وطلبات الدمج

- `main` لا يزال `17c534106920c53547f72527ec2db8486245d7fa`. لم يُكتب إليه ولم يُدمج أي PR.
- PR #5 مفتوح Draft إلى main، الرأس `8c3cb17666e004f84a80f0d9159affefd946d4ac`، mergeable=true.
- PR #6 مفتوح Draft إلى `feat/challenge-platform-foundation`، الرأس `a15c41cf10a38c05e18f229796d91088f2a3f9a7`، mergeable=true. يحتوي الآن على اختبارات PostgreSQL المعزولة وترقية صلاحيات الملف الشخصي 016.
- PR #12 مفتوح Draft إلى PR #6، الرأس `da41824619387bfe53d7a82c3d464f975f9ff258`. أُعيدت مزامنته مع رأس PR #6 عبر merge commit ذي والدين، وصار المقارنة مع PR #6: ahead 6 / behind 0، وmergeable=true. لا يتأخر عن قاعدة PR #6.
- PR #7 مفتوح Ready for review إلى main، الرأس `d84ccee6270daa5c2614c36fa77bc7e24092b033`، مستقل عن سلسلة #5/#6/#12.
- لم يتم أي دمج إلى main، ولم نغيّر حالة Draft لأي من PR #5/#6/#12.

### اختبار PostgreSQL الحقيقي في CI المعزول

أُضيفت بيئة PostgreSQL 17 مؤقتة ضمن GitHub Actions لفرع PR #6، وليست مشروع Supabase أو قاعدة مشتركة أو خدمة دائمة مدفوعة.

الملفات المضافة/المعدلة في PR #6:
- `tests/postgres/run.sh`: يهيئ قاعدة فارغة، ويُنشئ الحد الأدنى من كائنات توافق Supabase Auth (schema auth، جدول auth.users، ودالة auth.uid)، ثم يطبق كل migrations الموجودة بالفرع حسب ترتيب أسمائها.
- `tests/postgres/security-integration.sql`: يجهز خمس هويات اختبار، ثم ينفذ عمليات فعلية داخل PostgreSQL باستخدام دور authenticated مع JWT subject مستقل لكل مستخدم. تشمل مالك التحدي، مساعداً بصلاحيات مفوضة جزئياً، مشرفاً، مشاركاً، وغير عضو.
- `package.json`: أضيف أمر `npm run test:postgres`.
- `.github/workflows/quality-checks.yml`: أضيفت خدمة PostgreSQL 17 مؤقتة وتشغيل التكامل قبل تثبيت حزم التطبيق وفحوص الجودة.
- `supabase/migrations/20261128183000_harden_profile_column_privileges.sql`: migration 016، تسحب INSERT/DELETE/UPDATE العام عن profiles ثم تمنح authenticated تحديث `display_name` فقط.
- `tests/role-security-contract.test.mjs`: اختبارات عقود ساكنة لدوال الصلاحيات والسياسات والـGRANT.

على رأس PR #6 الحالي `a15c41c`، شغّل GitHub Actions الاختبارات التالية ونجحت:
- Quality run `46173684460`: Success.
- Playwright run `46173684406`: Success، 9/9 smoke checks.
- خطوة PostgreSQL المعزولة نجحت: طُبقت migrations 001–016 على قاعدة PostgreSQL 17 فارغة، ثم نجحت سيناريوهات التفويض والخصوصية وسلامة التسجيل والنقاط. سجل التشغيل يحتوي العبارة `PASS: isolated PostgreSQL migration and authorization integration tests`.
- `npm run test:rules`: 54/54 ناجحة.
- `npm audit --audit-level=high`: صفر ثغرات في التقرير.
- TypeScript check وProduction build: Success.
- Vercel Preview: Success على commit نفسه، رابط فحص النشر `https://vercel.com/challenge16/challenge/9PTk67Si9mSEp7G4SBhWCmsgJ8uA`.

حدود هذا الاختبار: البيئة تستخدم PostgreSQL 17 حقيقياً مع طبقة Auth توافقية مصغرة، وليست نسخة كاملة من كل خدمات Supabase. الاختبار سلوكي واقعي لقيود PostgreSQL وRLS وGRANT وRPCs ضمن هذا المخطط، لكنه لا يستبدل اختبار Auth الحقيقي، Storage، Data API، أو اختبار قبول Android. كما أنه لم يغير أي قاعدة Supabase حية.

### ما غطته اختبارات الأدوار المعزولة

- المالك يستطيع تعيين أدوار وصلاحيات المساعدين، وتحديث اسمه الظاهر وحقلي القراءة المسموح بهما فقط؛ لا يستطيع تعديل حالة التحدي أو عنوانه مباشرة عبر UPDATE الجدولي.
- المساعد نفذ manage_rules وmanage_join_requests المفوضتين، لكنه لم يستطع منح نفسه أو لغيره صلاحيات، أو إنهاء التحدي، أو إزالة مشارك دون manage_members، أو حذف منشور دون moderate_posts.
- المشرف نفذ moderate_posts، ولم يحصل على صلاحيات تعديل القواعد أو إدارة الأعضاء أو إنهاء التحدي بمجرد كون دوره moderator، ولم ينشر إعلاناً رسمياً دون publish_posts.
- المشارك لم يستطع تعديل القواعد أو عضويات التحدي أو تعريف الهدف أو تزوير user_id في سجلات الإنجاز أو كتابة طلب انضمام موافق عليه أو منح نفسه XP.
- Trigger نقاط الإنجاز استبدل قيمة `points_awarded` المرسلة من العميل بالقيمة المحددة للهدف؛ محاولة تعديل النقاط لاحقاً مرفوضة، وطلب الإنجاز المكرر لم ينشئ صفاً ثانياً.
- غير العضو لم يستطع قراءة تحدٍّ خاص أو منشوراته أو ملف شخص لا يشاركه تحدياً، ولم يستطع استخدام RPC قائمة الأعضاء أو لوحة الترتيب الخاصة بذلك التحدي.
- اختبار التعليق بين منشور وتحدٍّ مختلف رُفض، والتعليق الصحيح في نفس التحدي قُبل.
- اختبار دفتر XP أثبت إنشاء حدث واحد لكل عضو بعد اكتمال التحدي، مع بقائه `pending_policy` دون مبلغ XP؛ التكرار لم ينشئ أحداثاً إضافية، والرصيد العام بقي صفراً لأن القيم غير معتمدة.

### وضع migrations والبيئة الحية

- المشروع الحي الذي تم فحصه قراءة فقط ما زال مسجلاً 14 migration فقط. Migration 015 الخاصة بدفتر XP وmigration 016 الخاصة بامتيازات profiles موجودتان في فرع PR #6، ولم تطبقا على Supabase الحية.
- لا يوجد تأكيد هل مشروع Supabase المتصل Production أم Preview، لذلك يستمر حظر أي كتابة أو ترحيل عليه دون موافقة صريحة.
- اختبار GitHub Actions أنشأ قاعدة PostgreSQL مؤقتة مستقلة ثم أنهى الخدمة بعد نجاح الوظيفة؛ لم ننشئ مشروع Supabase أو فرع قاعدة مدفوعاً.
- إعداد leaked-password protection في Supabase Auth ما زال دون تغيير.

### مزامنة الملف الشخصي

- أُعيد تأسيس فرع PR #12 فوق الرأس الجديد لPR #6 من خلال merge commit `da41824619387bfe53d7a82c3d464f975f9ff258`، مع الاحتفاظ بملفات الملف الشخصي الستة الخاصة بالميزة.
- compare الحالي: PR #12 ahead 6 / behind 0 مقارنة برأس PR #6، وmergeable=true.
- Quality وPlaywright وVercel الخاصة برأس PR #12 الجديد بدأت بعد المزامنة؛ لم تكن نتائجها النهائية متاحة عند آخر تحقق. لا تسجل نجاحها قبل إعادة الفحص.

### الخطوة التالية

1. إعادة فحص CI وVercel على رأس PR #12 `da418246`، وإصلاح أي فشل قبل اعتبار الميزة متحققة.
2. إبقاء #5 أساساً غير مدمج حتى يراجع صاحبه ترتيب الدمج؛ لا دمج تلقائي.
3. مواصلة مراجعة D-062: العلاقة بين الأصدقاء غير محددة بعد، وبيانات لوحة الترتيب أوسع من الملف الشخصي الذاتي. يلزم قرار منتج قبل تغيير نطاق ظهور هذه البيانات.
4. مواصلة D-078/D-079 بعد حسم أن المجموعة كيان مستقل عن التحدي، لأن نموذج المجموعة غير موجود في قاعدة البيانات.
5. لا تطبق migration 015 أو 016 على أي قاعدة مشتركة أو إنتاجية دون موافقة صريحة.


## تحقق ختامي للدفعة — 28 نوفمبر 2026، بعد إضافة اختبار anon وSECURITY DEFINER

### أحدث رؤوس GitHub

- `main`: `17c534106920c53547f72527ec2db8486245d7fa`، لم يتغير.
- PR #5: Open / Draft / mergeable؛ `feat/challenge-platform-foundation → main`؛ الرأس `8c3cb17666e004f84a80f0d9159affefd946d4ac`.
- PR #6: Open / Draft / mergeable؛ `fix/challenge-security-scoring-integrity → feat/challenge-platform-foundation`؛ الرأس `931b97d059754cee0e0b30252275268d3c607b22`.
- PR #12: Open / Draft / mergeable؛ `feat/competitive-self-profile → fix/challenge-security-scoring-integrity`؛ الرأس `f12d1407d6cd5e6a4f287c9558e1deadbf34ea73`. مقارنة الرأس مع PR #6: ahead 8 / behind 0.
- PR #7: Open / Ready for review / mergeable؛ `chore/professional-workspace-setup → main`؛ الرأس `b4e89727f83a8a2898aa956fe40172db3bb9d23f`.
- لم يُدمج أي PR إلى main، ولا تزال PR #5/#6/#12 مسودات.

### تعزيز الاختبار الأمني الإضافي

أضيف إلى `tests/postgres/security-integration.sql`:
- فحص كتالوج PostgreSQL لكل دوال SECURITY DEFINER في public: لا يسمح لأي منها بالتنفيذ من anon/PUBLIC، وكل دالة لها `search_path` مثبت.
- جلسة منفصلة بدور `anon`: لا تقرأ أي تحدٍّ خاص، ولا تستطيع استدعاء RPC لوحة الترتيب المحمي للمستخدمين المسجلين.
- تم تشغيل هذا التحديث على PR #6 وعلى PR #12، واجتازا خطوة PostgreSQL.

نتائج PR #6 head `931b97d`:
- Quality run `46174200117`: Success.
- Playwright run `46174200121`: Success.
- خطوة PostgreSQL المعزولة: Success، مع فحص anon وSECURITY DEFINER.
- 54/54 اختبار قواعد، npm audit صفر ثغرات عالية، TypeScript وProduction build Success.
- Vercel Preview Success.

نتائج PR #12 head `f12d140` بعد إصلاح workflow:
- Quality run `46174316356`: Success.
- Playwright run `46174316330`: Success.
- خطوة PostgreSQL المعزولة: Success؛ اختبار قواعد 56/56؛ npm audit صفر ثغرات عالية؛ TypeScript وProduction build Success.
- Playwright: 10/10 smoke checks (يشمل صفحة الملف الشخصي الذاتية).
- Vercel Preview Success.
- اكتُشف أثناء المراجعة أن نسخ workflow القديم إلى فرع PR #12 كان قد أسقط خدمة PostgreSQL من Quality CI. تم تصحيح `.github/workflows/quality-checks.yml` على فرع PR #12 ليرث PostgreSQL 17 المعزول من PR #6 مع الاحتفاظ بمحفز فرع الملف الشخصي. التحقق على الرأس f12d يثبت أن خطوة PostgreSQL عادت ونجحت. لا تعتمد على نتائج الرأس السابق `da418` وحدها بعد هذا التصحيح.

نتائج PR #7 head `b4e8972`:
- Quality run `46173960247`: Success، 11/11 اختبارات، npm audit صفر ثغرات عالية، TypeScript وProduction build Success.
- Playwright run `46173960180`: Success، 9/9 smoke checks.
- Vercel Preview Success.

### الحدود الحالية

- نجاح PostgreSQL هنا خاص بقاعدة CI مؤقتة مع fixture توافقية صغيرة لـSupabase Auth. لم تُطبق migrations 015 أو 016 على مشروع Supabase الحي الذي لا يزال يسجل 14 migration.
- هذا لا يثبت تكامل Storage/Auth المستضاف، ولا اختبار Android أو أداء 50 مشاركاً.
- D-062 ما زال ينتظر تعريف نموذج الصداقة وحدود ظهور مؤشرات المنافسة في leaderboard.
- D-078/D-079 ما زالا ينتظران تحديد نموذج المجموعة المستقل؛ لا يوجد جدول أو واجهة مجموعة في القاعدة الحالية.
- لم يتم دمج PR #5 أو #6 أو #7 أو #12، ولم يتغير نظام المصادقة أو بيانات المستخدمين.


## لقطة الحالة الأحدث — 28 نوفمبر 2026، بعد اكتمال فحوص كل PRs

هذه اللقطة تغلب أي رأس قديم مذكور في المقاطع التاريخية السابقة من هذا الملف.

| PR | الفرع الأساسي | الرأس الحالي | الحالة | Actions / Vercel |
|---|---|---|---|---|
| #5 | main | 8c3cb17666e004f84a80f0d9159affefd946d4ac | Open / Draft / mergeable | Quality 46165837430 Success؛ Playwright 46165837432 Success؛ Vercel Success |
| #6 | feat/challenge-platform-foundation | 931b97d059754cee0e0b30252275268d3c607b22 | Open / Draft / mergeable | Quality 46174200117 Success؛ Playwright 46174200121 Success؛ Vercel Success |
| #7 | main | b23a435617612adc2a68a8ee4d46dd310042f82e | Open / Ready for review / mergeable | Quality 46174498796 Success؛ Playwright 46174498795 Success؛ Vercel Success |
| #12 | fix/challenge-security-scoring-integrity | f12d1407d6cd5e6a4f287c9558e1deadbf34ea73 | Open / Draft / mergeable | Quality 46174316356 Success؛ Playwright 46174316330 Success؛ Vercel Success |

الرأس الحالي لـmain ما زال 17c534106920c53547f72527ec2db8486245d7fa. لم يدمج أي PR.

### أهم نتيجة أمان مؤكدة

- تم تطبيق migrations 001–016 على PostgreSQL 17 مؤقت داخل GitHub Actions، وليس على Supabase المستضافة.
- اختبارات PostgreSQL أكدت رفض وصول anon إلى RPCs المحمية، وعدم وجود SECURITY DEFINER في public يسمح لـanon/PUBLIC بالتنفيذ، وأن search_path مثبت.
- اختبارات الأدوار والبيانات وRLS نجحت على PR #6 وPR #12.
- Quality على PR #6: 54/54 tests، وعلى PR #12: 56/56 tests. npm audit أظهر صفر ثغرات عالية، وTypeScript/Production build نجحا.
- Playwright: PR #5 9/9، PR #6 9/9، PR #7 9/9، PR #12 10/10. هذه smoke checks فقط وليست اختبار قبول شامل.
- migration 015 و016 لا تزالان غير مطبقتين على Supabase الحية؛ سجلها الحالي 14 migration فقط.

### مزامنة PR #12

- فرع الملف الشخصي يتقدم على رأس PR #6 بثمانية commits ولا يتأخر عنه: ahead 8 / behind 0.
- أعيد تصحيح Quality workflow في PR #12 للاحتفاظ بخدمة PostgreSQL 17 المعزولة. التشغيلات الخضراء المذكورة أعلاه تضمنت خطوة PostgreSQL بنجاح، لا مجرد قواعد وTypeScript.
- يبقى PR #12 Draft لأن الخصوصية D-062 غير مكتملة، ولأن القبول بحسابات تطبيق حقيقية ورفع الصور لم يكتمل.

### الحواجز التي تحتاج قراراً

- D-062: لا يوجد نموذج أصدقاء. يلزم تحديد هل الصداقة متبادلة بطلب وقبول أم متابعة أحادية الاتجاه، مع تحديد ما الذي يبقى ظاهراً في leaderboard عندما يكون الملف خاصاً.
- D-078/D-079: لا يوجد نموذج مجموعة أو عضويات أو أدوار أو دعوات جماعية. يلزم تحديد ما إذا كانت المجموعة كياناً مستقلاً عن التحدي قبل بناء مخططها.
- لا يوجد Android acceptance أو اختبار حمل موثوق لنحو 50 مشاركاً.
- لا تطبق migrations 015/016 على Supabase الحية ولا تدمج أي PR دون موافقة صريحة.


## 最新 استعادة نهائية — 28 نوفمبر 2026 (بعد توسيع اختبارات الخصوصية)

| PR | الهدف | HEAD | الحالة | التحقق |
|---|---|---|---|---|
| #5 | main | 8c3cb17666e004f84a80f0d9159affefd946d4ac | Open / Draft / mergeable | Quality 46165837430 Success؛ E2E 46165837432 Success؛ Vercel Success |
| #6 | feat/challenge-platform-foundation | 70fde5176a4b323d577e9de1aec4714114dca405 | Open / Draft / mergeable | Quality 46174936463 Success؛ E2E 46174936466 Success؛ Vercel Success |
| #7 | main | e31e507b2f69665f6d4d66a2a6d527d9101e4d12 | Open / Ready / mergeable | Quality 46174679286 Success؛ E2E 46174679282 Success؛ Vercel Ready |
| #12 | fix/challenge-security-scoring-integrity | 44241a13db986ab6047100b2deed63942c286751 | Open / Draft / mergeable | Quality 46175050275 Success؛ E2E 46175050254 Success؛ Vercel Success |

main بقي عند 17c534106920c53547f72527ec2db8486245d7fa؛ لا يوجد دمج إلى main.

### توسيع PostgreSQL integration suite في آخر تحديث

أضيفت سيناريوهات إضافية إلى tests/postgres/security-integration.sql:
- تسجيل سجل يومي وسجل قراءة خاصين بالمالك ثم التأكد أن مشاركاً آخر في التحدي لا يستطيع قراءة أي منهما مباشرة.
- رفض request_join_challenge وjoin_public_challenge على تحدٍّ خاص.
- لا تزال الاختبارات السابقة قائمة: عزل الصلاحيات، منع تصعيد الدور، عدم توريث صلاحيات المالك، منع تزوير user_id، تثبيت points_awarded من قاعدة الهدف، رفض التكرار، منع كتابة XP، ربط التعليق بالمنشور في نفس التحدي، ورفض الوصول المجهول إلى RPCs.
- Quality على PR #6 وعلى PR #12 شغّل خدمة PostgreSQL 17 مؤقتة وطبق migrations 001–016، ثم نجح اختبار التكامل. لا توجد كتابة إلى Supabase المستضافة.

### حدود قاعدة البيانات الحية

- سجل مشروع Supabase الذي جرى فحصه قراءة فقط ما زال يحتوي 14 migration (001–014). Migration 015 و016 لم تطبقا عليه.
- جدول user_xp_ledger غير موجود في قاعدة Supabase الحية.
- لا يوجد أي جدول group/friend في public؛ الموجود 13 جدولاً يخص التحديات والمشاركين والسجلات والمنشورات والجوائز والملفات.
- امتيازات profiles الحية ما زالت تتضمن SELECT/INSERT/UPDATE/DELETE لـauthenticated على مستوى الجدول. RLS الحالية تربط تحديث الصف بصاحب الحساب وتمنع INSERT/DELETE لعدم وجود سياسات سماح، لكنها لا تقيد أعمدة UPDATE. Migration 016 تسحب الكتابات الزائدة وتعيد فقط UPDATE(display_name)، وقد اختُبرت على PostgreSQL المؤقت فقط؛ لم تطبق على DB الحية.
- لا نعرف إن كان مشروع Supabase المتصل هو Production أم Preview أو إن كان مرتبطاً بمتغيرات Vercel Production. لذلك لا تطبق migration 015/016 دون موافقة صريحة.

### الوضع التالي

- D-062 ما زال معلقاً على تعريف الصداقة (متبادلة بطلب وقبول أو متابعة أحادية) وتحديد حدود ظهور بيانات leaderboard عند خصوصية الملف.
- D-078/D-079 ما زالا معلقين على عدم وجود نموذج مجموعة مستقل. لا تخترع group schema قبل قرار صريح.
- لا اختبارات Android أو حمل 50 مشاركاً. Playwright smoke لا يعوضهما.
- PR #5/#6/#12 تبقى Draft؛ PR #7 جاهز للمراجعة لكنه غير مدمج.


## قرارات المنتج الجديدة — 28 نوفمبر 2026

- D-080: إنشاء المجموعة مشروط ببلوغ مستوى أدنى في نظام المستويات. القيمة الرقمية للعتبة لم تعتمد بعد؛ لا تنفذ شرطاً رقمياً افتراضياً قبل اعتمادها.
- D-081: اعتماد المتابعة الأحادية والصداقة المتبادلة بطلب وقبول. نطاق «الأصدقاء فقط» في D-062 يعتمد الصداقة المتبادلة المقبولة، لا مجرد المتابعة.
- لا تزال D-080 غير مكتملة تنفيذياً حتى تحديد العتبة الرقمية، كما أن نموذج الصداقة والمتابعة والجداول والسياسات لم يُنفذ بعد.
- يجب أن تبقى عضوية المجموعة منفصلة عن عضوية التحدي. D-078 وD-079 يظلان مرجع تصميم المجموعة.
- تم تسجيل القرارين في DECISIONS.md على فرع chore/professional-workspace-setup عبر commit 2994b4f8e916b0adbbb114ed98dadc62b5ad5756.
- لم تُنشأ جداول أو migrations جديدة، ولم تتغير قاعدة Supabase أو main.


## استعادة تنفيذية مؤكدة — 28 نوفمبر 2026، بعد PR #13

هذه اللقطة أحدث من أي رؤوس أو حالات تاريخية مذكورة قبلها في هذا الملف.

### المستودع وطلبات الدمج

- `main`: ثابت عند `17c534106920c53547f72527ec2db8486245d7fa`. لم يُكتب عليه أي تغيير في هذه الدفعة.
- PR #5: مفتوح / Draft؛ `feat/challenge-platform-foundation → main`؛ HEAD `8c3cb17666e004f84a80f0d9159affefd946d4ac`.
- PR #6: مفتوح / Draft؛ `fix/challenge-security-scoring-integrity → feat/challenge-platform-foundation`؛ HEAD `70fde5176a4b323d577e9de1aec4714114dca405`.
- PR #7: مفتوح / Ready for review؛ `chore/professional-workspace-setup → main`؛ HEAD قبل تحديث هذه اللقطة `524c49dc7a88edfb578c5d0a482b7f9d2d015c5c`. هذا التحديث سيضيف commit توثيقياً جديداً إلى الفرع نفسه.
- PR #12: مفتوح / Draft؛ `feat/competitive-self-profile → fix/challenge-security-scoring-integrity`؛ HEAD `44241a13db986ab6047100b2deed63942c286751`.
- PR #13: مفتوح / Draft / mergeable؛ `feat/social-relationships-privacy → feat/competitive-self-profile`؛ HEAD `e801e304dbdaddffcfe04961477a49864b2eed31`. PR #13 مبني مباشرة على HEAD الخاص بـPR #12، وليس على main.
- لا يوجد دمج لأي من PRs المذكورة إلى main.

### دفعة العلاقات الاجتماعية وخصوصية الملف — PR #13

أُضيفت migration رقم 017:
`20261128200000_social_relationships_and_profile_privacy.sql`

وتشمل:
- تفضيل `profile_visibility` بالقيم `public / friends / private` والافتراضي `private`.
- فصل المتابعة الأحادية في `user_follows` عن طلبات الصداقة في `user_friend_requests` وعن الصداقة المتبادلة المقبولة في `user_friendships`.
- RPC للتحكم في المتابعة والطلبات والقبول/الرفض والإلغاء وإزالة الصداقة وقراءة حالة العلاقة للطرف الحالي.
- القبول لا ينفذه إلا المستلم، وتخزين الصداقة مرة واحدة بترتيب UUID ثابت.
- RLS ومنح SELECT المقيّد للطرفين فقط؛ لا توجد كتابة مباشرة من أدوار المتصفح إلى جداول العلاقات.
- دالتا تفويض داخليتان `are_users_friends` و`can_view_profile`، مع منع استدعائهما مباشرة من أدوار API. نطاق «الأصدقاء فقط» يعتمد الصداقة المقبولة لا مجرد المتابعة.

### حدود PR #13

- لا توجد بعد واجهة إعداد خصوصية الحساب.
- لا توجد بعد دالة قراءة ملف عام/ملف صديق، ولا تُكشف بيانات الملف للآخرين بهذا PR.
- صفحة `/profile` ما زالت تعرض ملف الحساب لنفس صاحبه فقط.
- لذلك D-062 **منفذ جزئياً فقط**، ولا يصح اعتباره مكتملًا.
- لا تتضمن هذه الدفعة نظام إشعارات لطلبات المتابعة/الصداقة؛ ربطها بمركز الإشعارات D-028 مهمة لاحقة.
- لم تُنشأ جداول مجموعات، ولم يُنفذ شرط D-080؛ العتبة الرقمية للمستوى لم تعتمد بعد.

### تحقق PR #13 على رأسه الحالي

- Quality PR run `46179822690`: Success.
- Quality push run `46179806278`: Success.
- Playwright PR run `46179822658`: Success.
- Playwright push run `46179806164`: Success.
- PostgreSQL 17 المؤقت: طُبقت سلسلة migrations كاملة حتى 017، ثم نجحت اختبارات RLS/GRANT/RPC والعلاقات الاجتماعية. سجل CI: `PASS: isolated PostgreSQL migration and authorization integration tests`.
- اختبارات قواعد الأعمال: 56/56 ناجحة.
- `npm audit`: صفر ثغرات.
- TypeScript: Success.
- Next.js Production Build: Success.
- Playwright smoke: 10/10 ناجحة، ولا تمثل اختبار قبول شامل أو اختبار هاتف فعلي.
- Vercel Preview: Success؛ هذه معاينة وليست نشر Production.

### قاعدة Supabase المستضافة

- لم تُنفذ migration 017 على Supabase المستضافة.
- وفق آخر تدقيق موثق، كانت قاعدة المشروع المستضافة تسجل 14 migration (001–014)؛ migrations 015 و016 و017 لم تُطبّق عليها في هذه الدفعة.
- لم تُجرَ كتابة بيانات أو DDL على قاعدة Supabase المستضافة، ولم تُغيّر إعدادات Auth أو الخطط.
- لا يزال تحديد البيئة المرتبطة بمتغيرات Vercel Production مطلوباً قبل أي ترحيل مستضاف، كما تظل الموافقة الصريحة شرطاً لأي تطبيق migration على قاعدة حية.

### نقطة الاستمرار التالية

1. مراجعة PR #13 على ضوء نجاح PostgreSQL/Quality/Playwright، ومعالجة أي ملاحظة تظهر من مراجعة الكود.
2. استكمال D-062 في دفعة منفصلة: واجهة الخصوصية، read RPC محمية تستخدم `can_view_profile`، وتحديد ما يظهر في لوحة الترتيب عندما يكون الملف خاصاً أو للأصدقاء فقط.
3. اختبار رفض طلب الصداقة وإلغائه، ثم القبول والقطع، بحسابات تطبيق مستقلة عندما تتوفر بيئة Supabase اختبارية.
4. ربط إشعارات العلاقات بتفضيلات المستخدم وفق D-028.
5. عدم دمج PRs أو تطبيق migration مستضافة دون موافقة صريحة.


## تصحيح الحالة بعد استكمال PR #13 — 28 نوفمبر 2026، 19:17 UTC

هذه الإضافة هي المرجع الأحدث لحالة PR #13؛ أرقام الرأس ونتائج CI في الإضافة السابقة أصبحت تاريخية.

### الرأس الحالي والتغييرات

- PR #13 ما زال مفتوحاً / Draft / mergeable، والقاعدة `feat/competitive-self-profile` عند `44241a13db986ab6047100b2deed63942c286751`.
- HEAD الحالي: `f61164e49ae87f0fb4ad81b7b8a03edbd525a99f`.
- PR #13 يحتوي الآن على migration 017 `20261128200000_social_relationships_and_profile_privacy.sql` وmigration 018 `20261128203000_enforce_profile_read_visibility.sql`، واختبارات العلاقات والخصوصية.
- أضيفت migration 018 لإزالة سياسة القراءة القديمة التي كانت تسمح لكل أعضاء التحدي بقراءة صفوف `profiles` مباشرة، واستبدالها بسياسة تسمح لصاحب الحساب، أو للجميع عند `public`، أو للأصدقاء المقبولين عند `friends`. قيمة `private` تمنع قراءة صف الملف مباشرة من الآخرين.
- اختبارات PostgreSQL تشمل الآن: متابعة أحادية لا تمنح صلاحية الأصدقاء، وصول الصديق المقبول، سحب الوصول بعد إزالة الصداقة، ظهور الصف العام، إلغاء طلب الصداقة من صاحبه، رفض الطلب من المستلم، ورفض تدخل طرف ثالث.

### نتائج CI على HEAD الحالي `f61164e...`

| الفحص | نتيجة PR | نتيجة Push |
|---|---|---|
| Challenge quality checks | Success — run `46180252518` | Success — run `46180245100` |
| Playwright E2E | Success — run `46180252540` | Success — run `46180245139` |
| Vercel Preview | Success | Success |

تفاصيل الجودة:
- طبقت بيئة PostgreSQL 17 المؤقتة سلسلة migrations حتى 018، ونجح اختبار التكامل الأمني: `PASS: isolated PostgreSQL migration and authorization integration tests`.
- `npm audit`: صفر ثغرات.
- اختبارات قواعد الأعمال: 56/56 ناجحة.
- TypeScript وNext.js production build: ناجحان.
- Playwright smoke: 10/10 ناجحة. هذه اختبارات مسارات أساسية وليست اختبارات قبول كاملة أو اختبار Android فعلي.
- لم تُنفذ اختبارات حمل لـ50 مشاركاً.

### الحد المتبقي في D-062

تم تأمين القراءة المباشرة لجدول `profiles` بحسب مستوى الرؤية، لكن مراجعة الدوال الموجودة كشفت أن واجهتي التحدي التاليتين تعيدان بيانات تنافسية محدودة لأعضاء التحدي عبر SECURITY DEFINER:
- `get_challenge_members`: الاسم والصورة ودور المشارك وصلاحياته.
- `get_challenge_leaderboard`: الاسم والصورة ونقاط التحدي وبعض إحصاءات الأداء.

هذان مخرجا نطاق تحدٍّ، وليسا صفحة ملف عامة. لم نغيّر سلوكهما قبل حسم قرار المنتج: هل «خاص» أو «الأصدقاء فقط» يخفيان الاسم والصورة والنقاط عن بقية أعضاء التحدي أيضاً، أم يظل الحد الأدنى من هوية المنافس ونتيجته ظاهراً داخل التحدي بينما تُحجب صفحة ملفه وسجله العام؟ القرار يؤثر في واجهة المنافسة وRPCs، ولا ينبغي تخمينه.

لذلك:
- D-081: أساس المتابعة/الصداقة منفذ في PR #13، مع اختبارات أساسية ناجحة.
- D-062: منفذ جزئياً فقط؛ سياسات صفوف `profiles` المباشرة مطبقة، لكن نطاق البيانات التنافسية داخل التحدي يحتاج قراراً، كما أن واجهة الخصوصية وصفحة الملف العامة لم تنفذا بعد.
- لا توجد صفحة عامة لقراءة الملف ولا واجهة تغيير الخصوصية في PR #13.

### حالة الإنتاج والحدود

- لا تزال migration 017 و018 غير مطبقتين على Supabase المستضافة.
- لا توجد تغييرات على بيانات المستخدمين أو إعدادات المصادقة أو الخطط.
- لم يُدمج PR #13 أو أي PR آخر في main، ولم يحدث نشر Production في هذه الدفعة.
- Preview الناجح لا يثبت صلاحية قاعدة Supabase الإنتاجية أو اختبار الاستخدام الحقيقي.

### نقطة الاستمرار

المهمة التالية الموقوفة بقرار منتج واحد: تحديد ما إذا كانت خصوصية الملف تشمل هوية المشارك ونتيجته داخل قائمة المشاركين ولوحة ترتيب التحدي. بعد الحسم، تُنفذ RPCs والواجهات المتوافقة مع القرار، ثم اختبار حسابات مستقلة. لا تدمج PR #13 ولا تطبق migrations المستضافة دون موافقة صريحة.

## تحديث تنفيذي مؤكد — تطبيق D-082 على بيانات التحدّي، 28 نوفمبر 2026، 20:33 UTC

هذه الإضافة أحدث من جميع لقطات PR #13 السابقة أعلاه، وهي المرجع الحالي لحالة نطاق الخصوصية داخل التحدّي.

### حالة GitHub الحالية
- `main` ما زال عند `17c534106920c53547f72527ec2db8486245d7fa`؛ لم يُدمج أي PR في هذه الدفعة.
- PR #13 مفتوح / Draft / mergeable، من `feat/social-relationships-privacy` إلى `feat/competitive-self-profile`.
- رأس PR #13 الحالي: `e30a0c3756253807f5804b4c6a03ca2b88a21ab5`.
- PR #12 ما زال القاعدة المباشرة لـPR #13 عند `44241a13db986ab6047100b2deed63942c286751`.
- PR #7 مستقل ويستهدف main؛ هذا الملف يُحدّث سجل الاستمرارية ولا يغيّر سلسلة تنفيذ PR #13.

### تطبيق قرار D-082 في PR #13
أضيفت migration 019:
`supabase/migrations/20261128213000_enforce_challenge_scoped_data_visibility.sql`

وتفرض حدود الرؤية التالية داخل نطاق التحدّي:
- عضو التحدّي العادي يرى هوية المشارك وصورته ونقاطه وترتيبه، ولا يحصل على role أو permissions الإدارية من `get_challenge_members`.
- حقول الأداء التفصيلية في `get_challenge_leaderboard` — النقاط الممكنة، الالتزام، الأيام المكتملة، الإنجازات، صفحات القراءة، وأفضل سلسلة — تظهر لصاحب السجل نفسه أو لمن لديه صلاحية `view_analytics`.
- بيانات الدور والصلاحيات الإدارية تظهر للمالك أو للمساعد/المشرف الذي يملك `manage_members`.
- صلاحيتا `manage_members` و`view_analytics` منفصلتان؛ امتلاك الأولى لا يمنح الثانية.
- لا تمنح هذه الدوال الوصول إلى المذكرة الشخصية أو سجل تحديات أخرى أو صف الملف الشخصي خارج التحدّي.

### تغييرات الواجهة والاختبارات
- حدّثت أنواع TypeScript لتقبل null في الحقول التي يحجبها الخادم.
- حدّثت صفحات المنافسة ولوحة التحكم والإحصاءات لعرض الهوية/الصورة/النقاط مع إظهار التفاصيل فقط عندما يسمح بها RPC.
- حدّثت شاشة إدارة التحدّي لتتعامل مع إخفاء الأدوار والصلاحيات عن غير المخوّلين.
- أضيفت اختبارات PostgreSQL تتحقق من العضو العادي والمالك ومدير الأعضاء ومخوّل التحليلات.
- الملفات الأساسية في هذه الدفعة: migration 019، `tests/postgres/security-integration.sql`، `src/lib/types.ts`، وصفحات `manage` و`competition` و`dashboard` و`stats`.

### تحقق CI على HEAD الحالي
- Quality run `46186851803`: نجاح؛ تطبيق سلسلة migrations واختبارات PostgreSQL الأمنية، `npm audit` بلا ثغرات، اختبارات قواعد العمل 56/56، TypeScript، وNext.js production build.
- Playwright run `46186851814`: نجاح، 10/10 smoke tests.
- تشغيلان إضافيان على الرأس نفسه انتهيا بالنجاح أيضاً: Quality `46186846978` وPlaywright `46186846997`.
- هذه اختبارات CI معزولة؛ لا تثبت بعد قبول Android فعلياً أو حمولة 50 مشاركاً أو صحة قاعدة Supabase المستضافة.

### حدود ما تبقى
- D-082 مطبق برمجياً على واجهتي بيانات أعضاء التحدّي ولوحة الترتيب ضمن PR #13، لكنه لم يدمج بعد.
- D-062 ما زال جزئياً: واجهة تعديل الخصوصية وصفحة الملف العامة/قراءة الملف المصرح بها لم تُنفذ بعد.
- لا توجد migrations مطبقة على Supabase المستضافة، ولا تغييرات Auth أو Storage أو Production في هذه الدفعة.

### نقطة الاستمرار
1. مراجعة التغيير الأمني في PR #13 وتثبيت ملاحظات المراجعة، مع إبقائه Draft حتى اكتمال السلسلة.
2. استكمال D-062: واجهة إعداد الخصوصية وread RPC آمنة وعرض حقول الملف وفق `can_view_profile` واختبار هويات مستقلة.
3. متابعة مراجعة سلسلة PRs #5 ثم #6 ثم #12 ثم #13؛ لا دمج دون موافقة المستخدم.
4. إبقاء تطبيق migrations على Supabase الحية والاختبارات الواقعية على Android/50 مشاركاً مراحل منفصلة تتطلب تجهيزاً وموافقة.

## تحديث تنفيذي مؤكد — استكمال D-062 بواجهة الملف المرئي، 28 نوفمبر 2026، 20:44 UTC

### الحالة الحالية في GitHub
- `main` ما زال عند `17c534106920c53547f72527ec2db8486245d7fa`؛ لم يتم الدمج.
- PR #13 مفتوح / Draft / mergeable، من `feat/social-relationships-privacy` إلى `feat/competitive-self-profile`.
- HEAD الحالي لـPR #13: `f8184b3c01b385697c5aad9c4f508cda1af3e120`.
- PR #13 لا يزال تابعاً لـPR #12؛ لا تغيّر ترتيب الدمج.
- PR #7 مستقل ويستهدف main.

### استكمال D-062
أضيفت migration 020:
`supabase/migrations/20261128220000_public_profile_visibility_read_rpc.sql`

تتضمن:
- تعديل `can_view_profile` للسماح للزائر غير المسجل بقراءة الحسابات التي اختارت `public` فقط؛ الصداقة المعتمدة مطلوبة لخيار friends.
- RPC `get_visible_profile` بدالة SECURITY DEFINER مضبوطة على `search_path = ''`، مع إلغاء EXECUTE الافتراضي ومنحه فقط إلى anon وauthenticated لأن الوظيفة مصممة لقراءة إسقاط عام مشروط.
- يعيد RPC الاسم والصورة وXP المعتمدة والشارات والجوائز وسجل التحديات، دون البريد أو المذكرة الشخصية أو بيانات التقدم اليومية.
- لغير صاحب الحساب: الجوائز وسجل التحديات يُرشحان إلى التحديات العامة فقط؛ لا تظهر المشاركات الخاصة. صاحب الحساب يستطيع رؤية سجله كاملاً.
- اختبارات PostgreSQL للزائر، الصديق المقبول، المتابع غير الصديق، إزالة الصداقة، خصوصية private، وظهور سجل التحديات العامة دون الخاصة.

### واجهة المستخدم
- إعدادات الحساب تحتوي اختيار «الجميع / الأصدقاء المقبولون فقط / أنا فقط».
- AppProvider يجلب إعداد الخصوصية من profiles.
- صفحة `/u/[id]` لعرض الملف وفق صلاحية المشاهد.
- رُبطت أسماء المشاركين في لوحات المنافسة ولوحة التحكم والإحصاءات بصفحات ملفاتهم.
- صفحة الملف الذاتي تتضمن معاينة الملف.
- اختبار Playwright smoke أضاف المسار `/u/[id]`.

### نتائج CI على HEAD الحالي f8184b3
- Quality run `46187827702`: success.
- PostgreSQL 17: كل migrations واختبارات تكامل الصلاحيات نجحت.
- npm audit: صفر ثغرات.
- قواعد العمل: 58/58.
- TypeScript: success.
- Next production build: success.
- Playwright run `46187827722`: success، 11/11 smoke checks.
- هذه نتائج CI معزولة؛ لا تعني أن migrations طُبقت في Supabase الحية أو أن Android/50 مستخدماً تم اختبارهم.

### الحدود الحالية
- D-062 مكتمل على مستوى إعداد الرؤية وقراءة الملف المحدودة والاختبارات في فرع PR #13؛ لم يدمج بعد.
- D-081 ما زال ناقصاً من ناحية تجربة المستخدم: جداول/RPC المتابعة وطلبات الصداقة موجودة، لكن واجهة صندوق الطلبات وإدارة الأصدقاء والمتابَعين لم تُنفذ بعد.
- رفع الصورة الشخصية غير منفذ؛ تعرض الصفحة avatar_url الموجود فقط.
- D-020 مستويات XP لا تُظهر قيمة حتى اعتماد العتبات والأوزان.
- لم يتم تطبيق أي migration على Supabase المستضافة، ولم يحدث تغيير Auth/Storage/Production.

### نقطة الاستمرار
1. تنفيذ واجهة علاقات اجتماعية لإدارة طلبات الصداقة الواردة والصادرة، الأصدقاء، المتابعة وإلغاء المتابعة.
2. اختبارات E2E حقيقية لتدفق الخصوصية والعلاقات من مستخدمين مستقلين، لا مجرد اختبار استجابة المسار.
3. إكمال صورة الملف الشخصية وسياسة رفع/حذف الملفات، بعد مراجعة صلاحيات Storage وحدود التخزين.
4. مواصلة تدقيق سلسلة PRs #5 ثم #6 ثم #12 ثم #13. لا دمج من دون موافقة.
5. إعداد خطة منفصلة لتطبيق migrations على Supabase الحية، واختبار Android وحمولة حتى 50 مشاركاً.

## تحديث تنفيذي مؤكد — واجهة العلاقات الاجتماعية، 28 نوفمبر 2026، 20:49 UTC

### حالة PR #13
- الفرع: `feat/social-relationships-privacy`
- HEAD: `335f5a77b14ca0dc6a1abe8494ff5ed86ecab20a`
- PR #13 مفتوح / Draft، والقاعدة `feat/competitive-self-profile` (PR #12).
- تم تحديث وصف PR ليطابق العمل المنفذ وحدود التحقق.

### استكمال تجربة D-081
أضيفت صفحة `src/app/(app)/relationships/page.tsx` وربطت في `src/components/app-shell.tsx` باسم «العلاقات».
تتيح الصفحة:
- مراجعة طلبات الصداقة الواردة وقبولها أو رفضها.
- عرض الطلبات المرسلة وإلغاؤها.
- عرض الأصدقاء المقبولين وإزالة الصداقة.
- عرض الحسابات التي يتابعها المستخدم وإلغاء المتابعة.
- عرض المتابعين وإمكانية متابعة أحدهم دون تحويل ذلك إلى صداقة تلقائياً.
- استخدام RLS في استعلامات بيانات العلاقات، واستعلام الحقول الأساسية للملفات فقط؛ الحسابات التي تمنع الخصوصية لا تكشف بياناتها.

وأضيفت إلى صفحة `/u/[id]` إجراءات المتابعة وطلب الصداقة وقبول/رفض الطلب أو إلغاؤه وإزالة الصداقة. الإجراءات تنادي RPC المحددة في Migration 017 ولا تنفذ DML مباشراً على جداول العلاقات.

### الاختبارات على HEAD الحالي
- Quality run `46188253931`: success.
- تطبيق migrations واختبارات PostgreSQL 17 الأمنية: success.
- npm audit: صفر ثغرات.
- اختبارات القواعد والعقود: 61/61.
- TypeScript: success.
- Next.js production build: success.
- Playwright run `46188253921`: success، 12/12 smoke tests، ويشمل `/relationships` و`/u/[id]`.
- هذه الاختبارات ليست رحلة اجتماعية متعددة الحسابات كاملة، وليست اختبار هاتف Android أو حمولة 50 مشاركاً.

### حدود ما تبقى
- D-081: أساس العلاقات والواجهات الأساسية موجود؛ لا يوجد بعد بحث مستخدمين شامل أو توصيات صداقة.
- الصورة الشخصية: العرض مدعوم عبر `avatar_url` عند توفره؛ رفع/تحديث/حذف الصورة وسياسات Storage لم تُنفذ.
- D-020: حدود XP والمستويات غير معتمدة؛ لا تعرض المنصة مستوى تخمينياً.
- لم تُطبق migrations على Supabase المستضافة ولم تتغير إعدادات Production أو بيانات المستخدمين.
- لم يتم دمج أي PR؛ `main` يبقى عند `17c534106920c53547f72527ec2db8486245d7fa`.

### نقطة الاستمرار
1. تقوية اختبارات E2E لتجربة حسابين منفصلين: متابعة، إرسال طلب، قبول، قراءة friends-only، إزالة صداقة وفقدان الوصول.
2. إضافة واجهة بحث عن المستخدمين/اكتشافهم بما يحترم إعداد الخصوصية، إذا كان ذلك ضمن النطاق المعتمد.
3. مراجعة أمنية لرفع الصور وسياسات Supabase Storage قبل تنفيذها.
4. اختبار Android فعلي واختبار ضغط حتى 50 مشاركاً وتقدير موارد الخطة المجانية.
5. مراجعة ترتيب سلسلة PRs #5 → #6 → #12 → #13، وإبقاء كل PR دون دمج حتى موافقة المستخدم.


## لقطة مرجعية محدثة — 28 نوفمبر 2026، إعادة تحقق مستقلة

هذه اللقطة هي المرجع التنفيذي الأحدث في هذا الملف، وتستبدل أي حالة أقدم أو متعارضة في السجل التاريخي أعلاه.

### الحالة الفعلية للمستودع

- `main`: `17c534106920c53547f72527ec2db8486245d7fa`. نشر Production ما زال على هذا الرأس.
- الفروع المفتوحة الأساسية:
  - PR #5: `feat/challenge-platform-foundation`، HEAD `8c3cb17666e004f84a80f0d9159affefd946d4ac`، إلى `main`، Open / Draft.
  - PR #6: `fix/challenge-security-scoring-integrity`، HEAD `70fde5176a4b323d577e9de1aec4714114dca405`، إلى فرع PR #5، Open / Draft.
  - PR #12: `feat/competitive-self-profile`، HEAD `44241a13db986ab6047100b2deed63942c286751`، إلى فرع PR #6، Open / Draft.
  - PR #13: `feat/social-relationships-privacy`، HEAD `335f5a77b14ca0dc6a1abe8494ff5ed86ecab20a`، إلى فرع PR #12، Open / Draft.
  - PR #7: `chore/professional-workspace-setup`، HEAD قبل تحديث هذه الوثائق `f1af7a778e6dcbadbf137794c1847db02b0ab005`، إلى `main`، Open / Ready for review.
- مقارنة Git الحالية أظهرت أن PR #7 متقدم 51 commit على `main` ومتأخر عنه بصفر commits. لا توجد حاجة إلى إعادة تأسيس فرعه على `main`، رغم أن حقل base SHA المسجل في بيانات PR قديم.
- سلسلة التبعيات الصحيحة للميزات هي #5 ← #6 ← #12 ← #13. لا تدمج أو تعِد توجيه أي PR تلقائياً.
- الفروع القديمة/المساعدة الأخرى التي لا تملك PR نشطاً لا تُدمج أو تُحذف دون مراجعة مستقلة.

### GitHub Actions على رؤوس PRs التي أعيد التحقق منها

| PR | Quality | Playwright |
|---|---|---|
| #5 | 46165837430 — Success | 46165837432 — Success |
| #6 | 46174936463 — Success | 46174936466 — Success |
| #7 | 46188423402 — Success | 46188423440 — Success |
| #12 | 46175050275 — Success | 46175050254 — Success |
| #13 | 46188253931 — Success | 46188253921 — Success |

اختبارات Playwright المذكورة هي smoke checks للمسارات؛ لا تُعد قبولاً كاملاً للمصادقة أو العلاقات الاجتماعية بحسابات التطبيق أو Android.

### Vercel

- Production: READY على `main` وcommit `17c534106920c53547f72527ec2db8486245d7fa`.
- Preview: رؤوس PR #5 و#6 و#12 أعادت READY.
- لم يُعثر على Preview مطابق لرأس PR #7 `f1af7a7` ولا لرأس PR #13 `335f5a7` عند الفحص المحدد بالـSHA. سبق أن أبلغ Vercel عن حد `api-deployments-free-per-day` على PR #13.
- لا تسجل Preview أقدم على أنه نشر لرأس الفرع الحالي.

### Supabase المتصلة — قراءة فقط

- المشروع النشط `clwojdttvbembtfytrbi`، الحالة ACTIVE_HEALTHY، PostgreSQL 17.12.0.000، المنطقة eu-central-1.
- 14 migration مسجلة، من `20261127034306` إلى `20261127150633`.
- 13 جدولاً في public، وRLS مفعّل على جميعها.
- لا يوجد دليل يثبت أن هذه القاعدة هي نفسها المستخدمة في Vercel Production.
- migrations 015 و016 في PR #6، و017–020 في PR #13؛ كلها غير مطبقة على قاعدة Supabase المتصلة.
- اختبارات CI على PostgreSQL 17 معزول تطبق سلسلة migrations التطويرية وتنجح، لكنها لا تغيّر قاعدة Supabase المتصلة.

### ما أُنجز في فروع التطوير وما لم يصل إلى قاعدة Supabase

- PR #6 يتضمن 015 لفصل XP بدفتر `user_xp_ledger` مع أحداث `pending_policy`، و016 لتضييق صلاحيات أعمدة profiles.
- PR #13 يتضمن 017 للعلاقات، و018 لخصوصية صف profile، و019 لتطبيق D-082، و020 لقراءة الملف عبر `get_visible_profile`.
- في قاعدة Supabase المتصلة لا يزال `get_my_progress` و`refresh_user_achievements` يحسبان XP من `points_awarded`، ولا يوجد `user_xp_ledger`.
- في القاعدة المتصلة لا يوجد `profile_visibility` ولا جداول العلاقات؛ وسياسات/RPC الحالية لا تطبق بعد حدود D-062 وD-082.
- PR #13 يعالج هذه الفجوات في migrations والوظائف، لكن لا يصح اعتبارها مطبقة على Supabase أو منشورة للمستخدمين.

### مراجعة إضافية على Migration 019 في PR #13

في الدالة المعدلة `get_challenge_leaderboard` يحسب CTE `totals` الحقل `habits_done` من `SUM(day_points)`، لا من عدد سجلات الإنجاز. عند اختلاف نقاط الأهداف عن 1 سيصبح عدد الإنجازات المعروض غير صحيح. أصلح هذا في PR #13 وأضف اختبار PostgreSQL regression يتضمن هدفاً بنقاط متعددة، قبل اعتبار هذا المسار جاهزاً.

### الخطوة التنفيذية التالية

1. استكمال تحديث الوثائق في PR #7؛ لا يلزم إعادة مزامنة فرعه مع main ما دام behind_by=0.
2. مراجعة وإصلاح خطأ `habits_done` في PR #13، مع اختبار يفرق بين مجموع النقاط وعدد الإنجازات.
3. تقوية E2E متعدد الحسابات لخصوصية D-062 وD-082 والعلاقات؛ لا تكفي smoke checks.
4. اختبار migrations 015–020 في PostgreSQL معزول فقط إلى حين قرار نشر منفصل.
5. لا merge إلى main، ولا تطبيق migration على Supabase المتصلة، ولا تغيير Auth أو Vercel دون موافقة صريحة.


## متابعة PR #13 — تصحيح عدّاد الإنجازات، 28 نوفمبر 2026

- على HEAD `7f3e20ad2f5b54cfee57d753a064c3ab839f3f4f` تم تعديل Migration 019: يجمّع `habits_done` عدد صفوف الإنجاز عبر `day_completions` بدلاً من مجموع النقاط.
- أضيف اختبار PostgreSQL regression: إنجاز واحد قيمته 7 نقاط يجب أن يعيد `habits_done = 1`.
- Quality run `46190498319`: Success؛ PostgreSQL 17 migrations/security integration، npm audit، اختبارات القواعد، TypeScript وProduction build.
- Playwright run `46190503089`: Success.
- الإصلاح في فرع PR #13 فقط. لا تزال migrations 015–020 غير مطبقة على Supabase المتصلة، ولا يوجد Preview مطابق للرأس الحالي، ولم يتغير Production.


## إعادة تحقق شاملة — 30 نوفمبر 2026

> هذا القسم أحدث من لقطات 27–28 نوفمبر أعلاه، ويستند إلى رؤوس GitHub الحالية وفحوص Supabase/Vercel للقراءة فقط. لا يحل محل مراجعة الدمج النهائية.

### GitHub والفروع

- `main` ما زال عند `17c534106920c53547f72527ec2db8486245d7fa`؛ لم يحدث دمج لأي من PRs الإصدار المفتوحة.
- PRs ذات الصلة ما زالت مفتوحة: #5 (Draft، `8c3cb176`)، #6 (Draft، `70fde517`)، #7 (غير Draft، `5400c059`)، #12 (Draft، `44241a13`)، #13 (Draft، `7f3e20ad`)، #14 (Draft، `331fbe28`)، #15 (Draft، `e97cbe4f`)، #16 (Draft، `46ca6dbf`)، #17 (Draft، `ddacc4b8`). لا توجد PRs جديدة ضمن هذه السلسلة.
- تحقق ancestry بـGitHub Compare: main أقدم من release (#14) بـ241 commit ولا يوجد behind؛ رأس #15 يتقدم على #14 بستة commits؛ رأس #16 يتقدم على رأس #15 باثنين؛ ورأس #17 يتقدم على #16 بتسعة عشر. لا يوجد behind في هذه المقارنات. #15 و#16 يستهدفان `release/v1-rc1`، بينما #17 يستهدف فرع #16؛ لذلك يجب الحفاظ على هذا الترتيب عند أي دمج لاحق وعدم افتراض أن PR #14 يعكس تلقائياً أحدث HEAD.

### CI والنشر

- على HEAD الحالي لـPR #17 (`ddacc4b8f1f1d966c31ec009336af3c8f67c853b`): Quality PR run `46254818998` نجح، وQuality push run `46254814620` نجح، وPlaywright run `46254814662` نجح. شملت Quality خطوة PostgreSQL 17 معزولة وتطبيق migrations واختبارات الأمان، ثم npm audit واختبارات قواعد الأعمال وTypeScript وبناء الإنتاج. تقرير PR يسجل 15/15 لاختبارات Playwright.
- على رأس PR #14 (`331fbe28`) ما زال Playwright run `46198738755` فاشلاً؛ وصف الفشل السابق: 12 اختباراً من 13 نجح، وفشل اختبار إنشاء الحساب على عرض هاتف ضيق. نجاح PR #17 لا يجعل رأس #14 القديم ناجحاً؛ يلزم فحص الرأس النهائي بعد تسوية السلسلة.
- على رأس PR #7 (`5400c059`): Quality `46191642027` وPlaywright `46191641996` ناجحان.
- Vercel Production deployment `dpl_5ARJ9whGJa44ciS22LSoQWiKENNn` بحالة READY على main/commit `17c5341`، أي أنه ما زال الإصدار القديم. معاينة PR #17 deployment `dpl_8VEU7VeoLp7NNBB7UDXau6wGocym` بحالة READY على `ddacc4b`، وليست Production. خطة Vercel الظاهرة Hobby، وSSO مفعّل لمعاينات الفريق خارج النطاقات المخصصة.

### Supabase — قراءة فقط

- المشروع الأصلي `clwojdttvbembtfytrbi`: ACTIVE_HEALTHY، PostgreSQL 17.12.0.000، 14 migration مسجلة و13 جدولاً عاماً، وRLS مفعّل على الجداول المعروضة. لا يحتوي دفتر XP أو جداول المتابعة/الصداقة أو `profile_visibility` أو مخطط مراجعة D-083 الموجود في فرع الإصدار. وفق Master Plan 29 نوفمبر هذا هو مشروع Production الأصلي.
- مشروع الاختبار `tzymzlkjcvzeljgganur` (`challenge-v1-rc1-test`): ACTIVE_HEALTHY، PostgreSQL 17.12.0.002، 21 migration مسجلة و17 جدولاً عاماً، وRLS مفعّل على الجداول الـ17. يحتوي `user_xp_ledger` وجداول العلاقات و`profile_visibility` وحقول/دوال D-083. عدد مستخدمي Auth فيه حالياً 1، وسجلات `habit_completions` صفر. المشروع والمنظمة على الخطة المجانية.
- سجل الاختبار يعرض 21 اسماً يتطابق كل منها مع لاحقة ملف SQL في فرع #17، لكن أرقام `version` البعيدة مختلفة عن بادئات الملفات. هذا يثبت تطابق الأسماء والعدد والترتيب فقط، ولا يثبت تطابق بايتات SQL. يلزم استكمال خريطة الملف/الإصدار ومقارنة schema وGRANT وRLS وRPC قبل أي إجراء على قاعدة مشتركة.
- لا Storage buckets ولا جداول منشورة في Realtime ولا Edge Functions في قاعدة الاختبار وقت الفحص. لا توجد بيانات كافية لاختبار رحلة المشاركين الفعلية.

### تدقيق D-083 والأدوار

- في فرع #17 توجد واجهة إدارة تعرض صلاحية مستقلة `review_completions`، وتجلب طابور المراجعة عبر `get_completion_review_queue` وتعتمد/ترفض عبر `review_habit_completion`. لا تمنح الواجهة صلاحية المراجعة تلقائياً للمساعد أو المشرف.
- في قاعدة الاختبار: `challenges.require_completion_review` موجود؛ و`habit_completions` تتضمن `evidence_note` و`review_status` وحقول المراجع؛ وصلاحيات العضوية تسمح بـ`review_completions`. دوال الطابور والمراجعة قابلة للاستدعاء من authenticated وليست من anon. لا يملك authenticated امتياز UPDATE المباشر على `habit_completions`؛ الإدخال والحذف الذاتي منفصلان عن RPC المراجعة.
- اختبار PostgreSQL المعزول في CI يغطي الإثبات الإلزامي، وفرض pending بدلاً من حالة يرسلها العميل، وتثبيت النقاط، ورفض العضو والمساعد ذي `manage_rules` فقط، ومنح المراجعة صراحةً لمساعد، واعتماد/رفض الإثبات وأثره في لوحة المنافسة، ومنع مراجعة المالك لإنجازه بنفسه، ورفض المشرف غير المفوض. هذا اختبار قاعدة بيانات معزولة، وليس قبولاً بحسابات Supabase مستضافة مستقلة.

### التحذيرات والفجوات التي بقيت مفتوحة

- Supabase Advisor في قاعدة الاختبار أظهر 33 تحذيراً لدوال SECURITY DEFINER القابلة للاستدعاء من authenticated، وتحذيراً واحداً لدالة `get_visible_profile` القابلة للاستدعاء من anon، وتحذيراً بأن حماية كلمات المرور المسرّبة معطلة. لا تُسحب صلاحيات RPC جماعياً؛ يلزم مراجعة الدوال واحدة واحدة، وبالأخص إسقاط الملف العام وحدود private/friends. لم نغيّر إعدادات Auth.
- الواجهة `src/app/(app)/stats/page.tsx` ما زالت تحتوي عتبات مستويات غير معتمدة: 0/100/300/700/1500/3000. هذا تعارض موثق مع D-019/D-020 ويحتاج إصلاحاً صغيراً بعد إغلاق بوابات P0؛ لا تعتمد هذه الأرقام.
- لا يوجد اختبار قبول حقيقي بخمس حسابات على Supabase، ولا اختبار بريد SMTP خارجي/تأكيد فعلي، ولا اختبار Android على جهاز، ولا اختبار حمل 50 مشاركاً، ولا تجربة Backup/Restore موثقة.
- D-028 مركز الإشعارات وD-053 المذكرة الخاصة وD-078/079/080 المجموعات لم تظهر كوظائف مكتملة في مخطط/واجهة الإصدار الحالي. لا تخلط `evidence_note` بالمذكرة الخاصة، ولا تخترع عتبة مستوى للمجموعات.
- الملفات `STATUS.md` و`RELEASE_RUNBOOK.md` و`CHANGELOG.md` و`CHALLENGE_handoff_2026-11-29.md` لم تظهر في أشجار الفرعين المفحوصين. `PROJECT_STATE.md` هو ملف الحالة الموجود في PR #7؛ لذلك أضيف هذا التحديث إليه، وأُنشئ تقرير تسليم بتاريخ اليوم في `docs/`.

### ما لم يتغير في هذه الجلسة

فُحص GitHub وVercel وSupabase واستُخدمت استعلامات SELECT فقط. لم تُنشأ فروع أو PRs أو commits تطبيقية، ولم تُجرَ كتابة SQL أو migration أو تعديل Auth/SMTP أو دمج أو نشر. يمنع الاستمرار في `supabase db push` أو `db reset` أو `migration repair` حتى اكتمال المطابقة والموافقة الصريحة.

### الخطوة التالية

استكمال مطابقة ملفات migrations الـ21 مع سجل قاعدة الاختبار، ثم مقارنة آثارها في schema/GRANT/RLS/RPC وفصل ما هو موجود على الاختبار عما هو موجود في Production. بعد ذلك تُنفّذ رحلة قبول حقيقية بحسابات مستقلة على الاختبار، وتُحسم بوابة البريد الخارجي بموافقة منفصلة. لا دمج ولا نشر Production في هذه المرحلة.


## تحديث 30 نوفمبر 2026 — مطابقة Migrations وإعادة التحقق

الحالة الحالية بعد إعادة الفحص المباشر:
- `main` ما زال على `17c534106920c53547f72527ec2db8486245d7fa`، وهو ما يخدم Production الحالي.
- PR #17 مفتوح Draft عند `ddacc4b8f1f1d966c31ec009336af3c8f67c853b`، ولا ينبغي إعادة بناء سلسلته.
- PR #7 مفتوح وغير Draft؛ رأسه قبل دفعة تحديث الوثائق `77ee20acdd187932de9b51eef86db2cd9ca93c71`.
- GitHub Quality/Playwright نجحا على HEAD الحالي لـ#17 (runs `46254818998` و`46254814662`). ونجحا أيضاً على HEAD الحالي لـ#7 قبل تعديل الوثائق (runs `46507918226` و`46507918154`). لا تنقل هذه النتائج إلى commits الوثائق الجديدة؛ يجب انتظار فحوصها بعد كل تحديث.
- Vercel Production READY على main القديم، وPreview #17 READY. لا نشر Production في هذه الدفعة.
- Supabase الأصلية `clwojdttvbembtfytrbi`: 14 migration و13 جدول public. Test `tzymzlkjcvzeljgganur`: 21 migration و17 جدول public.

### نتيجة المطابقة

- تم فتح ملفات SQL الـ21 على HEAD #17 وترتيبها حسب بادئاتها.
- أرقام Production الـ14 تطابق بادئات الملفات 001–014؛ أول ثلاثة سجلات تستخدم أسماء تاريخية.
- أسماء Test الـ21 تطابق لواحق الملفات وبالترتيب، لكن version مختلف عن بادئات المصدر في 21/21. سبب الاختلاف غير مثبت.
- لا توجد Migration مفقودة بالاسم في Test. migrations 015–021 غير موجودة في Production، وهو متوقع قبل ترقية الإصدار.
- لا يوجد hash لمحتوى SQL في سجل Supabase؛ التطابق الحرفي للمحتوى غير مثبت.
- المقارنة الفعلية للكتالوج: 99/127 أعمدة، 72/98 قيود، 39/52 فهارس، 31/35 سياسات RLS، 118/147 امتيازات جدول مسجلة، 32/46 دالة، و13/15 Trigger (Production/Test).
- الفروقات الإضافية في Test تتوافق مع دفتر XP والعلاقات الاجتماعية والخصوصية D-062/D-082 ومراجعة D-083. جميع جداول Test الـ17 لديها RLS.
- في Test أزيلت الكتابة الجدولية العامة عن `profiles`، وأصبح تحديث أعمدتها محدداً؛ وUPDATE المباشر على `habit_completions` غير متاح لـauthenticated. دوال SECURITY DEFINER الـ42 تضبط search_path فارغاً؛ لا يوجد EXECUTE لـPUBLIC عليها، و`get_visible_profile` تسمح بـanon عمداً ببيانات الملف العام فقط.

### حكم كل مجموعة Migrations

| المجموعة | Production | Test | الحكم |
|---|---|---|---|
| 001–014 | version مطابق للملفات | الاسم مطابق، version مختلف | يحتاج تفسير/تسوية سجل Test |
| 015–021 | غير موجودة، وهي ميزات الإصدار المرشح | الاسم والأثر البنيوي موجودان، version مختلف | يحتاج تفسير/تسوية سجل Test |
| محتوى SQL الحرفي 001–021 | لا توجد بصمات تطبيق | لا توجد بصمات تطبيق | غير مثبت |

التفاصيل الكاملة لكل migration في `docs/CHALLENGE_handoff_2026-11-30.md` و`docs/SUPABASE_READ_ONLY_AUDIT.md`.

### بوابات لم تُغلق بعد

- اختبار حي بخمس هويات مستقلة غير ممكن حالياً؛ Test يحوي مستخدم Auth واحداً وملفاً واحداً وتحدياً واحداً وعضوية واحدة.
- لم يجر اختبار البريد الخارجي أو Android أو حمل 50 مشاركاً أو Backup/Restore.
- لم تُنفذ أي كتابة SQL أو Migration أو تعديل Auth/SMTP أو Production أو Vercel.
- لا تستخدم `supabase db push` أو `db reset` أو `migration repair` لتجاوز اختلاف version قبل تحديد سببه وتوثيق طريقة معالجة آمنة.

### نتيجة المهمة

المخطط في Test يحمل آثار الميزات 015–021، لكنه لا يُعد جاهزاً لتطبيق Migration على قاعدة مشتركة قبل تسوية سجل النسخ. لا يوجد إصلاح كود ثبتت ضرورته من هذا التدقيق؛ لا تُجر تغييرات في التطبيق بناءً على اختلافات مخطط مقصودة بين Test وProduction.
