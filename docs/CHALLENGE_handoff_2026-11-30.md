# CHALLENGE — تقرير تسليم الجلسة

**التاريخ:** 30 نوفمبر 2026  
**المستودع:** `fatehmoh300-arch/Challenge`  
**الفرع الذي حُدّثت عليه الوثائق:** `chore/professional-workspace-setup`  
**حالة العمل:** استعادة السياق وتدقيق للقراءة فقط، ثم تحديث وثائق الحالة. لا تغييرات تطبيقية أو قاعدة بيانات.

## 1. آخر نقطة توقف مؤكدة

- `main` ثابت عند `17c534106920c53547f72527ec2db8486245d7fa`؛ وهو ما يزال يخدم إصدار التحدي الثابت القديم.
- تسع PRs مرتبطة بالنطاق الحالي ما زالت مفتوحة: #5، #6، #7، #12، #13، #14، #15، #16، #17. #7 غير Draft؛ بقية PRs المعنية بالإصدار Draft. لم يُدمج شيء في هذه الجلسة.
- رأس التطوير الأحدث هو PR #17 على `ddacc4b8f1f1d966c31ec009336af3c8f67c853b`. PR #17 مبني على PR #16، ورأس #16 يحتوي تاريخ #15؛ يجب الحفاظ على ancestry وعدم إعادة إنشاء أي من هذه التغييرات.
- Vercel Production READY على main القديم؛ Vercel Preview لـ#17 READY على رأس التطوير، وليس نشر Production.

## 2. ما جرى التحقق منه

- تمت مراجعة Master Plan المرفق بصيغتي DOCX/PDF، وتعليمات `AGENTS.md`، وسجل `DECISIONS.md`، و`PROJECT_STATE.md`، و`ROADMAP.md`، و`ARCHITECTURE.md`، و`TESTING.md`، ومصفوفة الأمان وسير العمل في PR #7.
- فُحصت شجرة PR #17 وشجرة PR #7. الملفات `STATUS.md` و`RELEASE_RUNBOOK.md` و`CHANGELOG.md` و`CHALLENGE_handoff_2026-11-29.md` غير موجودة في الأشجار المفحوصة. يوجد `PROJECT_STATE.md` و`ROADMAP.md` في PR #7.
- تم فحص تسعة PRs مفتوحة ورؤوسها، ونتائج CI وancestry بين رؤوس release/auth/community، والنشر الفعلي في Vercel.
- تم فحص المشروعين في Supabase، سجل migrations، الجداول، RLS، صلاحيات RPC ذات الصلة، ونتائج Advisor. جميع الاستعلامات كانت للقراءة فقط.

## 3. النتائج الموثقة

### GitHub وCI

| PR | HEAD المختصر | الحالة | آخر دليل مهم |
|---|---|---|---|
| #5 | `8c3cb176` | Open / Draft | أساس التحديات المتعددة |
| #6 | `70fde517` | Open / Draft | الصلاحيات وسلامة النقاط وXP |
| #7 | `5400c059` | Open | توثيق وبيئة العمل؛ Quality وE2E ناجحان |
| #12 | `44241a13` | Open / Draft | الملف الشخصي الذاتي |
| #13 | `7f3e20ad` | Open / Draft | العلاقات والخصوصية D-062/D-082 |
| #14 | `331fbe28` | Open / Draft | مرشح الإصدار المجمّع؛ E2E على هذا الرأس فشل تاريخياً |
| #15 | `e97cbe4f` | Open / Draft | ربط بيئة اختبار مستقلة وجاهزية Auth |
| #16 | `46ca6dbf` | Open / Draft | هوية الكاتب في المجتمع ضمن خصوصية التحدي |
| #17 | `ddacc4b8` | Open / Draft | إصلاح الجلسة والتنقل والدعوات |

