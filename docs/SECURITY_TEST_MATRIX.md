# مصفوفة تدقيق أمان واختبارات CHALLENGE

آخر تحقق: 28 نوفمبر 2026. هذا الملف يميز بين فحص نصوص migrations، والفحص الحي للكتالوج، واختبارات PostgreSQL، واختبارات القبول بهويات مستقلة. لا يُعد نجاح نوع منها بديلاً عن الأنواع الأخرى.

## حالة البيئة الحية — قراءة فقط

تم فحص مشروع Supabase المتصل بمعرف `clwojdttvbembtfytrbi` في `eu-central-1`، PostgreSQL 17.12.0.000، بحالة `ACTIVE_HEALTHY`. لم يتأكد بعد هل هو Production أم Preview أو هل يتصل ببيئة Vercel Production.

- سجل قاعدة البيانات يحتوي 14 migration فقط، من 001 إلى 014. لا يظهر إصدار 015 في سجل الترحيلات.
- لا يوجد الجدول `public.user_xp_ledger` ولا دوال/مشغلات XP الجديدة التي تنشئها migration 015. لذلك لا تعرض المنصة الحالية XP المستقل من قاعدة البيانات المتصلة.
- توجد 13 جداول في مخطط `public`، وكلها لديها RLS مفعّل. لم يظهر جدول مجموعات أو عضويات مجموعات أو علاقات أصدقاء. `challenge_members` عضوية في تحدٍّ وليست عضوية مجموعة. جدول `invitations` مرتبط بـ`challenge_id` وليس بمجموعة.
- جدول `invitations` لديه RLS دون سياسات وبدون امتيازات مباشرة لأدوار `anon` و`authenticated`؛ الوصول مغلق افتراضياً ويعتمد على RPC.
- جدول `profiles` يحتوي حالياً الحقول: `id` و`display_name` و`avatar_url` و`created_at` و`updated_at`. سياسة القراءة الحية تسمح لصاحب الحساب أو لشخص يشاركه تحدياً بقراءة صف الملف. هذه ليست طبقات D-062؛ ولا توجد علاقة أصدقاء موثقة في قاعدة البيانات.
- منح القراءة المباشرة على `profiles` لمستخدمي authenticated يجعل هذا القيد متعلقاً بكل أعمدة الصف الخمسة، وليس مجرد واجهة الملف. لا يُسمح بإضافة بيانات شخصية حساسة إلى الجدول أو كشف صفحة شخص آخر قبل تنفيذ D-062.
- أظهر Supabase Security Advisor: تحذيراً على 22 دالة SECURITY DEFINER قابلة للاستدعاء من authenticated، مع عدم ظهور تنفيذ مباشر لـanon في نتائج الفحص؛ فُحصت مجموعة من الدوال الحساسة ووجد أن search_path مضبوط إلى قيمة فارغة. يلزم اختبار سلوكي لكل RPC؛ عدد التحذيرات وحده ليس إثباتاً لوجود ثغرة.
- ظهر تنبيه بأن حماية كلمات المرور المسرّبة في Supabase Auth معطلة. لم نغيّر إعداد Auth.

## مصفوفة الوظائف والصلاحيات

