"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import {
  Award, BookOpen, CalendarDays, CheckCircle2, Flame, Medal,
  ShieldCheck, Star, Target, Trophy, UserRound,
} from "lucide-react";
import { useApp } from "@/components/app-provider";
import { Card, EmptyState, LoadingState, Notice, PageTitle, StatCard } from "@/components/ui";
import { getSupabaseBrowserClient } from "@/lib/supabase/client";
import { initials, number } from "@/lib/format";
import { formatArabicDate } from "@/lib/format";
import type { MyAward, MyProgress } from "@/lib/types";

const badgeCatalog = [
  { key: "first_step", title: "الخطوة الأولى", description: "أول إنجاز مسجل.", icon: Star },
  { key: "streak_7", title: "أسبوع من الانضباط", description: "سبعة أيام متتالية.", icon: Flame },
  { key: "streak_30", title: "ثلاثون يوماً من الثبات", description: "ثلاثون يوماً متتالياً.", icon: Trophy },
  { key: "tasks_100", title: "مئة إنجاز", description: "إكمال مئة هدف.", icon: Target },
  { key: "pages_100", title: "قارئ نشط", description: "قراءة مئة صفحة.", icon: BookOpen },
];

const statusLabels: Record<string, string> = {
  open: "مفتوح",
  active: "نشط",
  paused: "متوقف مؤقتاً",
  completed: "مكتمل",
  archived: "مؤرشف",
};

const roleLabels: Record<string, string> = {
  owner: "المنشئ",
  moderator: "مشرف",
  assistant: "مساعد",
  member: "مشارك",
};

