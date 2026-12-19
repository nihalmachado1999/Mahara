/* ---------------------------------------------------------------
   Access needs for the planner (roadmap item 6).

   The ids are sent to the edge functions, where
   supabase/functions/_shared/access.ts turns each one into fixed prompt
   text, and they're stored inside saved trips. Never rename an id; add
   new ones to both files (access.test.ts checks they match).
------------------------------------------------------------------ */

export const ACCESS_NEEDS = [
  { id: "step-free", label: "Wheelchair / step-free" },
  { id: "sensory", label: "Sensory-friendly" },
  { id: "hearing", label: "Deaf / hard of hearing" },
  { id: "vision", label: "Blind / low vision" },
];

const KNOWN = new Set(ACCESS_NEEDS.map((n) => n.id));

/** Known ids only, once each, in the order above. For trips saved before item 6, or anything odd. */
export function cleanAccessNeeds(list) {
  if (!Array.isArray(list)) return [];
  return ACCESS_NEEDS.map((n) => n.id).filter((id) => list.includes(id) && KNOWN.has(id));
}

/** "Wheelchair / step-free and Blind / low vision" style list for the results note. */
export function accessNeedsText(ids) {
  const labels = ACCESS_NEEDS.filter((n) => ids.includes(n.id)).map((n) => n.label.toLowerCase());
  if (labels.length <= 1) return labels.join("");
  return `${labels.slice(0, -1).join(", ")} and ${labels[labels.length - 1]}`;
}
