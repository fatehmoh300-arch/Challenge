"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { useParams } from "next/navigation";
import { Award, CalendarDays, ShieldCheck, Trophy, UserRound } from "lucide-react";
import { Card, EmptyState, LoadingState, PageTitle, StatCard } from "@/components/ui";
import { getSupabaseBrowserClient, isSupabaseConfigured } from "@/lib/supabase/client";
import { formatArabicDate, initials, number } from "@/lib/format";
import type { VisibleProfile } from "@/lib/types";

const badgeNames: Record<string, string> = {
  first_step: "الخطوة الأولى",
  streak_7: "أسبوع من الانضباط",
  streak_30: "ثلاثون يوماً من الثبات",
  tasks_100: "مئة إنجاز",
  pages_100: "قارئ نشط",
};

const statusNames: Record<string, string> = {
  open: "مفتوح",
  active: "نشط",
  paused: "متوقف مؤقتاً",
  completed: "مكتمل",
  archived: "مؤرشف",
};

export default function PublicProfilePage() {
  const params = useParams<{ id: string }>();
  const profileId = params.id;
  const [profile, setProfile] = useState<VisibleProfile | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;

    const load = async () => {
      setLoading(true);
      setError("");
      if (!isSupabaseConfigured()) {
        setError("الخدمة غير مهيأة حالياً.");
        setLoading(false);
        return;
      }

      const { data, error: queryError } = await getSupabaseBrowserClient().rpc(
        "get_visible_profile",
        { p_profile_user_id: profileId },
      );

      if (!live) return;
      if (queryError) {
        setError("تعذّر تحميل الملف الشخصي حالياً.");
        setProfile(null);
      } else {
        const rows = (data || []) as unknown as VisibleProfile[];
        setProfile(rows[0] ?? null);
      }
      setLoading(false);
    };

    void load().catch(() => {
      if (!live) return;
      setError("تعذّر الاتصال بالخدمة.");
      setLoading(false);
    });

    return () => {
      live = false;
    };
  }, [profileId]);

  if (loading) return <LoadingState label="جارٍ تحميل الملف الشخصي…" />;

  if (!profile) {
    return (
      <main dir="rtl" style={{ maxWidth: 760, margin: "0 auto", padding: "32px 16px" }}>
        <Card>
          <div style={{ display: "flex", alignItems: "center", gap: 10, marginBottom: 12 }}>
            <ShieldCheck size={23} />
            <h1 style={{ fontSize: 20, margin: 0 }}>الملف غير متاح</h1>
          </div>
          <p style={{ color: "var(--muted)", lineHeight: 1.9 }}>
            {error || "هذا الملف غير موجود أو أن صاحبه لم يسمح لك برؤيته."}
          </p>
          <Link className="btn btn-primary" href="/">العودة إلى الرئيسية</Link>
        </Card>
      </main>
    );
  }

  const achievements = profile.achievements || [];
  const awards = profile.awards || [];
  const history = profile.challenge_history || [];

  return (
    <main dir="rtl" style={{ maxWidth: 900, margin: "0 auto", padding: "24px 16px 44px" }}>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 12, flexWrap: "wrap", marginBottom: 18 }}>
        <Link href="/" className="brand-lockup" style={{ textDecoration: "none", color: "inherit" }}>
          <span className="brand-mark">C</span><span><strong>تحدّي</strong><small>CHALLENGE</small></span>
        </Link>
        <Link href="/login" className="btn btn-secondary">تسجيل الدخول</Link>
      </div>

      <PageTitle title="الملف التنافسي" subtitle="المعلومات التي يسمح صاحب الحساب بمشاركتها." />

      <Card style={{ marginBottom: 15 }}>
        <div style={{ display: "flex", alignItems: "center", gap: 16, flexWrap: "wrap" }}>
          {profile.avatar_url ? (
            <img
              src={profile.avatar_url}
              alt=""
              width={88}
              height={88}
              style={{ width: 88, height: 88, borderRadius: 22, objectFit: "cover", border: "1px solid var(--line)" }}
            />
          ) : (
            <div style={{ width: 88, height: 88, borderRadius: 22, display: "grid", placeItems: "center", background: "var(--blue2)", color: "var(--blue)", fontSize: 30, fontWeight: 800 }}>
              {initials(profile.display_name)}
            </div>
          )}
          <div style={{ flex: 1, minWidth: 180 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
              <h2 style={{ margin: 0, fontSize: 22 }}>{profile.display_name || "مشارك"}</h2>
              <span className="challenge-tag"><UserRound size={14} /> ملف تنافسي</span>
            </div>
            <p style={{ margin: "8px 0 0", color: "var(--muted)", fontSize: 12 }}>
              يعرض هذا الملف بيانات صاحبه المسموح بمشاركتها فقط.
            </p>
          </div>
        </div>
      </Card>

      <div className="stats-grid">
        <StatCard label="الخبرة العامة" value={number(profile.xp)} hint="XP المعتمدة فقط" icon={<Award size={20} />} tone="blue" />
        <StatCard label="الشارات" value={number(achievements.length)} hint="إنجازات سجلها النظام" icon={<Trophy size={20} />} tone="green" />
        <StatCard label="جوائز المنافسة" value={number(awards.length)} hint="المراكز المؤهلة" icon={<CalendarDays size={20} />} tone="amber" />
      </div>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading"><div><h3>المستوى العام</h3><p>يرتبط بالمقدار المعتمد من XP.</p></div></div>
        <div style={{ borderRadius: 13, padding: 15, background: "var(--blue2)", color: "var(--blue)" }}>
          <strong>اسم المستوى ورقمه قيد الاعتماد</strong>
          <p style={{ margin: "6px 0 0", color: "var(--muted)", fontSize: 12, lineHeight: 1.8 }}>
            لم تُعتمد بعد عتبات الانتقال بين المستويات؛ لذلك لا نعرض مستوى تقديرياً.
          </p>
        </div>
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading"><div><h3>الشارات والإنجازات</h3><p>الإنجازات المسجلة في الحساب.</p></div><Award size={21} /></div>
        {achievements.length ? (
          <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit,minmax(180px,1fr))", gap: 10 }}>
            {achievements.map((item) => (
              <div key={item.key} style={{ border: "1px solid var(--line)", borderRadius: 12, padding: 13 }}>
                <strong>{badgeNames[item.key] || item.key}</strong>
                <small className="muted-line" style={{ display: "block", marginTop: 5 }}>
                  {formatArabicDate(item.earned_at, { day: "numeric", month: "short", year: "numeric" })}
                </small>
              </div>
            ))}
          </div>
        ) : (
          <EmptyState title="لا توجد شارات بعد" text="ستظهر الإنجازات هنا عند تسجيلها." />
        )}
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading"><div><h3>جوائز المنافسة</h3><p>الجوائز التي يسمح نطاق الخصوصية بعرضها.</p></div><Trophy size={21} /></div>
        {awards.length ? (
          <div style={{ display: "grid", gap: 9 }}>
            {awards.map((award) => (
              <div key={award.challenge_id} style={{ display: "flex", alignItems: "center", gap: 12, flexWrap: "wrap", border: "1px solid var(--line)", borderRadius: 12, padding: 13 }}>
                <div className="habit-icon"><Trophy size={19} /></div>
                <div style={{ flex: 1, minWidth: 170 }}>
                  <strong>{award.challenge_title}</strong>
                  <small className="muted-line" style={{ display: "block", marginTop: 4 }}>
                    {award.place === 1 ? "المركز الأول" : award.place === 2 ? "المركز الثاني" : "المركز الثالث"} · {number(award.points)} نقطة
                  </small>
                </div>
                <small className="muted-line">{formatArabicDate(award.awarded_at, { day: "numeric", month: "short", year: "numeric" })}</small>
              </div>
            ))}
          </div>
        ) : (
          <EmptyState title="لا توجد جوائز معروضة" text="قد لا توجد جوائز، أو قد تكون مرتبطة بتحديات خاصة." />
        )}
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading"><div><h3>سجل التحديات</h3><p>التحديات التي يسمح صاحب الملف بمشاركتها.</p></div></div>
        {history.length ? (
          <div style={{ display: "grid", gap: 9 }}>
            {history.map((item) => (
              <div key={item.challenge_id} style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 12, flexWrap: "wrap", border: "1px solid var(--line)", borderRadius: 12, padding: 13 }}>
                <div>
                  <strong>{item.challenge_title}</strong>
                  <small className="muted-line" style={{ display: "block", marginTop: 4 }}>
                    {formatArabicDate(item.start_date, { day: "numeric", month: "short", year: "numeric" })} — {formatArabicDate(item.end_date, { day: "numeric", month: "short", year: "numeric" })}
                  </small>
                </div>
                <span className="date-pill">{statusNames[item.status] || item.status}</span>
              </div>
            ))}
          </div>
        ) : (
          <EmptyState title="لا يوجد سجل متاح" text="لا توجد مشاركات يمكن عرضها ضمن إعدادات الخصوصية الحالية." />
        )}
      </Card>

      <p style={{ marginTop: 18, color: "var(--muted)", fontSize: 12, lineHeight: 1.8, textAlign: "center" }}>
        لا يتضمن هذا العرض المذكرات الشخصية أو بيانات التحديات الخاصة للآخرين أو تفاصيلهم اليومية.
      </p>
    </main>
  );
}
