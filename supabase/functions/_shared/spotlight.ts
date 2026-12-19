// Spotlight: the real, independent Bahraini businesses in local_businesses
// (roadmap item 2). Shared by generate-itinerary, replan-day and
// swap-activity. The flow:
//
//   1. fetchSpotlightBusinesses() reads the verified, active rows.
//   2. spotlightPromptBlock() lists them for Gemini, each with its id.
//   3. Gemini sets businessId on an activity that takes place at one of them.
//   4. checkSpotlightActivities() keeps that id only if it is on the list AND
//      the activity actually names the business. The model's word isn't
//      trusted here, the same way its cost totals aren't.
//
// The browser adds up the cost of activities that keep a businessId for the
// "X of Y BD supports independent Bahraini businesses" line.
//
// If the table can't be read, the list is empty and the planner works the
// way it did before: no business is offered and nothing is labelled.

export type SpotlightBusiness = {
  id: string;
  name: string;
  category: string;
  area: string;
  address: string | null;
  story: string;
  why_visit: string | null;
  hours_note: string | null;
  typical_spend_bd: number | null;
};

const COLUMNS =
  "id,name,category,area,address,story,why_visit,hours_note,typical_spend_bd";

export async function fetchSpotlightBusinesses(): Promise<SpotlightBusiness[]> {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) {
    console.log("SPOTLIGHT: skipped, missing built-in config");
    return [];
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 3000);
  try {
    // The service role key skips RLS, so this filter is what keeps
    // unverified and inactive rows out. It matches the public read policy.
    const res = await fetch(
      `${url}/rest/v1/local_businesses?select=${COLUMNS}&verified=eq.true&active=eq.true&order=name`,
      {
        headers: { apikey: key, Authorization: `Bearer ${key}` },
        signal: controller.signal,
      },
    );
    if (!res.ok) {
      console.log("SPOTLIGHT: read failed, status", res.status);
      return [];
    }
    const rows = await res.json();
    if (!Array.isArray(rows)) return [];

    const businesses: SpotlightBusiness[] = [];
    for (const r of rows) {
      if (typeof r?.id !== "string" || typeof r?.name !== "string") continue;
      const spend = r.typical_spend_bd == null ? null : Number(r.typical_spend_bd);
      businesses.push({
        id: r.id,
        name: r.name,
        category: String(r.category ?? ""),
        area: String(r.area ?? ""),
        address: typeof r.address === "string" ? r.address : null,
        story: String(r.story ?? ""),
        why_visit: typeof r.why_visit === "string" ? r.why_visit : null,
        hours_note: typeof r.hours_note === "string" ? r.hours_note : null,
        typical_spend_bd: spend !== null && Number.isFinite(spend) ? spend : null,
      });
    }
    console.log("SPOTLIGHT: loaded", businesses.length, "businesses");
    return businesses;
  } catch (err) {
    console.log(
      "SPOTLIGHT: read errored, skipping:",
      err instanceof Error ? err.message : String(err),
    );
    return [];
  } finally {
    clearTimeout(timeout);
  }
}

// Goes into each function's activity schema, beside costEstimate.
export const BUSINESS_ID_FIELD = {
  type: "STRING",
  description:
    "Only when this activity takes place at one of the listed independent businesses: that business's businessId. Leave it out otherwise.",
};

export function spotlightPromptBlock(businesses: SpotlightBusiness[]): string {
  if (businesses.length === 0) return "";

  const lines = businesses.map((b) => {
    const parts = [`${b.name} (${b.category}, ${b.area})`];
    if (b.address) parts.push(`address: ${b.address}`);
    parts.push(b.why_visit ?? b.story);
    if (b.hours_note) parts.push(`hours: ${b.hours_note}`);
    if (b.typical_spend_bd !== null) {
      parts.push(`typical spend: about ${b.typical_spend_bd} BD per person`);
    }
    return `- businessId "${b.id}": ${parts.join("; ")}`;
  });

  return `
Independent Bahraini businesses this app supports. All are real and checked:
${lines.join("\n")}

Where one of these genuinely fits the traveler's interests, budget, the area
they are in and the time of day, choose it over a generic or chain venue, at
most two per day. Respect its hours. When an activity takes place at one of
them, use its exact name in the title and set businessId to its id. Leave
businessId out for every other activity. Never set businessId for a place
that is not on this list, and add no facts about these businesses beyond
what is written here.`;
}

// Words that don't identify a business on their own.
const GENERIC_WORDS = new Set([
  "al", "and", "the", "of", "world", "house", "shop", "traditional",
  "cafe", "restaurant", "sweets", "pearl", "pearls", "pottery", "workshop",
  "jewellers", "jewelers", "pastries",
  "abdul", "hussain", "mohammed", "muhammad",
]);

function simplify(text: string): string {
  return text
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "") // café -> cafe
    .toLowerCase();
}

function identifyingWords(name: string): string[] {
  const words = simplify(name.replace(/\(.*?\)/g, " ")) // "Emmawash (Hamala)" -> "Emmawash"
    .split(/[^a-z0-9]+/)
    .filter((w) => w.length >= 3 && !GENERIC_WORDS.has(w));
  return words.length > 0 ? words : [simplify(name).replace(/[^a-z0-9]/g, "")];
}

// True if the activity's own text names the business. Spaces and dashes are
// ignored, so "Danet Al Tawawish" still matches "Danet Altawawish".
export function activityNamesBusiness(
  // deno-lint-ignore no-explicit-any
  act: any,
  business: SpotlightBusiness,
): boolean {
  const text = simplify(
    `${act?.title ?? ""} ${act?.location ?? ""} ${act?.description ?? ""}`,
  ).replace(/[^a-z0-9]/g, "");
  return identifyingWords(business.name).some((w) => text.includes(w));
}

// Keeps businessId on an activity only if it is a listed id and the activity
// names that business; removes it otherwise. Changes the activities in place.
export function checkSpotlightActivities(
  // deno-lint-ignore no-explicit-any
  activities: any[],
  businesses: SpotlightBusiness[],
): void {
  if (!Array.isArray(activities)) return;
  for (const act of activities) {
    if (!act || typeof act !== "object" || !("businessId" in act)) continue;
    const business = businesses.find((b) => b.id === act.businessId);
    if (business && activityNamesBusiness(act, business)) {
      console.log("SPOTLIGHT: kept", business.name, "for", act.title);
      continue;
    }
    console.log(
      "SPOTLIGHT: removed businessId",
      JSON.stringify(act.businessId),
      business ? `(activity doesn't name ${business.name})` : "(not on the list)",
      "from",
      act.title,
    );
    delete act.businessId;
  }
}
