import { assertEquals } from "jsr:@std/assert@1";
import { render } from "./render.ts";
import texts from "./notifications.json" with { type: "json" };

Deno.test("every notification type has 4 languages", () => {
  for (const [type, langs] of Object.entries(texts)) {
    for (const l of ["ru", "kk", "en", "fa"]) {
      const v = (langs as Record<string, string[]>)[l];
      assertEquals(Array.isArray(v) && v.length === 2, true, `${type}.${l}`);
    }
  }
});

Deno.test("renders params with localized names, dates and amounts", () => {
  const r = render("order_published", {
    order_number: 1001,
    origin: { ru: "Хоргос", en: "Khorgos" },
    destination: { ru: "Тегеран", en: "Tehran" },
    loading_at: "2026-12-05T04:00:00Z",
  }, "en");
  assertEquals(r.title, "New order #1001");
  assertEquals(r.body.startsWith("Khorgos → Tehran, loading 05/12/2026"), true, r.body);
  const p = render("payout_paid", { order_number: 7, amount: 505000 }, "ru");
  assertEquals(p.body.replace(/\s/g, " "), "Заказ №7: 505 000 ₸");
  const b = render("trip_border", { plate: "777ABC02", country: "UZ" }, "ru");
  assertEquals(b.body, "777ABC02: Узбекистан");
});