على HEAD PR #17: Quality run `46254818998` ناجح، وQuality push run `46254814620` ناجح، وPlaywright run `46254814662` ناجح. خطوة PostgreSQL 17 المعزولة نجحت ضمن Quality، كما نجحت مراجعة الاعتماديات وقواعد الأعمال وTypeScript وبناء الإنتاج. تقرير PR يسجل 15/15 في Playwright. بالمقابل، PR #14 على HEAD `331fbe28` لديه Playwright run `46198738755` فاشل؛ فشل اختبار تسجيل الحساب على عرض هاتف ضيق بعد نجاح 12 من 13. لا يصح وصف المرشح المجمع بأنه اجتاز الفحوص إلى أن تُختبر نقطة الإصدار النهائية نفسها بعد تسوية سلسلة PRs.

### Vercel

- Production: deployment `dpl_5ARJ9whGJa44ciS22LSoQWiKENNn`، READY، branch `main`، SHA `17c5341`.
- Preview: deployment `dpl_8VEU7VeoLp7NNBB7UDXau6wGocym`، READY، branch `fix/auth-session-navigation-invites`، SHA `ddacc4b`.
- خطة Vercel الظاهرة Hobby؛ SSO مفعّل لمعاينات الفريق خارج custom domains. لم تُجرَ تغييرات على Vercel.

### Supabase والحالة البنيوية

| العنصر | المشروع الأصلي | مشروع الاختبار |
|---|---:|---:|
| Project ref | `clwojdttvbembtfytrbi` | `tzymzlkjcvzeljgganur` |
| الحالة | ACTIVE_HEALTHY | ACTIVE_HEALTHY |
| PostgreSQL | 17.12.0.000 | 17.12.0.002 |
| سجل migrations | 14 | 21 |
| جداول public | 13 | 17 |
| RLS | مفعّل على الجداول المفحوصة | مفعّل على الجداول الـ17 |
| XP/social/profile_visibility/D-083 | غير موجودة | مخططها موجود |
| Auth users | لم يُعتمد هذا العدد في هذا التدقيق | 1 |

مشروع الاختبار على خطة Supabase Free. لا Storage buckets ولا Realtime publication tables ولا Edge Functions وقت الفحص. عدد سجلات `habit_completions` في الاختبار صفر؛ لذلك وجود المخطط لا يعني وجود قبول لمستخدمين حقيقيين.

### خريطة أولية لـ21 migration — ليست تصريحاً بالتطبيق

أسماء سجل الاختبار تطابق أسماء ملفات المصدر حسب اللاحقة، لكن أرقام `version` البعيدة تختلف عن بادئات الملفات. الجدول التالي يثبت مطابقة الاسم والترتيب فقط؛ لا يحتوي سجل Supabase على hash ملف SQL يتيح إثبات التطابق الحرفي.

| ملف المصدر في PR #17 | version في مشروع الاختبار | الاسم المسجل |
|---|---:|---|
| `20261127034306_challenge_schema.sql` | `20261128230057` | challenge_schema |
| `20261127034323_hardening_and_scoring.sql` | `20261128230100` | hardening_and_scoring |
| `20261127034417_advisor_hardening.sql` | `20261128230102` | advisor_hardening |
| `20261127051952_public_challenge_catalog.sql` | `20261128230104` | public_challenge_catalog |
| `20261127052044_public_challenge_policy_tuning.sql` | `20261128230106` | public_challenge_policy_tuning |
| `20261127052243_challenge_creation_and_open_join.sql` | `20261128230108` | challenge_creation_and_open_join |
| `20261127105043_flexible_challenges_progression.sql` | `20261128230111` | flexible_challenges_progression |
| `20261127105319_fix_progress_rpc_output_ambiguity.sql` | `20261128230115` | fix_progress_rpc_output_ambiguity |
| `20261127105346_advisor_indexes_and_policy_cleanup.sql` | `20261128230117` | advisor_indexes_and_policy_cleanup |
| `20261127143339_p0_security_scoring_integrity.sql` | `20261128230119` | p0_security_scoring_integrity |
| `20261127144545_p1_index_and_definer_review.sql` | `20261128230125` | p1_index_and_definer_review |
| `20261127145647_p0_global_privilege_hardening.sql` | `20261128230127` | p0_global_privilege_hardening |
| `20261127150140_fix_comment_insert_policy.sql` | `20261128230129` | fix_comment_insert_policy |
| `20261127150633_p0_revoke_direct_membership_goal_request_writes.sql` | `20261128230131` | p0_revoke_direct_membership_goal_request_writes |
| `20261128172000_separate_general_xp_from_competition.sql` | `20261128230133` | separate_general_xp_from_competition |
| `20261128183000_harden_profile_column_privileges.sql` | `20261128230135` | harden_profile_column_privileges |
| `20261128200000_social_relationships_and_profile_privacy.sql` | `20261128230139` | social_relationships_and_profile_privacy |
| `20261128203000_enforce_profile_read_visibility.sql` | `20261128230141` | enforce_profile_read_visibility |
| `20261128213000_enforce_challenge_scoped_data_visibility.sql` | `20261128230142` | enforce_challenge_scoped_data_visibility |
| `20261128220000_public_profile_visibility_read_rpc.sql` | `20261128230144` | public_profile_visibility_read_rpc |
| `20261128230000_completion_review_workflow.sql` | `20261128230147` | completion_review_workflow |

