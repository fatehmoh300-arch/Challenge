"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { ArrowLeft, KeyRound, Mail, UserRound, RefreshCw } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase/client";
import { Button, Notice } from "@/components/ui";

type SupabaseAuthError = { code?: string; message?: string };

function authErrorMessage(error: unknown) {
  const value = (error && typeof error === "object" ? error : {}) as SupabaseAuthError;
  const code = (value.code || "").toLowerCase();
  const message = (value.message || "").toLowerCase();
  if (code === "invalid_credentials" || message.includes("invalid login credentials")) return "البريد الإلكتروني أو كلمة المرور غير صحيحة. راجع البيانات وحاول مجدداً.";
  if (code === "email_not_confirmed") return "لم يتم تأكيد بريدك الإلكتروني بعد. أعد إرسال رسالة التأكيد من الزر أدناه.";
  if (code === "email_address_not_authorized") return "خدمة البريد الحالية لا تسمح بإرسال رسالة التأكيد إلى هذا العنوان. يحتاج مشرف المنصة إلى إعداد خدمة بريد مخصصة.";
  if (code === "over_email_send_rate_limit" || code === "email_rate_limit_exceeded") return "تم إرسال رسائل كثيرة خلال وقت قصير. انتظر قليلاً ثم أعد المحاولة.";
  if (code === "user_already_exists" || message.includes("user already registered")) return "هذا البريد مسجّل من قبل. انتقل إلى تسجيل الدخول.";
  if (code === "weak_password" || message.includes("password should be")) return "كلمة المرور ضعيفة. استخدم 8 أحرف على الأقل مع مزيج من الحروف والأرقام.";
  if (message.includes("failed to fetch") || message.includes("network") || message.includes("fetch")) return "تعذّر الاتصال بالخدمة. تحقق من الإنترنت ثم أعد المحاولة.";
  if (/[\\u0600-\\u06FF]/.test(value.message || "")) return value.message!;
  return "تعذّر إتمام العملية حالياً. تحقق من البيانات واتصال الإنترنت، ثم حاول مجدداً.";
}

