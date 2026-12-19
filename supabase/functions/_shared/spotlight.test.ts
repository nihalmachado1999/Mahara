// Tests for spotlight.ts. Run from the repo root with:
//   deno test --allow-env supabase/functions/_shared/spotlight.test.ts
// No network: fetch is replaced with a fake in the tests that need it.

import {
  checkSpotlightActivities,
  fetchSpotlightBusinesses,
  type SpotlightBusiness,
  spotlightPromptBlock,
} from "./spotlight.ts";

function assertEquals(actual: unknown, expected: unknown, msg = "") {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) throw new Error(`${msg}\n  expected: ${e}\n  actual:   ${a}`);
}

function business(id: string, name: string): SpotlightBusiness {
  return {
    id,
    name,
    category: "food",
    area: "Manama",
    address: null,
    story: "A story.",
    why_visit: null,
    hours_note: null,
    typical_spend_bd: null,
  };
}

const LIST = [
  business("id-haji", "Haji's Cafe (Haji Gahwa)"),
  business("id-danet", "Danet Altawawish"),
  business("id-emma-hamala", "Emmawash (Hamala)"),
  business("id-shughul", "Al-Shughul Pottery Workshop"),
  business("id-qadir", "Abdul Qadir Café"),
  business("id-showaiter", "Hussain Mohammed Showaiter Sweets"),
];

Deno.test("keeps a listed id when the activity names the business", () => {
  const acts = [
    { title: "Breakfast at Haji's Cafe", location: "Manama Souq", businessId: "id-haji" },
    { title: "Lunch at Danet Al Tawawish", location: "Souq", businessId: "id-danet" },
    { title: "Breakfast at Emmawash", location: "Hamala", businessId: "id-emma-hamala" },
    { title: "Pottery class", location: "Al Shughul, A'ali", businessId: "id-shughul" },
    { title: "Tea at Abdul Qadir Cafe", location: "Souq", businessId: "id-qadir" },
    { title: "Halwa tasting", description: "Showaiter Sweets in Muharraq", businessId: "id-showaiter" },
  ];
  checkSpotlightActivities(acts, LIST);
  assertEquals(
    acts.map((a) => a.businessId),
    ["id-haji", "id-danet", "id-emma-hamala", "id-shughul", "id-qadir", "id-showaiter"],
  );
});

Deno.test("removes an id that is not on the list", () => {
  const acts = [{ title: "Dinner at Haji's Cafe", businessId: "made-up-id" }];
  checkSpotlightActivities(acts, LIST);
  assertEquals("businessId" in acts[0], false);
});

Deno.test("removes a listed id when the activity is somewhere else", () => {
  const acts = [
    { title: "Bahrain National Museum", location: "Manama", businessId: "id-haji" },
    // "Mohammed" alone must not count as naming Hussain Mohammed Showaiter.
    { title: "Visit Shaikh Mohammed's house", location: "Muharraq", businessId: "id-showaiter" },
    { title: "Lunch", location: "Manama", businessId: "" },
  ];
  checkSpotlightActivities(acts, LIST);
  assertEquals(acts.map((a) => "businessId" in a), [false, false, false]);
});

Deno.test("leaves activities without a businessId alone", () => {
  const acts = [{ title: "Bahrain Fort", costEstimate: 2 }];
  checkSpotlightActivities(acts, LIST);
  assertEquals(acts, [{ title: "Bahrain Fort", costEstimate: 2 }]);
});

Deno.test("removes every id when the list is empty", () => {
  const acts = [{ title: "Breakfast at Haji's Cafe", businessId: "id-haji" }];
  checkSpotlightActivities(acts, []);
  assertEquals("businessId" in acts[0], false);
});

Deno.test("prompt block is empty with no businesses, and lists each id", () => {
  assertEquals(spotlightPromptBlock([]), "");
  const block = spotlightPromptBlock([
    { ...business("id-1", "Tamiya World"), hours_note: "Opens 5pm.", typical_spend_bd: 1.5 },
  ]);
  for (const part of ['businessId "id-1"', "Tamiya World", "hours: Opens 5pm.", "about 1.5 BD per person"]) {
    if (!block.includes(part)) throw new Error(`prompt block is missing: ${part}`);
  }
});

function withFakeFetch(fake: typeof fetch, run: () => Promise<void>) {
  return async () => {
    const realFetch = globalThis.fetch;
    Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
    Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "test-key");
    globalThis.fetch = fake;
    try {
      await run();
    } finally {
      globalThis.fetch = realFetch;
      Deno.env.delete("SUPABASE_URL");
      Deno.env.delete("SUPABASE_SERVICE_ROLE_KEY");
    }
  };
}

Deno.test(
  "reads only verified, active rows and cleans them up",
  withFakeFetch(
    ((input: string | URL | Request) => {
      const url = String(input);
      if (!url.includes("verified=eq.true") || !url.includes("active=eq.true")) {
        throw new Error("query is missing the verified/active filter: " + url);
      }
      return Promise.resolve(
        new Response(
          JSON.stringify([
            { ...business("id-1", "Naseef"), typical_spend_bd: "2.5" },
            { ...business("id-2", "Aloo Basheer"), typical_spend_bd: null },
            { name: "no id, skipped" },
          ]),
          { status: 200 },
        ),
      );
    }) as typeof fetch,
    async () => {
      const rows = await fetchSpotlightBusinesses();
      assertEquals(rows.map((r) => [r.id, r.typical_spend_bd]), [["id-1", 2.5], ["id-2", null]]);
    },
  ),
);

Deno.test(
  "returns an empty list when the read fails",
  withFakeFetch(
    (() => Promise.resolve(new Response("nope", { status: 500 }))) as typeof fetch,
    async () => assertEquals(await fetchSpotlightBusinesses(), []),
  ),
);

Deno.test(
  "returns an empty list when the network errors",
  withFakeFetch(
    (() => Promise.reject(new Error("offline"))) as typeof fetch,
    async () => assertEquals(await fetchSpotlightBusinesses(), []),
  ),
);

Deno.test("returns an empty list without the built-in config", async () => {
  Deno.env.delete("SUPABASE_URL");
  assertEquals(await fetchSpotlightBusinesses(), []);
});