قاعدة الأصل لديها 14 migration فقط، وتتطابق أرقام أول 14 إصداراً مع بادئات ملفات المصدر، مع اختلاف بعض حقول الاسم المسجل. لا تزال مقارنة SQL الكامل والـschema الفعلي وGRANT/RLS/RPC غير مكتملة. لهذا يمنع `supabase db push` و`db reset` و`migration repair` وأي DDL/DML على الأصل أو المشروع المشترك حتى اكتمال المراجعة وموافقة صريحة.

### D-083 والصلاحيات

الـbackend وواجهة الطابور موجودان في HEAD #17. صفحة الإدارة تستخدم `review_completions` كصلاحية مستقلة وتستدعي RPC للطابور والقرار. في قاعدة الاختبار توجد أعمدة الإثبات والحالة والمراجع، ودوال الطابور/المراجعة لا تسمح بـanon. امتياز authenticated المباشر لـUPDATE على `habit_completions` = false.

نجح اختبار PostgreSQL المعزول لحالات: فرض pending عند طلب مراجعة، منع العميل من تزوير الحالة/المراجع/النقاط، رفض العضو لنفسه، رفض مساعد يملك manage_rules فقط، تمكين مساعد بعد منحه review_completions صراحة، احتساب النقاط بعد القبول، عدم احتساب المرفوض، منع المالك من مراجعة نفسه، ورفض المشرف غير المفوض. لم يُنفذ ذلك على جلسات Auth حقيقية في Supabase المستضافة.

## 4. المشاكل والفجوات المتبقية

1. **P0 — مطابقة migrations:** توجد 21 ملف مصدر مقابل 21 إصدار اختبار بأرقام مختلفة؛ الاسم والترتيب متطابقان، لكن المحتوى/الأثر يحتاجان مطابقة كاملة. لا توجد صلاحية لتنفيذ ترحيل الآن.
2. **P0 — قبول متعدد الحسابات:** يلزم اختبار فعلي للمالك والمساعد والمشرف والعضو وغير العضو/الصديق، خصوصاً D-062/D-082/D-083. CI PostgreSQL معزول ناجح لكنه ليس خدمة Auth مستضافة.
3. **P0 — البريد والجلسات:** لا يوجد دليل على SMTP خارجي حقيقي، وتأكيد بريد، وإعادة إرسال، وتجديد جلسة عبر Android. لم تُغيّر إعدادات Auth أو SMTP.
4. **P0 — الإصدار النهائي:** PR #14 HEAD لديه E2E فاشل؛ يجب إعادة اختبار نقطة الإصدار النهائية بعد ترتيب PRs، مع مراجعة بشرية وPreview على نفس SHA.
5. **P1 — المستويات:** صفحة الإحصائيات في HEAD #17 تحتوي thresholds غير معتمدة 0/100/300/700/1500/3000؛ يجب حجب المستوى المحسوب إلى حين اعتماد القيم، مع إبقاء نقاط XP المعتمدة فقط.
6. **P1 — نطاق V1:** مركز الإشعارات D-028، المذكرة D-053، والمجموعات D-078/079/080 غير مكتملة/غير منفذة وفق الأدلة المتاحة. عتبة إنشاء المجموعة لم تعتمد.
7. **P1/P2 — التشغيل:** Android حقيقي، حمل 50 مشاركاً، Backup/Restore، Storage/صور، وبلاغات المجتمع لم تثبت بعد.

