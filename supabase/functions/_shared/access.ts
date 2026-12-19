// Access needs for accessibility-aware planning (roadmap item 6).
//
// The planner sends a list of ids, such as ["step-free", "vision"]. Only
// ids on the list below are kept, and each one becomes FIXED prompt text
// written here. Nothing the browser sends is ever copied into the prompt,
// so this field can't be used to slip instructions to Gemini.
//
// The ids must match src/data/accessNeeds.js (access.test.ts checks this).
// They are stored inside saved trips, so never rename one.

export const ACCESS_NEEDS = [
  "step-free",
  "sensory",
  "hearing",
  "vision",
] as const;
export type AccessNeed = (typeof ACCESS_NEEDS)[number];

const PROMPT_TEXT: Record<AccessNeed, string> = {
  "step-free":
    "Someone in this group uses a wheelchair or needs step-free access. Prefer places with level or ramped entrances, lifts and accessible toilets. Avoid stops that depend on stairs, sand, steep or uneven ground, or getting onto a boat. Historic sites and old souq alleys are often uneven: if you include one, say which part may be hard to reach. Allow extra time between stops and plan a taxi rather than long walks.",
  sensory:
    "Someone in this group finds noise, crowds or bright, busy places hard. Prefer quieter times of day and calmer venues, avoid peak crowds and loud venues, keep each day predictable, and build in at least one calm break a day, such as a park or a quiet cafe.",
  hearing:
    "Someone in this group is deaf or hard of hearing. Prefer experiences that are visual or hands-on, or that have written information, over audio guides, spoken tours or shows that depend on speech. Where a venue needs booking or a question, suggest doing it in writing (a message or email) rather than by phone.",
  vision:
    "Someone in this group is blind or has low vision. Prefer experiences that can be enjoyed by touch, sound, taste and smell, such as markets, food and music, over ones that are mostly about views or displays. Avoid uneven ground and poorly lit places, and keep walking between stops short.",
};

const HONESTY_RULE =
  "Never say that a specific place has step-free access, an accessible toilet, a hearing loop, sign language, braille or audio description unless you are certain. If you are not sure, say in that stop's description to check access with the venue before going.";

/** Keeps only known ids, once each, in the order of ACCESS_NEEDS. */
export function cleanAccessNeeds(input: unknown): AccessNeed[] {
  if (!Array.isArray(input)) return [];
  const wanted = new Set(input.filter((x) => typeof x === "string"));
  return ACCESS_NEEDS.filter((id) => wanted.has(id));
}

/** Prompt block for the given needs, or "" when there are none. */
export function accessPromptBlock(needs: AccessNeed[]): string {
  if (needs.length === 0) return "";
  return [
    "Access needs (plan every stop around these):",
    ...needs.map((id) => `- ${PROMPT_TEXT[id]}`),
    HONESTY_RULE,
  ].join("\n");
}
