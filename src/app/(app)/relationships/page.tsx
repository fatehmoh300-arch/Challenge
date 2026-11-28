"use client";

import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import { Users, UserPlus, UserMinus, UserCheck, UserX, RefreshCw } from "lucide-react";
import { useApp } from "@/components/app-provider";
import { Button, Card, EmptyState, LoadingState, Notice, PageTitle } from "@/components/ui";
import { getSupabaseBrowserClient } from "@/lib/supabase/client";
import { initials } from "@/lib/format";

type FriendRequest = {
  id: string;
  requester_id: string;
  recipient_id: string;
  status: string;
  created_at: string;
};

type Friendship = {
  user_low_id: string;
  user_high_id: string;
  created_at: string;
};

type Follow = {
  follower_id: string;
  followed_id: string;
  created_at: string;
};

type BasicProfile = {
  id: string;
  display_name: string;
  avatar_url: string | null;
};

export default function RelationshipsPage() {
  const { user } = useApp();
  const [requests, setRequests] = useState<FriendRequest[]>([]);
  const [friendships, setFriendships] = useState<Friendship[]>([]);
  const [follows, setFollows] = useState<Follow[]>([]);
  const [profiles, setProfiles] = useState<Record<string, BasicProfile>>({});
  const [loading, setLoading] = useState(true);
  const [busyKey, setBusyKey] = useState("");
  const [error, setError] = useState("");
  const [message, setMessage] = useState("");

  const load = useCallback(async () => {
    if (!user) return;
    setLoading(true);
    setError("");
    try {
      const supabase = getSupabaseBrowserClient();
      const [requestResult, friendshipResult, followResult] = await Promise.all([
        supabase.from("user_friend_requests")
          .select("id,requester_id,recipient_id,status,created_at")
          .or(`requester_id.eq.${user.id},recipient_id.eq.${user.id}`)
          .eq("status", "pending")
          .order("created_at", { ascending: false })
          .limit(50),
        supabase.from("user_friendships")
          .select("user_low_id,user_high_id,created_at")
          .or(`user_low_id.eq.${user.id},user_high_id.eq.${user.id}`)
          .order("created_at", { ascending: false })
          .limit(50),
        supabase.from("user_follows")
          .select("follower_id,followed_id,created_at")
          .or(`follower_id.eq.${user.id},followed_id.eq.${user.id}`)
          .order("created_at", { ascending: false })
          .limit(100),
      ]);
      if (requestResult.error) throw requestResult.error;
      if (friendshipResult.error) throw friendshipResult.error;
      if (followResult.error) throw followResult.error;

      const nextRequests = (requestResult.data || []) as FriendRequest[];
      const nextFriendships = (friendshipResult.data || []) as Friendship[];
      const nextFollows = (followResult.data || []) as Follow[];
      setRequests(nextRequests);
      setFriendships(nextFriendships);
      setFollows(nextFollows);

      const targetIds = new Set<string>();
      nextRequests.forEach((row) => targetIds.add(row.requester_id === user.id ? row.recipient_id : row.requester_id));
      nextFriendships.forEach((row) => targetIds.add(row.user_low_id === user.id ? row.user_high_id : row.user_low_id));
      nextFollows.forEach((row) => targetIds.add(row.follower_id === user.id ? row.followed_id : row.follower_id));

      if (!targetIds.size) {
        setProfiles({});
      } else {
        const profileResult = await supabase.from("profiles")
          .select("id,display_name,avatar_url")
          .in("id", [...targetIds]);
        if (profileResult.error) throw profileResult.error;
        const nextProfiles: Record<string, BasicProfile> = {};
        ((profileResult.data || []) as BasicProfile[]).forEach((profile) => {
          nextProfiles[profile.id] = profile;
        });
        setProfiles(nextProfiles);
      }
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "تعذّر تحميل العلاقات الاجتماعية.");
    } finally {
      setLoading(false);
    }
  }, [user]);

  useEffect(() => {
    void load();
  }, [load]);

  const incoming = useMemo(
    () => requests.filter((row) => row.recipient_id === user?.id),
    [requests, user?.id],
  );
  const outgoing = useMemo(
    () => requests.filter((row) => row.requester_id === user?.id),
    [requests, user?.id],
  );
  const friendIds = useMemo(
    () => friendships.map((row) => row.user_low_id === user?.id ? row.user_high_id : row.user_low_id),
    [friendships, user?.id],
  );
  const followingIds = useMemo(
    () => follows.filter((row) => row.follower_id === user?.id).map((row) => row.followed_id),
    [follows, user?.id],
  );
  const followerIds = useMemo(
    () => follows.filter((row) => row.followed_id === user?.id).map((row) => row.follower_id),
    [follows, user?.id],
  );

  const act = async (key: string, action: () => Promise<{ error: { message: string } | null }>) => {
    setBusyKey(key);
    setError("");
    setMessage("");
    try {
      const result = await action();
      if (result.error) throw new Error(result.error.message);
      setMessage("تم تحديث العلاقة.");
      await load();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "تعذّر تنفيذ الإجراء.");
    } finally {
      setBusyKey("");
    }
  };

  const displayName = (id: string) => profiles[id]?.display_name || "حساب لا يسمح بعرض ملفه";
  const avatar = (id: string) => profiles[id]?.avatar_url;

  const Person = ({ id }: { id: string }) => (
    <div style={{ display: "flex", alignItems: "center", gap: 10, minWidth: 0 }}>
      {avatar(id) ? (
        <img src={avatar(id)!} alt="" width={40} height={40} style={{ width: 40, height: 40, borderRadius: 13, objectFit: "cover" }} />
      ) : (
        <div className="avatar">{initials(profiles[id]?.display_name || "حساب")}</div>
      )}
      <div style={{ minWidth: 0 }}>
        <strong style={{ display: "block", overflowWrap: "anywhere" }}><Link href={`/u/${id}`} style={{color:"inherit",textDecoration:"none"}}>{displayName(id)}</Link></strong>
        {!profiles[id] && <small className="muted-line">تُحترم خصوصية هذا الحساب</small>}
      </div>
    </div>
  );

  if (loading) return <LoadingState label="جارٍ تحميل العلاقات…" />;

  return (
    <div>
      <PageTitle
        title="العلاقات الاجتماعية"
        subtitle="إدارة طلبات الصداقة والأصدقاء والمتابعة. المتابعة لا تعني صداقة متبادلة."
        action={<Button variant="secondary" onClick={() => void load()}><RefreshCw size={16} /> تحديث</Button>}
      />
      {error && <Notice tone="error">{error}</Notice>}
      {message && <Notice tone="success">{message}</Notice>}

      <div className="settings-grid">
        <Card className="settings-card">
          <div className="settings-heading"><UserPlus /><div><h3>طلبات واردة</h3><p>طلبات تحتاج إلى قبولك أو رفضك.</p></div></div>
          {incoming.length ? <div style={{ display: "grid", gap: 12 }}>
            {incoming.map((row) => <div key={row.id} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
              <Person id={row.requester_id} />
              <div style={{ display: "flex", gap: 7 }}>
                <Button busy={busyKey === row.id + ":accept"} onClick={() => void act(row.id + ":accept", async () => {
                  const { error: actionError } = await getSupabaseBrowserClient().rpc("respond_friend_request", { p_request_id: row.id, p_accept: true });
                  return { error: actionError };
                })}>قبول</Button>
                <Button variant="ghost" disabled={!!busyKey} onClick={() => void act(row.id + ":decline", async () => {
                  const { error: actionError } = await getSupabaseBrowserClient().rpc("respond_friend_request", { p_request_id: row.id, p_accept: false });
                  return { error: actionError };
                })}>رفض</Button>
              </div>
            </div>)}
          </div> : <EmptyState title="لا توجد طلبات واردة" text="ستظهر هنا طلبات الصداقة الجديدة." />}
        </Card>

        <Card className="settings-card">
          <div className="settings-heading"><UserCheck /><div><h3>طلبات مرسلة</h3><p>يمكنك إلغاء الطلب قبل معالجته.</p></div></div>
          {outgoing.length ? <div style={{ display: "grid", gap: 12 }}>
            {outgoing.map((row) => <div key={row.id} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
              <Person id={row.recipient_id} />
              <Button variant="ghost" busy={busyKey === row.id} onClick={() => void act(row.id, async () => {
                const { error: actionError } = await getSupabaseBrowserClient().rpc("cancel_friend_request", { p_request_id: row.id });
                return { error: actionError };
              })}>إلغاء الطلب</Button>
            </div>)}
          </div> : <EmptyState title="لا توجد طلبات معلّقة" text="طلباتك الجديدة ستظهر هنا." />}
        </Card>

        <Card className="settings-card">
          <div className="settings-heading"><Users /><div><h3>الأصدقاء</h3><p>علاقات صداقة مقبولة ومتبادلة.</p></div></div>
          {friendIds.length ? <div style={{ display: "grid", gap: 12 }}>
            {friendIds.map((id) => <div key={id} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
              <Person id={id} />
              <Button variant="ghost" busy={busyKey === id} onClick={() => void act(id, async () => {
                const { error: actionError } = await getSupabaseBrowserClient().rpc("remove_friend", { p_target_user_id: id });
                return { error: actionError };
              })}><UserX size={16} /> إزالة</Button>
            </div>)}
          </div> : <EmptyState title="قائمة الأصدقاء فارغة" text="تتحول طلبات الصداقة المقبولة إلى صداقة متبادلة." />}
        </Card>

        <Card className="settings-card">
          <div className="settings-heading"><UserPlus /><div><h3>تتابعهم</h3><p>حسابات تتابع تحديثاتها؛ المتابعة مستقلة عن الصداقة.</p></div></div>
          {followingIds.length ? <div style={{ display: "grid", gap: 12 }}>
            {followingIds.map((id) => <div key={id} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
              <Person id={id} />
              <Button variant="ghost" busy={busyKey === id} onClick={() => void act(id, async () => {
                const { error: actionError } = await getSupabaseBrowserClient().rpc("unfollow_user", { p_target_user_id: id });
                return { error: actionError };
              })}><UserMinus size={16} /> إلغاء المتابعة</Button>
            </div>)}
          </div> : <EmptyState title="لا تتابع أحداً بعد" text="يمكنك متابعة حسابات المشاركين من صفحة الملف الشخصي." />}
        </Card>

        <Card className="settings-card">
          <div className="settings-heading"><Users /><div><h3>يتابعونك</h3><p>حسابات تتابعك دون أن يعني ذلك وجود صداقة.</p></div></div>
          {followerIds.length ? <div style={{ display: "grid", gap: 12 }}>
            {followerIds.map((id) => <div key={id} style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap" }}>
              <Person id={id} />
              {!followingIds.includes(id) && <Button variant="secondary" disabled={!!busyKey} onClick={() => void act(id, async () => {
                const { error: actionError } = await getSupabaseBrowserClient().rpc("follow_user", { p_target_user_id: id });
                return { error: actionError };
              })}>متابعة</Button>}
            </div>)}
          </div> : <EmptyState title="لا يوجد متابعون بعد" text="سيظهر هنا من اختار متابعة حسابك." />}
        </Card>
      </div>
    </div>
  );
}