## 5. ما تغير في هذه الجلسة

- تم تحديث `PROJECT_STATE.md` في فرع PR #7، وإنشاء هذا التقرير المؤرخ.
- لم تتغير ملفات التطبيق أو migrations. لم تُنشأ بيانات أو حسابات ولم تُعدل خدمات خارجية.
- فشل استعلام SQL استكشافي واحد لأنه أشار إلى جدولين غير موجودين (`completion_review_requests` و`completion_reviews`)؛ لم ينفذ أي كتابة. مخطط المراجعة الفعلي يستعمل `habit_completions` وحقول المراجعة.

## 6. الاختبارات والنتيجة

- GitHub Quality #17: Success (`46254818998` و`46254814620`).
- GitHub Playwright #17: Success (`46254814662`، 15/15 حسب تقرير PR).
- GitHub Quality وPlaywright #7: Success (`46191642027` و`46191641996`).
- GitHub Playwright #14: Failure (`46198738755`) على HEAD أقدم.
- Supabase: استعلامات قراءة فقط وفحوص مخطط وصلاحيات. لم تُشغّل اختبارات كتابة على الخدمتين المستضافتين.
- لم تُنفذ اختبارات Android أو الحمل أو استعادة النسخ أو SMTP الخارجي.

## 7. الموافقات التي لم تُطلب/لم تُستخدم

لا توجد موافقة مستخدمة لدمج PR، أو النشر إلى Production، أو تشغيل Migrations، أو تعديل Production DB أو Auth/SMTP. تبقى كل هذه العمليات متوقفة إلى حين الموافقة الصريحة.

## 8. المهمة التالية المحددة

استكمال **مراجعة مطابقة migrations الـ21**: فتح كل ملف SQL من HEAD #17، توثيق ترتيب التطبيق ومخرجاته، مقارنة الجداول والأعمدة والقيود والفهارس والسياسات وGRANT والدوال والمشغلات في مشروع الاختبار، ثم وضع حكم لكل ملف (مطابق / اختلاف معروف / غير مثبت). لا تنفذ أي Migration أو `db push` أو `db reset` أو `migration repair`. بعد المراجعة، جهّز خطة اختبار قبول حقيقية بخمس هويات على قاعدة الاختبار، مع فصل ما يحتاج إعداد SMTP وموافقة مالك المشروع.


## 9. استكمال المهمة الأولى — المطابقة الفعلية Migrations (30 نوفمبر 2026)

تم إنجاز المطابقة للقراءة فقط على HEAD PR #17: `ddacc4b8f1f1d966c31ec009336af3c8f67c853b`.

### النتيجة

1. تمت قراءة ملفات SQL الـ21 كلها من الفرع. لا يوجد ملف مفقود في شجرة المصدر.
2. Production يسجل 14 migration، وأرقامها الـ14 تطابق بادئات ملفات المصدر 001–014. أول ثلاثة أسماء في سجل Production أسماء تاريخية فقط؛ أرقام الإصدارات صحيحة.
3. Test يسجل 21 migration بأسماء تطابق لواحق ملفات المصدر الـ21 وبالترتيب نفسه، لكن أرقام version مختلفة عن بادئات الملفات في 21/21. سبب إعادة ترقيمها لم يثبت.
4. سجل Supabase لا يحفظ بصمة SQL؛ لذلك تطابق محتوى الملفات حرفياً **غير مثبت**، رغم أن آثار المخطط تتوافق مع الميزات المتوقعة.
5. migrations 015–021 موجودة في Test من حيث الاسم والأثر البنيوي، وغير موجودة في Production؛ وهذا متوقع قبل اعتماد ترقية الإصدار.

### المقارنة البنيوية