| السيناريو | الحماية التي راجعناها | نوع التحقق الحالي | ما لم يُثبت بعد |
|---|---|---|---|
| المنشئ يمتلك الصلاحيات الأصلية | `has_challenge_permission` يعتمد `auth.uid()` وعضوية التحدي؛ دوال تحديث القواعد والإعدادات تتحقق من التفويض | تحليل SQL حي، ومراجعة ساكنة | تنفيذ RPC بحساب منشئ مستقل |
| المالك وحده يعيّن دوراً أو صلاحية | `set_challenge_member_access` يتحقق من `owner_user_id = auth.uid()`، ويقيد الدور إلى moderator/assistant/member، ويمنع تعديل صف المالك | اختبار عقد migration ساكن | محاولة المساعد والمشرف والمشارك تعيين صلاحيات أو ترقية أنفسهم عبر جلسات مستقلة |
| المساعد لا يتجاوز التفويض | `has_challenge_permission` يتحقق من قيمة الصلاحية المفوضة؛ إزالة المشارك المفوضة مقيدة بالأعضاء العاديين فقط | اختبار عقد migration ساكن ومراجعة دوال حية | استدعاءات إيجابية/سلبية بحساب مساعد حقيقي |
| المشرف لا يرث سلطة المالك | الدور وحده لا يتجاوز قائمة `permissions`؛ تعديل الأدوار نفسه للمالك فقط؛ إزالة مدير آخر تبقى للمالك | مراجعة دوال حية واختبار ساكن | اختبار سلوكي بدور moderator وصلاحيات متباينة |
| المشارك لا يغير القواعد | تحديث الأهداف والإعدادات يتطلب `manage_rules`، والكتابة المباشرة على `habits` مسحوبة من authenticated | فحص كتالوج GRANT/RLS واختبار ساكن | استدعاء RPC ومحاولة PostgREST مباشرة بجلسة مشارك |
| غير العضو لا يقرأ تحدياً خاصاً | سياسة التحديات الخاصة تعتمد العضوية؛ المنشورات والتعليقات والملفات المرتبطة بالتحدي مقيدة بالعضوية | فحص سياسات RLS الحية واختبار ساكن | قراءة/رفض عبر حساب غير عضو حقيقي |
| لا يمكن تغيير هوية التسجيل | سياسات سجلات اليوم/القراءة والإنجاز تتحقق من `user_id = auth.uid()`؛ validator يرفض `p_user_id` المختلف عن `auth.uid()` | فحص RLS حي واختبار ساكن | محاولة INSERT/UPDATE عبر JWT لحساب آخر |
| لا يمنح المستخدم نفسه نقاطاً أو XP | امتيازات الكتابة المباشرة على دفتر XP غير ممنوحة؛ القراءة لصاحب الصف؛ الأحداث لها مفتاح فريد وتبقى pending دون قيمة | فحص DB يؤكد أن migration 015 غير مطبقة؛ تحليل migration واختبار نصي | تطبيق آمن في PostgreSQL معزول، ثم اختبار RPC بحسابين |
| لا تتكرر نقاط الحدث | قيد UNIQUE على (user_id, source_type, source_key) مع ON CONFLICT DO NOTHING | اختبار ساكن في migration 015 | تكرار الحدث فعلياً في PostgreSQL والتحقق من صف واحد |
| لا يربط تعليق بمنشور من تحدٍّ آخر | شرط تطابق challenge_id وpost_id، ومفتاح أجنبي مركب | فحص DB واختبار ساكن | تجربة إدخال متعمد متجاوز للواجهة |
| لا تُقرأ سجلات شخص آخر | سياسات جداول الإنجاز والنقاط والجوائز تقيد المستخدم بـauth.uid()؛ RPC التقدم والجوائز ذاتية | فحص DB واختبارات ساكنة | اختبار تسريب عبر كل RPC/واجهة باستخدام حسابين |

## اختبارات أُضيفت في هذه الدفعة

الفرع: `fix/challenge-security-scoring-integrity`، PR #6، commit: `b896df6319b522d50ef255b575714ffca04c2eac`.

الملف الجديد: `tests/role-security-contract.test.mjs`. يحتوي عشرة اختبارات ساكنة لعقود الهويات والصلاحيات، التعيين والإزالة، فصل صلاحيات إكمال/أرشفة التحدي، قراءة التحديات الخاصة، طلبات الانضمام، منع تزوير هوية التسجيل، منع الكتابة المباشرة للجداول، اتساق التعليق والمنشور، ودفتر XP.

نتائج GitHub Actions على commit `b896df6`:
- Quality run `46171903672`: Success. فحص npm audit دون ثغرات عالية، واختبارات القواعد 46/46، وفحص TypeScript، وبناء إنتاج Next.js.
- Playwright run `46171903661`: Success، 9/9 smoke checks للمسارات والـruntime.
- Vercel Preview: Success/Ready على commit نفسه.
- جرى إصلاح تعبير اختبار غير مطابق لصياغة SQL الفعلية؛ التشغيل الأول فشل في اختبار واحد من 46، ثم نجح التشغيل على commit التصحيح أعلاه.

هذه الاختبارات تقرأ نص migrations ولا تنفذ SQL. لا تثبت أن PostgreSQL يرفض الطلبات أو يسمح بها في runtime.

## فصل أنواع الاختبار