export default function ProfilePage() {
  const { user, profile, challenges, memberships } = useApp();
  const [progress, setProgress] = useState<MyProgress | null>(null);
  const [awards, setAwards] = useState<MyAward[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    if (!user) return;
    let live = true;

    const load = async () => {
      setLoading(true);
      setError("");
      const supabase = getSupabaseBrowserClient();
      const [progressResult, awardsResult] = await Promise.all([
        supabase.rpc("get_my_progress"),
        supabase.rpc("get_my_awards"),
      ]);

      if (!live) return;

      if (progressResult.error) {
        setError(progressResult.error.message);
      } else {
        setProgress((progressResult.data?.[0] as MyProgress | undefined) ?? null);
      }

      if (awardsResult.error) {
        setError((current) => current || awardsResult.error.message);
      } else {
        setAwards((awardsResult.data || []) as MyAward[]);
      }

      setLoading(false);
    };

    void load().catch((cause: unknown) => {
      if (!live) return;
      setError(cause instanceof Error ? cause.message : "تعذّر تحميل الملف الشخصي.");
      setLoading(false);
    });

    return () => { live = false; };
  }, [user]);

  if (loading) return <LoadingState label="جارٍ تحميل ملفك التنافسي…" />;

  const earned = new Set((progress?.achievements || []).map((item) => item.key));
  const orderedChallenges = [...challenges].sort((a, b) => b.start_date.localeCompare(a.start_date));

  return (
    <div>
      <PageTitle
        title="ملفي التنافسي"
        subtitle="ملخص إنجازاتك وخبرتك وسجل مشاركاتك في تحدّي."
      />

      {error && <Notice tone="error">{error}</Notice>}

      <Card style={{ marginBottom: 15 }}>
        <div style={{ display: "flex", alignItems: "center", gap: 16, flexWrap: "wrap" }}>
          {profile?.avatar_url ? (
            // Profile images are optional; the initials remain the fallback.
            <img
              src={profile.avatar_url}
              alt=""
              width={88}
              height={88}
              style={{ width: 88, height: 88, borderRadius: 22, objectFit: "cover", border: "1px solid var(--line)" }}
            />
          ) : (
            <div
              aria-label="الصورة الشخصية غير مضافة"
              style={{ width: 88, height: 88, borderRadius: 22, display: "grid", placeItems: "center", background: "var(--blue2)", color: "var(--blue)", fontSize: 30, fontWeight: 800 }}
            >
              {initials(profile?.display_name)}
            </div>
          )}
          <div style={{ flex: 1, minWidth: 180 }}>
            <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
              <h2 style={{ margin: 0, fontSize: 22 }}>{profile?.display_name || "مشارك"}</h2>
              <span className="challenge-tag"><UserRound size={14} /> حسابك</span>
            </div>
            <p style={{ margin: "8px 0 0", color: "var(--muted)", fontSize: 12 }}>
              عضو منذ {formatArabicDate(user?.created_at || new Date().toISOString(), { day: "numeric", month: "long", year: "numeric" })}
            </p>
          </div>
          <div style={{display:"flex",gap:8,flexWrap:"wrap"}}><Link className="btn btn-secondary" href="/settings">تعديل بيانات الحساب</Link><Link className="btn btn-ghost" href={`/u/${user?.id}`}>معاينة الملف</Link></div>
        </div>
      </Card>

      <div className="stats-grid">
        <StatCard label="الخبرة العامة" value={number(progress?.xp || 0)} hint="XP المعتمدة فقط" icon={<Award size={20} />} tone="blue" />
        <StatCard label="الإنجازات المسجلة" value={number(progress?.completed_tasks || 0)} hint="عبر تحدياتك" icon={<CheckCircle2 size={20} />} tone="green" />
        <StatCard label="أيام النشاط" value={number(progress?.active_days || 0)} hint="أيام سجلت فيها إنجازاً" icon={<CalendarDays size={20} />} tone="amber" />
        <StatCard label="التحديات" value={number(memberships.length)} hint="عضوياتك الحالية والتاريخية" icon={<Trophy size={20} />} tone="slate" />
      </div>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading">
          <div><h3>المستوى العام</h3><p>مرتبط بنظام XP وليس بنقاط ترتيب التحديات.</p></div>
          <Medal size={22} />
        </div>
        <div style={{ borderRadius: 13, padding: 15, background: "var(--blue2)", color: "var(--blue)" }}>
          <strong style={{ display: "block", fontSize: 15 }}>اسم المستوى ورقمه قيد الاعتماد</strong>
          <p style={{ margin: "6px 0 0", color: "var(--muted)", fontSize: 12, lineHeight: 1.8 }}>
            لم تُعتمد بعد أوزان الخبرة وعتبات الانتقال بين المستويات. لن نعرض مستوى أو رقماً تقديرياً قبل تثبيت قواعده.
          </p>
        </div>
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading">
          <div><h3>الشارات التي حصلت عليها</h3><p>تُعرض الشارات التي سجلها النظام بناءً على إنجازاتك.</p></div>
          <Award size={22} />
        </div>
        {badgeCatalog.some((badge) => earned.has(badge.key)) ? (
          <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit,minmax(190px,1fr))", gap: 10 }}>
            {badgeCatalog.filter((badge) => earned.has(badge.key)).map((badge) => {
              const Icon = badge.icon;
              return (
                <div key={badge.key} style={{ display: "flex", alignItems: "center", gap: 11, border: "1px solid var(--line)", borderRadius: 13, padding: 13 }}>
                  <div className="habit-icon"><Icon size={20} /></div>
                  <div><strong>{badge.title}</strong><small style={{ display: "block", color: "var(--muted)", marginTop: 4 }}>{badge.description}</small></div>
                </div>
              );
            })}
          </div>
        ) : (
          <EmptyState title="لم تحصل على شارة بعد" text="ستظهر الشارات هنا عند استيفاء شروط الإنجاز." />
        )}
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading">
          <div><h3>جوائز المنافسة</h3><p>المراكز التي حصلت عليها في التحديات المكتملة.</p></div>
          <Trophy size={22} />
        </div>
        {awards.length ? (
          <div style={{ display: "grid", gap: 9 }}>
            {awards.map((award) => (
              <div key={award.challenge_id} style={{ display: "flex", alignItems: "center", gap: 12, border: "1px solid var(--line)", borderRadius: 12, padding: 13 }}>
                <div className="habit-icon"><Trophy size={19} /></div>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <strong>{award.challenge_title}</strong>
                  <small style={{ display: "block", color: "var(--muted)", marginTop: 4 }}>
                    {award.place === 1 ? "المركز الأول" : award.place === 2 ? "المركز الثاني" : "المركز الثالث"} · {number(award.points)} نقطة
                  </small>
                </div>
                <small className="muted-line">{formatArabicDate(award.awarded_at, { day: "numeric", month: "short", year: "numeric" })}</small>
              </div>
            ))}
          </div>
        ) : (
          <EmptyState title="لا توجد جوائز بعد" text="تظهر جوائزك هنا بعد إكمال تحدٍّ وتحقيق مركز مؤهل." />
        )}
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div className="section-heading">
          <div><h3>سجل التحديات</h3><p>التحديات التي أنت عضو فيها، مع دورك وحالتها.</p></div>
          <Target size={22} />
        </div>
        {orderedChallenges.length ? (
          <div style={{ display: "grid", gap: 10 }}>
            {orderedChallenges.map((challenge) => {
              const membership = memberships.find((item) => item.challenge_id === challenge.id);
              return (
                <Link
                  href={`/challenges/${challenge.id}`}
                  key={challenge.id}
                  style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap", border: "1px solid var(--line)", borderRadius: 13, padding: 13 }}
                >
                  <div style={{ minWidth: 0 }}>
                    <strong>{challenge.title}</strong>
                    <small style={{ display: "block", color: "var(--muted)", marginTop: 5 }}>
                      {formatArabicDate(challenge.start_date, { day: "numeric", month: "short", year: "numeric" })} — {formatArabicDate(challenge.end_date, { day: "numeric", month: "short", year: "numeric" })}
                    </small>
                  </div>
                  <div style={{ display: "flex", gap: 7, alignItems: "center", flexWrap: "wrap" }}>
                    <span className="challenge-tag">{roleLabels[membership?.role || "member"] || "مشارك"}</span>
                    <span className="date-pill">{statusLabels[challenge.status] || challenge.status}</span>
                  </div>
                </Link>
              );
            })}
          </div>
        ) : (
          <EmptyState title="لا توجد تحديات في السجل" text="ستظهر هنا التحديات التي تنضم إليها أو تنشئها." />
        )}
      </Card>

      <Card style={{ marginTop: 15 }}>
        <div style={{ display: "flex", gap: 10, alignItems: "flex-start" }}>
          <ShieldCheck size={21} color="var(--blue)" />
          <div>
            <strong>خصوصية الملف الشخصي</strong>
            <p style={{ margin: "5px 0 0", color: "var(--muted)", fontSize: 12, lineHeight: 1.8 }}>
              تتحكم في ظهور ملفك من الإعدادات: للجميع أو للأصدقاء المقبولين أو لك وحدك. أما سجل التحديات الخاصة فلا يظهر للآخرين، ولا تكشف عضوية التحدي مذكرتك الشخصية أو بياناتك خارج نطاقه.
            </p>
          </div>
        </div>
      </Card>
    </div>
  );
}