export default function LoginPage() {
  const [mode, setMode] = useState<"login" | "signup">("login");
  const [hydrated, setHydrated] = useState(false);
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [resending, setResending] = useState(false);
  const [canResend, setCanResend] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const router = useRouter();
  const requestedNext = typeof window !== "undefined" ? new URLSearchParams(window.location.search).get("next") || "/dashboard" : "/dashboard";
  const nextPath = requestedNext.startsWith("/") && !requestedNext.startsWith("//") ? requestedNext : "/dashboard";

  useEffect(() => {
    setHydrated(true);
    if (new URLSearchParams(window.location.search).get("error") === "confirmation") {
      setError("تعذّر تأكيد البريد من الرابط. يمكنك طلب رسالة تأكيد جديدة.");
      setCanResend(true);
    }
  }, []);

  const switchMode = (nextMode: "login" | "signup") => {
    setError(""); setMessage(""); setCanResend(false); setMode(nextMode);
  };

  const submit = async (event: React.FormEvent) => {
    event.preventDefault(); setBusy(true); setError(""); setMessage(""); setCanResend(false);
    const normalizedEmail = email.trim().toLowerCase();
    try {
      const supabase = getSupabaseBrowserClient();
      if (mode === "signup") {
        const { data, error: authError } = await supabase.auth.signUp({
          email: normalizedEmail, password,
          options: { data: { display_name: name.trim() }, emailRedirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(nextPath)}` },
        });
        if (authError) throw authError;
        if (!data.session) {
          setMessage("أرسلنا رابط تأكيد إلى بريدك. افتحه لإكمال إنشاء الحساب، ثم سجّل الدخول.");
          setCanResend(true);
        } else router.replace(nextPath);
      } else {
        const { error: authError } = await supabase.auth.signInWithPassword({ email: normalizedEmail, password });
        if (authError) throw authError;
        router.replace(nextPath);
      }
    } catch (cause) {
      const authCause = (cause && typeof cause === "object" ? cause : {}) as SupabaseAuthError;
      setError(authErrorMessage(cause));
      if (["email_not_confirmed", "email_address_not_authorized", "over_email_send_rate_limit"].includes(authCause.code || "")) setCanResend(true);
    } finally { setBusy(false); }
  };

  const resendConfirmation = async () => {
    const normalizedEmail = email.trim().toLowerCase();
    if (!normalizedEmail) { setError("أدخل بريدك الإلكتروني أولاً."); return; }
    setResending(true); setError(""); setMessage("");
    try {
      const { error: resendError } = await getSupabaseBrowserClient().auth.resend({
        type: "signup", email: normalizedEmail,
        options: { emailRedirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(nextPath)}` },
      });
      if (resendError) throw resendError;
      setMessage("تم طلب رسالة تأكيد جديدة. افحص البريد الوارد ومجلد الرسائل غير المرغوب فيها.");
    } catch (cause) { setError(authErrorMessage(cause)); }
    finally { setResending(false); }
  };

  return <div className="auth-screen" dir="rtl" data-auth-ready={hydrated ? "true" : "false"}>
    <div className="auth-panel">
      <div className="brand-lockup"><div className="brand-mark">C</div><div><strong>تحدّي</strong><span>CHALLENGE</span></div></div>
      <div className="auth-heading"><span className="eyebrow">خطوات صغيرة، أثر كبير</span><h1>{mode === "login" ? "مرحباً بعودتك" : "أنشئ حسابك"}</h1><p>{mode === "login" ? "سجّل الدخول لمتابعة تحدياتك." : "أنشئ حساباً، ثم ابدأ تحديك أو انضم إلى صديق."}</p></div>
      <form className="form-stack" onSubmit={submit}>
        {mode === "signup" && <label>الاسم الظاهر<div className="input-wrap"><UserRound size={18}/><input required value={name} onChange={e=>setName(e.target.value)} minLength={2} maxLength={40} placeholder="اسمك"/></div></label>}
        <label>البريد الإلكتروني<div className="input-wrap"><Mail size={18}/><input type="email" required value={email} onChange={e=>setEmail(e.target.value)} autoComplete="email" placeholder="name@example.com"/></div></label>
        <label>كلمة المرور<div className="input-wrap"><KeyRound size={18}/><input type="password" required minLength={8} value={password} onChange={e=>setPassword(e.target.value)} autoComplete={mode === "login" ? "current-password" : "new-password"} placeholder="٨ أحرف على الأقل"/></div></label>
        {error && <Notice tone="error">{error}</Notice>}{message && <Notice tone="success">{message}</Notice>}
        <Button type="submit" busy={busy} className="full-width">{mode === "login" ? "تسجيل الدخول" : "إنشاء الحساب"}<ArrowLeft size={17}/></Button>
        {canResend && <Button type="button" variant="secondary" busy={resending} onClick={resendConfirmation} className="full-width"><RefreshCw size={16}/> إعادة إرسال رسالة التأكيد</Button>}
      </form>
      <div className="auth-switch">{mode === "login" ? <>ليس لديك حساب؟ <button type="button" onClick={()=>switchMode("signup")}>أنشئ حساباً</button></> : <>لديك حساب بالفعل؟ <button type="button" onClick={()=>switchMode("login")}>سجّل الدخول</button></>}</div>
      <div className="auth-bottom"><span>نحمي بياناتك بصلاحيات منفصلة.</span><Link href="/">الصفحة الرئيسية</Link></div>
    </div>
    <div className="auth-aside"><div className="aside-orbit orbit-one"/><div className="aside-orbit orbit-two"/><div className="aside-content"><span className="aside-chip">CHALLENGE · GROW TOGETHER</span><h2>كل خطوة<br/>لها أثر.</h2><p>أنشئ تحدّياً يناسبك، وتقدّم مع الآخرين.</p><div className="aside-score"><strong>∞</strong><span>مسارات متعددة للإنجاز والتنافس.</span></div></div></div>
  </div>;
}