1. **Static migration contracts:** متاحة وتعمل عبر `npm run test:rules`. تغطي عقوداً نصية ومؤشرات انحدار؛ لا تحاكي PostgreSQL.
2. **Live database read-only inspection:** اكتملت على مشروع Supabase المذكور أعلاه. شملت migrations وكتالوج الجداول وRLS والسياسات وGRANT والدوال وAdvisors.
3. **Isolated PostgreSQL integration:** لم تُنفذ. لا يتوفر في بيئة العمل الحالية `psql` أو `postgres/initdb` أو Docker أو Supabase CLI. لم ننشئ فرع قاعدة بيانات أو مشروعاً جديداً مدفوعاً. لم نرسل أي DDL/DML إلى البيئة المتصلة.
4. **Multi-account acceptance:** لم تُنفذ. لا يوجد تحقق بجلستين حقيقيتين منفصلتين للمالك والمساعد والمشرف والمشارك وغير العضو. لا تعتبر Playwright smoke دليلاً على هذا المستوى.
5. **Android/PWA/load:** لم تُنفذ اختبارات Android أو اختبار حمل موثوق لنحو 50 مشاركاً.

## عناصر محجوبة أو تتطلب قرار منتج

- **D-062:** صفحة الملف الشخصي الحالية في PR #12 ذاتية وخاصة بالحساب المسجل. الرؤية العامة/للأصدقاء/الخاصة لم تُنفذ في قاعدة البيانات. لا توجد علاقة أصدقاء. قبل تنفيذ «للأصدقاء فقط» يلزم تعريف علاقة الصداقة وسياسة تكوينها.
- **D-078 وD-079:** لم يوجد نموذج مجموعة أو عضوية مجموعة أو أدوار مجموعة أو دعوة جماعية. لا يمكن بناء الدعوات والصفحة على `challenge_members` دون اختراع نموذج المنتج. يجب تحديد ما إذا كانت المجموعة كياناً مستقلاً عن التحدي.
- **Migration 015:** موجودة على فرع PR #6 فقط، وغير مسجلة في DB، ولا تُطبق دون PostgreSQL معزول وموافقة صريحة قبل أي قاعدة مشتركة.
- إعداد leaked-password protection يحتاج قراراً منفصلاً بشأن إعدادات Auth وخطة Supabase؛ لم يتغير.

## ضوابط لا تتغير

لا تدمج PR #5 أو #6 أو #7 أو #12 دون موافقة. لا تطبق migrations على أي قاعدة مشتركة أو إنتاجية. لا تنشئ مشروعاً أو فرع قاعدة مدفوعاً. لا تحذف أو تعدل بيانات المستخدمين. لا تعتبر اختبار الواجهة أو النصوص الساكنة إثباتاً لاختبار الأدوار الحية.


## تدقيق تكميلي — صلاحيات الكتابة على التحديات والملفات الشخصية

### نتيجة مؤكدة من قاعدة البيانات الحية

- صلاحية تعديل سجل `challenges` لم تعد عامة على مستوى الجدول. الاستعلام الحي عن الامتيازات أظهر `SELECT` للجدول، وامتياز `UPDATE` على عمودين فقط: `reading_book` و`weekly_reading_goal`. Migration `p0_security_scoring_integrity` تسحب الامتيازات العامة ثم تعيد هذين العمودين فقط، وسياسة `challenge_update_owner` تقيد الصف بمالك التحدي. لم يظهر امتياز UPDATE مباشر على حقول status أو owner_user_id أو title أو تواريخ التحدي.
- سياسة `challenge_posts_announcement_permission_guard` في قاعدة البيانات الحية معلّمة `RESTRICTIVE`، وليست سياسة سماح مستقلة. شرطها يجمع مع سياسة إدراج المنشور بواسطة AND، لذلك لا يستطيع المشارك العادي نشر إعلان رسمي من خلال تجاوز السياسات المتعددة.
- صلاحية دفتر XP لا توجد على DB الحية لأن migration 015 غير مطبقة؛ لا توجد حالياً قدرة عميل على كتابة دفتر XP غير الموجود.

### إصلاح إضافي أُضيف إلى PR #6

الاستعلام الحي أظهر أن authenticated يملك امتيازات جدولية `INSERT`, `DELETE`, و`UPDATE` على `profiles`. سياسات RLS الحية لم تتضمن سياسات INSERT أو DELETE، لذلك تمنع RLS هذه العمليات حالياً؛ مع ذلك تبقى الامتيازات غير الضرورية واسعة.

أُضيفت migration رقم 016:
`supabase/migrations/20261128183000_harden_profile_column_privileges.sql`

