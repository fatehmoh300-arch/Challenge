"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import {
  Bell, BellOff, CheckCheck, ChevronLeft, Clock3, Heart,
  MessageCircle, ShieldCheck, Sparkles, Trophy, Users
} from "lucide-react";
import { useApp } from "@/components/app-provider";
import { Button, Card, LoadingState, Notice, PageTitle } from "@/components/ui";
import { getSupabaseBrowserClient } from "@/lib/supabase/client";

type NotificationRow = {
  id: string;
  notification_type: string;
  actor_id: string | null;
  actor_display_name: string | null;
  challenge_id: string | null;
  challenge_title: string | null;
  entity_type: string | null;
  entity_id: string | null;
  title: string;
  body: string;
  is_read: boolean;
  created_at: string;
  read_at: string | null;
};

type Preference = { preference_key: string; enabled: boolean };

const preferenceOptions = [
  { key: "challenge_invites", label: "دعوات التحديات", detail: "تنبيهات الدعوات التي تُوجَّه إلى حسابك." },
  { key: "join_requests", label: "طلبات الانضمام", detail: "طلبات الانضمام وقرارات قبولها أو رفضها." },
  { key: "comments", label: "التعليقات والتفاعلات", detail: "تعليقات جديدة على منشوراتك أو المحادثات التي شاركت فيها." },
  { key: "achievements", label: "الإنجازات والشارات", detail: "الشارات والمحطات التي تحصل عليها." },
  { key: "level_ups", label: "المستويات والترقيات", detail: "إشعارات الترقية عند تفعيل نظام المستويات المعتمد." },
  { key: "challenge_updates", label: "تحديثات التحديات", detail: "تمديد الموعد النهائي أو إنهاء التحدي." },
  { key: "review_decisions", label: "مراجعة الإنجازات", detail: "قرارات اعتماد إثبات الإنجاز أو رفضه." },
  { key: "competition_activity", label: "نتائج المنافسة", detail: "النتائج والجوائز التنافسية الخاصة بك." },
  { key: "social_activity", label: "النشاط الاجتماعي", detail: "طلبات الصداقة وقراراتها." },
];

function notificationHref(row: NotificationRow) {
  if (row.notification_type === "comment" || row.notification_type === "post_reaction") return "/community";
  if (row.notification_type === "join_request") return "/manage";
  if (row.notification_type === "join_result") return "/challenges";
  if (row.notification_type.startsWith("friend_request")) return "/relationships";
  if (row.notification_type === "achievement") return "/achievements";
  if (row.notification_type === "review_decision") return "/review";
  if (row.challenge_id) return "/dashboard";
  return "/notifications";
}

function notificationIcon(type: string) {
  if (type === "comment") return <MessageCircle size={18}/>;
  if (type === "post_reaction") return <Heart size={18}/>;
  if (type === "achievement") return <Sparkles size={18}/>;
  if (type === "competition_award") return <Trophy size={18}/>;
  if (type.startsWith("friend_request")) return <Users size={18}/>;
  if (type === "review_decision") return <ShieldCheck size={18}/>;
  if (type === "join_request" || type === "join_result") return <Users size={18}/>;
  return <Bell size={18}/>;
}

function formatCreatedAt(value: string) {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("ar-DZ", {
    timeZone: "Africa/Algiers",
    dateStyle: "medium",
    timeStyle: "short",
  }).format(date);
}

