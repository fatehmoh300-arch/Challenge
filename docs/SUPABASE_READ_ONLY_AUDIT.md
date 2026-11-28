# تدقيق Supabase للقراءة فقط

تاريخ إعادة التحقق: 28 نوفمبر 2026. هذا التقرير يصف مشروع Supabase النشط الذي أمكن الوصول إليه عبر موصل Supabase. لم يتم إثبات أن هذا المشروع هو قاعدة Production المرتبطة بمتغيرات Vercel.

## 1. نطاق التدقيق

- المشروع: `clwojdttvbembtfytrbi`، الحالة `ACTIVE_HEALTHY`.
- المنطقة: `eu-central-1`.
- إصدار PostgreSQL: `17.12.0.000`.
- تمت قراءة الجداول والأعمدة والمفاتيح الخارجية وسياسات RLS وامتيازات `anon/authenticated` وسجل migrations ودوال PostgreSQL ومشغلاتها، ثم تشغيل Security وPerformance Advisors.
- لم تُنفذ أي كتابة SQL أو DDL أو DML، ولم يُطبق أي migration، ولم تتغير إعدادات Auth أو بيانات المستخدمين.

## 2. حالة المخطط الفعلي

يوجد في مخطط `public` عدد 13 جدول تطبيق، وجميعها لديها RLS مفعّل:

| الجدول | الغرض |
|---|---|
| profiles | بيانات العرض الأساسية للحساب |
| challenges | التحديات وإعداداتها |
| challenge_members | العضويات والأدوار |
| habits | أهداف/عناصر التحدي ونقاطها |
| daily_logs | السجل اليومي |
| habit_completions | الإنجازات ونقاطها المثبتة |
| reading_logs | سجلات القراءة |
| invitations | رموز الدعوات |
| challenge_join_requests | طلبات الانضمام |
| challenge_posts | منشورات التحدي |
| challenge_comments | تعليقات المنشورات |
| user_achievements | الشارات والإنجازات |
| challenge_awards | جوائز التحديات |

لا توجد في قاعدة Supabase المتصلة جداول `user_xp_ledger` أو `user_follows` أو `user_friend_requests` أو `user_friendships`.

## 3. سجل migrations الفعلي

قاعدة البيانات تسجل 14 migration، وآخر إصدار هو `20261127150633`:

1. `20261127034306_challenge_schema`
2. `20261127034323_hardening_and_scoring`
3. `20261127034417_advisor_hardening`
4. `20261127051952_public_challenge_catalog`
5. `20261127052044_public_challenge_policy_tuning`
6. `20261127052243_challenge_creation_and_open_join`
7. `20261127105043_flexible_challenges_progression`
8. `20261127105319_fix_progress_rpc_output_ambiguity`
9. `20261127105346_advisor_indexes_and_policy_cleanup`
10. `20261127143339_p0_security_scoring_integrity`
11. `20261127144545_p1_index_and_definer_review`
12. `20261127145647_p0_global_privilege_hardening`
13. `20261127150140_fix_comment_insert_policy`
14. `20261127150633_p0_revoke_direct_membership_goal_request_writes`

الفجوة بين الكود وقاعدة البيانات مهمة:

| Migration | موجودة في | حالة قاعدة Supabase المتصلة |
|---|---|---|
| 015: فصل XP | PR #6 / سلسلة التطوير | غير مطبقة |
| 016: تضييق صلاحيات أعمدة الملف الشخصي | PR #6 / سلسلة التطوير | غير مطبقة |
| 017: العلاقات الاجتماعية وخصوصية الملف | PR #13 | غير مطبقة |
| 018: فرض خصوصية قراءة profiles | PR #13 | غير مطبقة |
| 019: فرض حدود بيانات التحدي D-082 | PR #13 | غير مطبقة |
| 020: RPC قراءة الملف المرئي | PR #13 | غير مطبقة |

اختبارات GitHub Actions على PostgreSQL 17 المعزول تطبق سلسلة migrations الموجودة في فروع التطوير وتختبرها. هذا لا يعني أن تلك migrations طُبقت على مشروع Supabase المتصل.

## 4. RLS وامتيازات الجداول

