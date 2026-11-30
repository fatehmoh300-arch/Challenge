export function number(value: number) {
  return new Intl.NumberFormat("ar-DZ").format(value);
}

export function percent(value: number) {
  return `${Math.round(value)}٪`;
}

export function initials(name?: string | null) {
  return (name || "مستخدم").trim().slice(0, 1).toUpperCase();
}

export function formatArabicDate(
  value: string,
  options: Intl.DateTimeFormatOptions = {},
) {
  // Database date columns are YYYY-MM-DD, while auth timestamps include a time
  // and timezone. Do not append a second time component to ISO timestamps.
  const isDateOnly = /^\\d{4}-\\d{2}-\\d{2}$/.test(value);
  const date = isDateOnly
    ? new Date(`${value}T12:00:00+01:00`)
    : new Date(value);

  if (Number.isNaN(date.getTime())) return "—";

  return new Intl.DateTimeFormat("ar-DZ", {
    timeZone: "Africa/Algiers",
    ...options,
  }).format(date);
}