وهي تسحب من `PUBLIC`, `anon`, و`authenticated` امتيازات INSERT وDELETE وUPDATE على جدول profiles، ثم تمنح authenticated تحديث عمود `display_name` فقط. يتوافق ذلك مع واجهة الإعدادات الحالية التي تحدث الاسم الظاهر فقط، ويترك إنشاء الملف وصورة الحساب والطوابع الزمنية من جانب الخادم. لا تمنح هذه migration العميل كتابة `avatar_url`؛ عند إضافة رفع الصورة يجب تصميم Storage وسياسة تحديث آمنة في دفعة مستقلة.

أُضيف اختبار ساكن يتحقق من:
- سحب INSERT وDELETE.
- سحب UPDATE العام وعلى مستوى كل الأعمدة.
- منح UPDATE(display_name) فقط.
- بقاء سياسة `profile_update_self` مرتبطة بـ`auth.uid()`.

migration 016 واختبارها موجودان في فرع PR #6 فقط، ولم يطبقا على قاعدة Supabase الحية. لا يزال الاختبار الساكن بديلاً غير مكافئ لاختبار PostgreSQL.

### نتائج CI بعد آخر تحديثات PR #6

على commit `39919509f0f764aeed106053d7c0a20219f06f97`:
- Quality run `46172793874`: Success، 54 اختباراً ناجحاً، npm audit دون ثغرات عالية، TypeScript Success، وProduction Build Success.
- Playwright run `46172793860`: Success، 9/9 smoke checks.
- Vercel Preview: Success.
- PR #6: Open / Draft / mergeable، هدفه `feat/challenge-platform-foundation`. لم يُدمج.

على رأس PR #12 `d5b21e7b47c6f73ec28737a8a9c8aadbf51bb43c` بعد مزامنته مع PR #6:
- أصبحت القاعدة متزامنة: ahead 5 / behind 0 مقارنة برأس PR #6، وmergeable=true.
- Vercel Preview: Success.
- Quality وPlaywright أعادا التشغيل على هذا الرأس وكانا قيد التنفيذ عند تدوين هذا التحديث؛ يجب فحص النتيجة النهائية قبل تسجيلهما Success.

## ملاحظة خصوصية قائمة — D-062

RPC `get_challenge_leaderboard` يتحقق من عضوية المستدعي قبل القراءة، ثم يعيد صفوف المنافسة لكل أعضاء التحدي: المعرف والاسم والصورة والنقاط ونسبة الالتزام والأيام الكاملة وعدد الإنجازات وصفحات القراءة وأفضل سلسلة. هذا الوصول مقيد بعضوية التحدي، لكنه لا يطبق مستويات رؤية الملف الشخصي D-062 بعد.

كذلك تسمح سياسة `profiles_select_self_or_challenge_peers` حالياً بقراءة صف profile لصاحب الحساب أو لمن يشاركه تحدياً؛ لا يوجد جدول أصدقاء أو مستوى خصوصية مخزن في قاعدة البيانات الحية. الملف الشخصي في PR #12 ذاتي فقط ولا يطلب ملف مستخدم آخر، وهذا أفضل من عرض عام غير مكتمل، لكنه لا يغلق سؤال ظهور المؤشرات التنافسية داخل لوحة الترتيب.

لا توسع هذا السطح قبل اعتماد نطاق المعلومات التي تبقى مرئية للمنافسين عندما يختار صاحب الحساب «خاص» أو «للأصدقاء فقط»، وتعريف علاقة الصداقة. تبقى السجلات اليومية والمذكرات الخاصة محمية بسياسات owner-only، ولا تعاد من RPC لوحة الترتيب.


## نتيجة الاختبار الفعلي — PostgreSQL معزول، 28 نوفمبر 2026

تم الانتقال من مراجعة SQL الساكنة فقط إلى تشغيل migrations وسيناريوهات قواعد البيانات على PostgreSQL 17 حقيقي داخل GitHub Actions. بيئة الاختبار مؤقتة وتُنهى بعد تشغيل الوظيفة؛ لم تتصل بمشروع Supabase الحي.

### التنفيذ والنتيجة

- الملف `tests/postgres/run.sh` ينشئ تجهيز Auth محدوداً (schema auth، جدول auth.users، ودالة auth.uid تعتمد على claim subject)، ثم يطبق جميع ملفات migrations بترتيبها.
- الملف `tests/postgres/security-integration.sql` ينفذ الاختبارات بهويات مستقلة تحت دور PostgreSQL `authenticated` وsubject مختلف لكل مستخدم. أدوار الاختبار: owner، assistant، moderator، member، non-member.
- تم توصيل التشغيل إلى Quality workflow باستخدام خدمة PostgreSQL 17 مؤقتة، وأضيف script `npm run test:postgres`.
- على PR #6 commit `a15c41cf10a38c05e18f229796d91088f2a3f9a7`:
  - Quality run `46173684460`: Success.
  - Playwright E2E run `46173684406`: Success، 9/9.
  - Vercel Preview status: Success.
  - خطوة تطبيق migrations واختبارات PostgreSQL: Success، وسطر الخروج سجل `PASS: isolated PostgreSQL migration and authorization integration tests`.
  - `npm run test:rules`: 54/54، `npm audit`: صفر ثغرات عالية، TypeScript وProduction build: Success.

