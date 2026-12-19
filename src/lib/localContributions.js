import { supabase } from "./supabaseClient";

/* ---------------------------------------------------------------
   Roadmap item 4: residents suggesting businesses and adding tips.
   Every row starts hidden; Nihal reviews them in Supabase
   (supabase/sql/README.md, "Reviewing suggestions and tips").
   RLS lets a user add rows only as themselves and never set a
   status or approve anything.

   Each function returns "" on success, or a message to show.
------------------------------------------------------------------ */

export const CATEGORIES = [
  { id: "food", label: "Food" },
  { id: "shopping", label: "Shopping" },
  { id: "craft", label: "Craft" },
  { id: "experience", label: "Experience" },
];

export const LIMITS = {
  tip: { min: 10, max: 280 },
  name: { min: 2, max: 120 },
  area: { min: 2, max: 80 },
  why: { min: 10, max: 500 },
};

function messageFor(error) {
  if (!error) return "";
  // The database's own limit message is already written for people.
  if (/waiting for review/i.test(error.message || "")) return error.message;
  if (error.code === "23514") return "One of the answers is too short or too long. Check the form and try again.";
  return "That didn't send. Check your connection and try again.";
}

export async function addTip(userId, businessId, tip) {
  const { error } = await supabase
    .from("business_tips")
    .insert({ user_id: userId, business_id: businessId, tip: tip.trim() });
  return messageFor(error);
}

export async function addSuggestion(userId, { name, area, category, why }) {
  const { error } = await supabase.from("business_suggestions").insert({
    user_id: userId,
    name: name.trim(),
    area: area.trim(),
    category,
    why: why.trim(),
  });
  return messageFor(error);
}

// Checks one text answer against its limits; returns "" or a message.
export function lengthProblem(value, { min, max }, label) {
  const n = value.trim().length;
  if (n < min) return `${label} needs at least ${min} characters.`;
  if (n > max) return `${label} can be at most ${max} characters.`;
  return "";
}