- RLS مفعّل على الجداول الـ13 المرصودة.
- جدول `invitations` لديه RLS دون سياسات، ولا يمتلك `anon` أو `authenticated` امتيازات DML مباشرة عليه؛ هو مغلق افتراضياً وتتم إدارة الدعوات عبر RPC.
- `challenge_members` و`habits` و`challenge_join_requests` ممنوحة لـ`authenticated` بصلاحية SELECT فقط.
- `challenges` ممنوحة بصلاحية SELECT فقط على مستوى الجدول؛ تعديلات إعدادات التحدي تمر عبر RPC.
- `habit_completions` تسمح بـSELECT/INSERT/DELETE ولا تسمح بتحديث مباشر؛ Trigger التحقق يثبت `points_awarded` من قيمة الهدف عند الإدخال ويحافظ على القيمة التاريخية عند التحديث.
- `daily_logs` و`reading_logs` تسمح بعمليات CRUD ضمن سياسات المستخدم وعضويته، لكن ذلك لا ينفذ بحد ذاته متطلبات المذكرة الشخصية أو إثبات الإنجاز ومراجعته.
- `challenge_posts` و`challenge_comments` تسمح بالقراءة والإضافة والحذف ضمن سياسات العضوية والمؤلف/المشرف؛ توجد سياسة تقييدية تربط التعليق بالمنشور والتحدي نفسيهما.
- `profiles` ما زال يمنح `authenticated` امتيازات SELECT/INSERT/UPDATE/DELETE على مستوى الجدول. توجد RLS تربط تحديث الصف بصاحب الحساب، لكن المنح لا يقيد أعمدة UPDATE. Migration 016 ثم 017 في PR #6/#13 تضيق هذا النطاق إلى أعمدة الإعداد اللازمة؛ لم تطبقا على هذه القاعدة.

## 5. نتائج أمنية مؤكدة في القاعدة الحالية

### 5.1 XP

الدالتان الحاليتان `get_my_progress()` و`refresh_user_achievements()` تستخدمان `SUM(habit_completions.points_awarded)` لحساب الخبرة، كما أن منطق الإنجازات الحالي يتضمن عتبة `xp_500`.

هذا يخالف الفصل المطلوب بين نقاط المنافسة وXP وفق D-018 وD-019.

PR #6 يتضمن Migration 015 وجدول `user_xp_ledger`، وتختبره PostgreSQL CI؛ لكنه غير موجود في القاعدة المتصلة. لذلك لا تزال القاعدة الحالية غير مطابقة حتى تُنقل التغييرات عبر مسار نشر معتمد.

### 5.2 بيانات المنافسة والأدوار

في الدوال الموجودة حالياً في قاعدة البيانات:

- `get_challenge_leaderboard(p_challenge_id)` تتحقق من عضوية المستدعي، ثم تعيد الاسم والصورة والنقاط **والإحصاءات التفصيلية** مثل الالتزام والأيام المكتملة والإنجازات وصفحات القراءة وأفضل سلسلة.
- `get_challenge_members(p_challenge_id)` تتحقق من عضوية المستدعي، ثم تعيد `role` و`permissions` لجميع أعضاء التحدي.

هذا لا يطابق حدود الرؤية المعتمدة في D-082. عضوية التحدي وحدها لا تمنح الحق في قراءة إحصاءات الآخرين أو بيانات صلاحياتهم الإدارية.

PR #13 يتضمن Migration 019 لتقييد تفاصيل الأداء بصاحبها أو بصاحب صلاحية `view_analytics`، وتقييد الدور والصلاحيات الإدارية بالمالك أو صاحب `manage_members`. التعديل موجود في الفرع واختُبر في PostgreSQL المعزول، لكنه غير مطبق في القاعدة المتصلة.

### 5.3 خصوصية الملف D-062

- جدول `profiles` في القاعدة الحالية لا يحتوي `profile_visibility`.
- سياسة القراءة الحالية `profiles_select_self_or_challenge_peers` تسمح لصاحب الحساب أو لمن يشاركه تحدياً بقراءة صف الملف.
- لا توجد جداول العلاقات الاجتماعية في هذه القاعدة.
- لا توجد RPC `get_visible_profile` في المخطط الحالي.

PR #13 يتضمن migrations 017 و018 و020 لبناء علاقات المتابعة والصداقة، وفرض مستويات `public/friends/private`، وقراءة إسقاط محدود عبر `get_visible_profile`. هذا العمل لم يُطبق على القاعدة المتصلة.

### 5.4 SECURITY DEFINER

أظهر Advisor عدد 22 تحذيراً من نوع `authenticated_security_definer_function_executable`.

الاستعلام المباشر على كتالوج PostgreSQL أكد في الدوال التي فُحصت:
- لا يمتلك `anon` EXECUTE على هذه الدوال.
- `authenticated` يمتلك EXECUTE على واجهات RPC المقصودة.
- `search_path` مضبوط إلى قيمة فارغة أو `pg_catalog` في الدوال الحساسة التي فُحصت.