| العنصر | Production | Test |
|---|---:|---:|
| جداول public | 13 | 17 |
| الأعمدة | 99 | 127 |
| القيود | 72 | 98 |
| الفهارس | 39 | 52 |
| سياسات RLS | 31 | 35 |
| امتيازات الجداول المسجلة | 118 | 147 |
| دوال public | 32 | 46 |
| Triggers | 13 | 15 |

الفروقات البنيوية الرئيسية في Test هي دفتر XP، المتابعة والصداقة، `profile_visibility`، حقول D-083، قيودها وفهارسها ودوالها. سياسة الملف القديمة في Production تستبدل في Test بسياسة تحترم public/friends/private. كما تغيّر إسقاط بيانات أعضاء التحدي ولوحة المنافسة وفق D-082.

### مراجعة صلاحيات مختارة

- جميع جداول Test الـ17 لديها RLS.
- امتيازات الجدول `profiles` في Test أصبحت SELECT فقط؛ UPDATE محصور في أعمدة محددة، خلافاً لامتيازات الجدول الأوسع في Production.
- `authenticated` لا يملك UPDATE مباشراً على `habit_completions` ولا كتابة مباشرة على `challenge_members` أو `habits`.
- دوال SECURITY DEFINER الـ42 في Test تضبط `search_path` فارغاً، ولم يظهر EXECUTE لـPUBLIC عليها. `get_visible_profile` وحدها تسمح بـanon وفق مسار مقيد بالملف العام.
- D-083 موجود في مخطط Test: صلاحية `review_completions` مستقلة، مراجعة الإثبات تتطلبها، المراجع لا يراجع إنجازه، وTrigger يمنع تزوير النقاط أو حالة المراجعة من الإدخال المباشر. هذا فحص بنية/كود؛ لا يساوي اختباراً بحسابات مستقلة.

### القيود

Test يحتوي مستخدم Auth واحداً وملفاً واحداً وتحدياً واحداً وعضوية واحدة؛ لهذا لم يثبت قبول الأدوار الحية. لم تُختبر رسائل البريد أو Android. لم تُشغّل أي كتابة SQL أو Migration، ولم يتغير Production أو Auth أو Vercel.

الجدول التفصيلي لكل إصدار، وأعداد الفروقات، وتفاصيل RPC وGRANT وRLS موجودة في `docs/SUPABASE_READ_ONLY_AUDIT.md`.

### حكم المهمة الأولى

- ملفات المصدر: **مطابقة من حيث الوجود والعدد** (21/21).
- ترتيب الأسماء: **متطابق** (21/21).
- إصدار Production: **مطابق** لأول 14 ملفاً.
- إصدار Test: **مختلف ويحتاج معالجة** (21/21، والسبب غير مثبت).
- أثر المخطط: **متوافق مع الميزات المتوقعة**، مع فروقات متعمدة بين قاعدة الإصدار المرشح وProduction.
- التطابق الحرفي لمحتوى SQL: **غير مثبت**.
- التشغيل على قواعد Supabase: **لم يحدث**.

### حالة GitHub/CI/Vercel

- PR #17 ما زال مفتوحاً Draft عند HEAD `ddacc4b8f1f1d966c31ec009336af3c8f67c853b`.
- Quality على HEAD #17: run `46254818998`، Success.
- Playwright على HEAD #17: run `46254814662`، Success (push event).
- PR #7 ما زال مفتوحاً وغير Draft. HEAD الحالي قبل تحديث هذه الوثائق `77ee20acdd187932de9b51eef86db2cd9ca93c71`؛ Quality `46507918226` وPlaywright `46507918154` كلاهما Success.
- Vercel Production READY على `main`/SHA `17c534106920c53547f72527ec2db8486245d7fa`. Preview للـ#17 READY على SHA `ddacc4b`. لم يحدث نشر جديد.

### التغييرات التي أجريت في هذه الإضافة

تم تحديث تقرير تدقيق Supabase الموجود فقط، دون إنشاء نسخة مكررة. تم تحديث تقرير التدقيق الحالي، وسيُحدّث ملف الحالة الحالي في فرع التوثيق PR #7. لا توجد تغييرات على الكود أو migrations أو قواعد البيانات.
