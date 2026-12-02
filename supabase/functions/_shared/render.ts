// Renders a notification (type + params) into a localized title/body.
// The same JSON is bundled into the Flutter app (scripts/sync-i18n.sh).
import texts from "./notifications.json" with { type: "json" };

export type Lang = "ru" | "kk" | "en" | "fa";
type Dict = Record<string, Record<Lang, [string, string]>>;

const intlLocale: Record<Lang, string> = { ru: "ru-RU", kk: "kk-KZ", en: "en-GB", fa: "fa-IR" };
const TZ = "Asia/Almaty";

function pickLocalized(v: unknown, lang: Lang): string {
  if (v && typeof v === "object") {
    const o = v as Record<string, string>;
    return o[lang] ?? o["ru"] ?? Object.values(o)[0] ?? "";
  }
  return v == null ? "" : String(v);
}

function formatValue(key: string, v: unknown, lang: Lang): string {
  if (v == null) return "";
  if (key === "loading_at" || key === "expires_at") {
    const d = new Date(String(v));
    if (!isNaN(d.getTime())) {
      return new Intl.DateTimeFormat(intlLocale[lang], {
        timeZone: TZ, day: "2-digit", month: "2-digit", year: "numeric",
        hour: key === "loading_at" || String(v).includes("T") ? "2-digit" : undefined,
        minute: key === "loading_at" || String(v).includes("T") ? "2-digit" : undefined,
      }).format(d);
    }
  }
  if (key === "amount") {
    const n = Number(v);
    if (!isNaN(n)) return new Intl.NumberFormat(intlLocale[lang]).format(n);
  }
  if (key === "country") {
    try {
      return new Intl.DisplayNames([intlLocale[lang]], { type: "region" }).of(String(v)) ?? String(v);
    } catch {
      return String(v);
    }
  }
  return pickLocalized(v, lang);
}

export function render(type: string, params: Record<string, unknown>, lang: Lang): { title: string; body: string } {
  const entry = (texts as unknown as Dict)[type];
  if (!entry) return { title: type, body: "" };
  const [title, body] = entry[lang] ?? entry.ru;
  const fill = (s: string) => s.replace(/\{(\w+)\}/g, (_, k: string) => formatValue(k, params[k], lang));
  return { title: fill(title), body: fill(body) };
}