هذه التحذيرات ليست وحدها دليلاً على ثغرات مؤكدة، لكنها تتطلب مراجعة أمنية لكل دالة ذات صلاحيات مرتفعة واختبار حالات الرفض بحسابات مستقلة. لا يُسمح بإضافة دالة جديدة من نوع SECURITY DEFINER دون فحص EXECUTE وPUBLIC وsearch_path وauth.uid وحدود البيانات المعادة.

## 6. Supabase Advisors

### Security

- 22 تحذيراً لدوال SECURITY DEFINER القابلة للتنفيذ من `authenticated`.
- تحذير واحد: `auth_leaked_password_protection` — حماية كلمات المرور المسرّبة معطلة.
- ملاحظة INFO واحدة: جدول invitations لديه RLS دون سياسة؛ في الحالة الحالية هو مغلق افتراضياً ولا يملك امتيازات مباشرة لأدوار API.

لم يتم تغيير إعداد Auth. تفعيل الحماية يحتاج مراجعة إعدادات المشروع والخطة وموافقة المالك.

### Performance

أظهر Advisor 11 فهرساً غير مستخدم حتى لحظة الفحص. حجم البيانات الحالي منخفض؛ لا تحذفها قبل اختبار الاستعلامات والأداء تحت حمل واقعي.

### Health

لم يرجع Advisor الصحي تحذيرات في الفحص الحالي.

## 7. ما تم التحقق منه في فروع التطوير

في PR #13 ورؤوسه التابعة، توجد تغييرات تعالج جزءاً كبيراً من الفجوات السابقة:

- Migration 015: دفتر XP مستقل، أحداث `pending_policy` دون قيمة رقمية، ومنع تحويل نقاط المنافسة إلى XP تلقائياً.
- Migration 016: تضييق امتيازات أعمدة الملف الشخصي.
- Migration 017: جداول المتابعة وطلبات الصداقة والصداقة المقبولة وRPC محمية.
- Migration 018: فرض رؤية الملف الشخصي على القراءة المباشرة.
- Migration 019: تطبيق D-082 على بيانات أعضاء التحدي ولوحة المنافسة.
- Migration 020: RPC `get_visible_profile` لقراءة إسقاط الملف المصرح به.

على رأس PR #13 `335f5a77b14ca0dc6a1abe8494ff5ed86ecab20a`:
- Quality CI `46188253931`: Success، 61/61 اختبارات قواعد/عقود، npm audit دون ثغرات معلنة، PostgreSQL security integration، TypeScript وProduction Build.
- Playwright `46188253921`: Success، 12/12 smoke checks.
- اختبارات PostgreSQL المعزولة لا تعادل اختبار Supabase Auth/Storage المستضاف أو اختبار Android أو قبول رحلة مستخدم حقيقية متعددة الحسابات.

ملاحظة مراجعة إضافية على Migration 019: اكتُشف أن `habits_done` كان مشتقاً من مجموع `day_points` بدلاً من عدد الإنجازات. عولج ذلك في PR #13 commit `7f3e20ad2f5b54cfee57d753a064c3ab839f3f4f` بإضافة `day_completions` واستخدامه في الحقل، مع اختبار PostgreSQL regression يثبت أن إنجازاً واحداً بقيمة 7 نقاط يعيد العدد 1. Quality `46190498319` وPlaywright `46190503089` نجحا. هذا الإصلاح موجود في الفرع واختُبر معزولاً فقط؛ لم يطبق على Supabase المتصلة.

## 8. النشر والارتباط

- Vercel Production: READY على `main` وcommit `17c534106920c53547f72527ec2db8486245d7fa`.
- Preview للرؤوس التي فُحصت: PR #5 READY، PR #6 READY، PR #12 READY.
- لم يُعثر على Preview مطابق لرأس PR #7 الحالي `f1af7a7` أو PR #13 الحالي `335f5a7` عند الفحص الأخير. سبق أن ظهر حد Vercel المجاني `api-deployments-free-per-day` على PR #13.
- لم يُثبت أن مشروع Supabase النشط هو قاعدة البيانات التي يستخدمها نشر Production؛ لا تستنتج ذلك من الاتصال المتاح أو من وجود متغيرات بيئة غير مرئية.

## 9. قيود التشغيل والقرار

1. لا تطبق migrations 015–020 على هذه القاعدة أو أي قاعدة مشتركة قبل تحديد بيئة Supabase المستهدفة، مطابقة سجلها، وخطة ترحيل واستعادة، وموافقة المالك.
2. لا تستخدم `supabase db push` على الإنتاج.
3. لا تغير إعدادات Auth أو Vercel.
4. أبقِ تقرير قاعدة البيانات للقراءة فقط حتى صدور الموافقة.
5. يجب إعادة تشغيل Advisor وفحوص GRANT/RLS/RPC بعد أي تغيير في بيئة اختبار، ثم بعد أي نشر معتمد.