### حالات الاختبار المنفذة على قاعدة PostgreSQL

1. المالك يستطيع إدارة تعيين أدوار المساعدين، وتحديث اسمه الظاهر فقط في profiles، وتحديث القراءة في challenge. محاولات تغيير challenge status/title مباشرة، أو تغيير avatar_url، أو INSERT/DELETE profiles رفضها PostgreSQL. محاولة تحديث صف مستخدم آخر لم تُحدّث أي صف.
2. المساعد يملك فقط `manage_rules` و`manage_join_requests` اللتين فوضهما المالك. نجح في إضافة هدف ومراجعة طلب بعد أن مُنح التفويض، وفشلت محاولات تعيين صلاحيات لنفسه أو للآخرين، وإنهاء التحدي، وإزالة عضو دون manage_members، وحذف منشور دون moderate_posts.
3. المشرف يملك `moderate_posts` فقط. نجح في حذف منشور بواسطة الإشراف، وفشلت محاولات تعديل القواعد ونشر إعلان رسمي دون `publish_posts`. لم يحصل على صلاحية مالك بمجرد قيمة الدور.
4. المشارك لم يستطع إنشاء أهداف أو تعديل العضويات أو تعريف habits أو إدراج طلب انضمام مؤكد أو تزوير user_id. أنشأ إنجازاً بقيمة points_awarded مزيفة 999، لكن trigger استبدلها بقيمة الهدف الفعلية 7. تحديث نقاط الإنجاز مباشرة رُفض، والتسجيل المكرر فشل بالقيد الفريد.
5. لا يستطيع المشارك الكتابة في دفتر XP أو وضع مبلغ awarded بنفسه. بعد إنهاء التحدي، أُنشئ لكل عضو حدث completion واحد بحالة `pending_policy` ومبلغ null. إعادة UPDATE إلى completed لم تضاعف الأحداث. remained XP العام صفراً.
6. غير العضو لم يستطع قراءة صف تحدٍّ خاص أو المنشورات الخاصة أو ملف حساب لا يشاركه تحدياً، ولم يستطع استدعاء get_challenge_members أو get_challenge_leaderboard للتحدي الخاص.
7. تطابق التعليق والمنشور والتحدي اختُبر: تعليق يربط منشوراً من تحدٍّ آخر رُفض، وتعليق سليم ضمن التحدي نفسه قُبل.
8. طلب الانضمام العام لم يُدرج مباشرة بحالة approved؛ أُنشئ من RPC بحالة pending، ثم راجعه المساعد المفوض. محاولة إعادة المراجعة، أو المراجعة بواسطة عضو عادي، رُفضت.

### الدقة والحدود

- هذا اختبار حقيقي لـPostgreSQL migrations وRLS وGRANT وtriggers وRPCs على قاعدة مؤقتة فارغة، وليس مجرد تحليل نصوص أو Playwright smoke.
- يستخدم الاختبار طبقة توافقية مصغرة لـSupabase Auth، ولا يدعي أنه اختبر جميع خصائص Supabase Auth أو Storage أو Data API أو إعدادات المشروع المُستضاف.
- لا توجد هويات مستخدمين حقيقية في قاعدة Supabase الحية، ولم تُستخدم حسابات المنتج. اختبار الدور هنا منفصل عن قبول المستخدمين النهائي بحسابات التطبيق وواجهاته.
- migration 015 و016 طُبقتا على PostgreSQL المؤقت فقط. قاعدة Supabase الحية ما زالت عند 14 migration ولا تحتوي `user_xp_ledger`؛ لم يتم تطبيق أي migration على Supabase.
- نجاح 9 Playwright smoke checks لا يثبت قبول المصادقة أو الإشعارات أو رفع الصور أو الملف الشخصي العام أو السعة 50 مستخدماً.

## تحديث PR #12 بعد مزامنته مع PR #6