export default function NotificationsPage() {
  const { user } = useApp();
  const router = useRouter();
  const [notifications, setNotifications] = useState<NotificationRow[]>([]);
  const [preferences, setPreferences] = useState<Preference[]>([]);
  const [loading, setLoading] = useState(true);
  const [savingPreference, setSavingPreference] = useState("");
  const [markingAll, setMarkingAll] = useState(false);
  const [openingId, setOpeningId] = useState("");
  const [error, setError] = useState("");
  const [preferencesError, setPreferencesError] = useState("");

  useEffect(() => {
    let active = true;
    const load = async () => {
      if (!user?.id) return;
      setLoading(true);
      setError("");
      const supabase = getSupabaseBrowserClient();
      const [feedResult, preferenceResult] = await Promise.all([
        supabase.rpc("get_my_notifications", { p_limit: 50 }),
        supabase.rpc("get_my_notification_preferences"),
      ]);
      if (!active) return;
      if (feedResult.error) {
        const missingRpc = feedResult.error.code === "PGRST202" || /could not find the function/i.test(feedResult.error.message || "");
        setError(missingRpc
          ? "قاعدة البيانات لم تُجهّز بعد لمركز الإشعارات. يلزم تطبيق ترحيل notifications_center وتحديث مخطط API."
          : feedResult.error.message || "تعذّر تحميل الإشعارات.");
      } else {
        setNotifications((feedResult.data || []) as NotificationRow[]);
      }
      if (preferenceResult.error) {
        const missingRpc = preferenceResult.error.code === "PGRST202" || /could not find the function/i.test(preferenceResult.error.message || "");
        setPreferencesError(missingRpc
          ? "تفضيلات الإشعارات غير متاحة بعد لأن ترحيل قاعدة البيانات لم يُطبّق."
          : preferenceResult.error.message || "تعذّر تحميل تفضيلات الإشعارات.");
        setPreferences([]);
      } else {
        setPreferencesError("");
        setPreferences((preferenceResult.data || []) as Preference[]);
      }
      setLoading(false);
    };
    void load();
    return () => { active = false; };
  }, [user?.id]);

  const notifyShell = () => {
    if (typeof window !== "undefined") {
      window.dispatchEvent(new Event("challenge-notifications-updated"));
    }
  };

  const markAllRead = async () => {
    setMarkingAll(true);
    setError("");
    const { error: rpcError } = await getSupabaseBrowserClient()
      .rpc("mark_all_notifications_read");
    if (rpcError) {
      setError(rpcError.message || "تعذّر تحديث حالة الإشعارات.");
    } else {
      setNotifications(rows => rows.map(row => ({ ...row, is_read: true, read_at: row.read_at || new Date().toISOString() })));
      notifyShell();
    }
    setMarkingAll(false);
  };

  const openNotification = async (row: NotificationRow) => {
    setOpeningId(row.id);
    setError("");
    if (!row.is_read) {
      const { error: rpcError } = await getSupabaseBrowserClient()
        .rpc("mark_notification_read", { p_notification_id: row.id });
      if (rpcError) {
        setError(rpcError.message || "تعذّر تحديث الإشعار.");
        setOpeningId("");
        return;
      }
      setNotifications(rows => rows.map(item =>
        item.id === row.id ? { ...item, is_read: true, read_at: new Date().toISOString() } : item
      ));
      notifyShell();
    }
    router.push(notificationHref(row));
  };

  const togglePreference = async (key: string, enabled: boolean) => {
    if (preferencesError) return;
    setSavingPreference(key);
    setError("");
    const { error: rpcError } = await getSupabaseBrowserClient().rpc(
      "set_notification_preference",
      { p_preference_key: key, p_enabled: enabled }
    );
    if (rpcError) {
      setError(rpcError.message || "تعذّر حفظ التفضيل.");
    } else {
      setPreferences(rows => rows.map(row =>
        row.preference_key === key ? { ...row, enabled } : row
      ));
    }
    setSavingPreference("");
  };

  const unreadCount = notifications.filter(row => !row.is_read).length;

  return <>
    <PageTitle
      title="الإشعارات"
      subtitle="تابع ما يخص تحدياتك وتحكم في أنواع التنبيهات التي تصلك."
    />
    {error && <Notice tone="error">{error}</Notice>}
    <div className="notification-page-grid">
      <Card>
        <div className="notification-section-heading">
          <div>
            <h3>صندوق الوارد</h3>
            <p>{unreadCount ? `${unreadCount} إشعار غير مقروء` : "لا توجد إشعارات غير مقروءة"}</p>
          </div>
          <Button
            variant="secondary"
            onClick={markAllRead}
            busy={markingAll}
            disabled={markingAll || unreadCount === 0}
          >
            <CheckCheck size={16}/> تعليم الكل كمقروء
          </Button>
        </div>

        {loading ? <LoadingState label="جارٍ تحميل الإشعارات…"/> : notifications.length === 0 ? (
          <div className="empty-state">
            <div className="empty-mark"><BellOff size={20}/></div>
            <h3>صندوق الوارد فارغ</h3>
            <p>ستظهر هنا طلبات الانضمام والتعليقات وقرارات الإنجاز والتحديثات التي تسمح بها تفضيلاتك.</p>
          </div>
        ) : (
          <div className="notification-list">
            {notifications.map(row => (
              <button
                key={row.id}
                type="button"
                className={`notification-item ${row.is_read ? "read" : "unread"}`}
                onClick={() => void openNotification(row)}
                disabled={openingId === row.id}
              >
                <span className="notification-item-icon">{notificationIcon(row.notification_type)}</span>
                <span className="notification-item-copy">
                  <span className="notification-item-title">{row.title}</span>
                  <span className="notification-item-body">
                    {row.actor_display_name ? `${row.actor_display_name} · ` : ""}{row.body}
                  </span>
                  <span className="notification-item-meta">
                    <Clock3 size={12}/>{formatCreatedAt(row.created_at)}
                    {row.challenge_title && <> · {row.challenge_title}</>}
                  </span>
                </span>
                {!row.is_read && <span className="notification-unread-dot" aria-label="غير مقروء"/>}
                {openingId === row.id ? <span className="notification-opening">…</span> : <ChevronLeft size={16} className="notification-chevron"/>}
              </button>
            ))}
          </div>
        )}
        <p className="muted-line">يعرض الصندوق أحدث 50 إشعاراً. إشعارات Push عند إغلاق التطبيق غير مفعّلة في هذه المرحلة.</p>
      </Card>

      <Card>
        <div className="notification-section-heading">
          <div>
            <h3>تفضيلات الإشعارات</h3>
            <p>أوقف أي نوع لا تريد استقباله.</p>
          </div>
          <Bell size={19}/>
        </div>
        {preferencesError && <Notice tone="warning">{preferencesError}</Notice>}
        {loading ? <LoadingState label="جارٍ تحميل التفضيلات…"/> : (
          <div className="notification-preferences">
            {preferenceOptions.map(option => {
              const saved = preferences.find(row => row.preference_key === option.key);
              const enabled = saved?.enabled ?? false;
              return <label className="notification-preference" key={option.key}>
                <span>
                  <strong>{option.label}</strong>
                  <small>{option.detail}</small>
                </span>
                <input
                  type="checkbox"
                  checked={enabled}
                  disabled={Boolean(preferencesError) || savingPreference === option.key}
                  onChange={event => void togglePreference(option.key, event.target.checked)}
                  aria-label={option.label}
                />
              </label>;
            })}
          </div>
        )}
        <p className="muted-line">الإعدادات تخص حسابك فقط. تبقى التفضيلات محفوظة حتى عند تسجيل الخروج، ولا ترسل المنصة تنبيهات خارج التطبيق في الوقت الحالي.</p>
      </Card>
    </div>
  </>;
}