- PR #12 حالياً مبني على الرأس `a15c41cf10a38c05e18f229796d91088f2a3f9a7` الخاص بـPR #6 عبر merge commit `da41824619387bfe53d7a82c3d464f975f9ff258`.
- مقارنة PR #6 → PR #12: ahead 6 / behind 0، وGitHub يعرض mergeable=true.
- Quality/Playwright/Vercel للرأس الجديد كانت قيد التشغيل/الانتظار عند توثيق هذا السطر. أعد التحقق قبل اعتبار PR #12 أخضر.

## ملف المنتج والخصوصية — ما زال غير مغلق

- migration 016 موجودة بالفرع فقط: authenticated يمكنه تعديل `profiles.display_name` فقط. لا يوجد تحديث مباشر للصورة عبر الجدول.
- D-062 لم ينفذ بعد. سياسة profiles الحية تسمح بمن يشارك المستخدم التحدي برؤية صف الملف التعريفي؛ ولا توجد علاقة صداقة أو أعمدة privacy. لا تعرض صفحة عامة لمستخدم آخر حتى حسم علاقة الأصدقاء وحدود رؤية leaderboard.
- لوحة الترتيب للعضو تعيد المؤشرات التنافسية لأعضاء نفس التحدي. هذا مقصود للمنافسة حالياً، لكن أثر خيار «خاص» أو «للأصدقاء فقط» على هذه الحقول يحتاج قراراً صريحاً.
- D-078/D-079 غير منفذين؛ لا يوجد كيان group أو group_members أو group roles أو group invitations في القاعدة.

## اختبار anon وSECURITY DEFINER — تم التحقق فعلياً

أضيفت إلى tests/postgres/security-integration.sql اختبارات قاعدة بيانات إضافية:
- تفحص كل SECURITY DEFINER function في public، وتفشل إذا كان has_function_privilege('anon', function, 'EXECUTE') صحيحاً؛ هذا يكشف التنفيذ المباشر أو التنفيذ الموروث من PUBLIC.
- تتحقق من وجود search_path مثبت لكل دالة SECURITY DEFINER.
- تنشئ جلسة بدور anon وتتحقق من عدم كشف صفوف التحديات الخاصة ومن رفض استدعاء RPC لوحة الترتيب المخصص للمستخدمين المسجلين.

على رأس PR #6 931b97d059754cee0e0b30252275268d3c607b22 نجحت Quality وPlaywright وVercel؛ خطوة PostgreSQL نجحت، وفحوص القواعد 54/54.

على رأس PR #12 f12d1407d6cd5e6a4f287c9558e1deadbf34ea73 نجحت Quality وPlaywright وVercel؛ خطوة PostgreSQL نجحت، وفحوص القواعد 56/56، وPlaywright 10/10. تم التأكد من أن Workflow PR #12 يحتوي بالفعل على خدمة PostgreSQL 17 بعد تصحيح workflow كان قد فقد هذا الجزء عند مزامنة فرع الملف الشخصي.

### فصل أنواع التحقق

- ساكن: 54/54 على PR #6، و56/56 على PR #12؛ هذه assertions على قواعد التطبيق وملفات migration.
- PostgreSQL runtime معزول: نجاح فعلي بتطبيق 16 migration على PostgreSQL 17 مؤقت وتنفيذ سيناريوهات owner/assistant/moderator/member/non-member/anon، RLS، GRANT، trigger، idempotency، XP، comments وSECURITY DEFINER.
- Playwright: PR #6 9/9، PR #12 10/10، PR #7 9/9. جميعها smoke checks للمسارات والـruntime، ولا تثبت قبولاً كاملاً بحسابات المستخدمين الحقيقية.
- Supabase المستضافة: فحص كتالوج قراءة فقط. لا يزال سجل المشروع المتصل يحتوي 14 migration، ولا يوجد user_xp_ledger؛ لم يطبق 015 أو 016.
- قبول حسابات حقيقية / Auth / Storage / Android / 50 مستخدماً: لم ينفذ بعد.

### أحدث سلسلة الفروع

- #5: feat/challenge-platform-foundation → main, head 8c3cb17.
- #6: fix/challenge-security-scoring-integrity → feat/challenge-platform-foundation, head 931b97d.
- #12: feat/competitive-self-profile → fix/challenge-security-scoring-integrity, head f12d140, ahead 8 / behind 0.
- #7: chore/professional-workspace-setup → main, head b4e8972.
- كل PR ما زال مفتوحاً؛ #5/#6/#12 Draft، و#7 Ready for review. لم يحدث دمج إلى main.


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
