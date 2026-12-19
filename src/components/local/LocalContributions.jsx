import { useCallback, useEffect, useState } from "react";
import { supabase } from "../../lib/supabaseClient";
import { useAuthUserId } from "../../hooks/useAuthUserId";
import { addSuggestion, CATEGORIES, lengthProblem, LIMITS } from "../../lib/localContributions";
import Button from "../ui/Button";
import FormField from "../ui/FormField";
import "../explore/explore.css";
import "./local.css";

/* ---------------------------------------------------------------
   Profile: suggest a local business, and see your own suggestions
   and tips with their status (roadmap item 4). Recognition stays
   quiet: a status per item, no points or badges, and the public only
   ever sees "Suggested by a local".

   Hidden if the tables can't be read (say, before the SQL is run).
------------------------------------------------------------------ */

const SUGGESTION_STATUS = {
  pending: "Waiting for review",
  added: "Added to the spotlight",
  declined: "Not added",
};

const EMPTY_FORM = { name: "", area: "", category: "food", why: "" };

export default function LocalContributions() {
  const userId = useAuthUserId();
  const [status, setStatus] = useState("loading"); // loading | ready | unavailable
  const [suggestions, setSuggestions] = useState([]);
  const [tips, setTips] = useState([]);

  const [form, setForm] = useState(EMPTY_FORM);
  const [fieldErrors, setFieldErrors] = useState({});
  const [sending, setSending] = useState(false);
  const [formError, setFormError] = useState("");
  const [sent, setSent] = useState(false);

  const load = useCallback(async (uid) => {
    const [s, t] = await Promise.all([
      supabase
        .from("business_suggestions")
        .select("id, name, status, created_at")
        .eq("user_id", uid)
        .order("created_at", { ascending: false }),
      supabase
        .from("business_tips")
        .select("id, tip, approved, created_at, local_businesses(name)")
        .eq("user_id", uid)
        .order("created_at", { ascending: false }),
    ]);
    if (s.error || t.error) {
      console.warn("Local contributions unavailable:", (s.error || t.error).message);
      return "unavailable";
    }
    setSuggestions(s.data || []);
    setTips(t.data || []);
    return "ready";
  }, []);

  useEffect(() => {
    if (!userId) return;
    let alive = true;
    load(userId).then((next) => {
      if (alive) setStatus(next);
    });
    return () => {
      alive = false;
    };
  }, [userId, load]);

  function update(field) {
    return (e) => {
      setForm((prev) => ({ ...prev, [field]: e.target.value }));
      setFieldErrors((prev) => ({ ...prev, [field]: "" }));
      setSent(false);
    };
  }

  async function submit(e) {
    e.preventDefault();
    const errors = {
      name: lengthProblem(form.name, LIMITS.name, "The name"),
      area: lengthProblem(form.area, LIMITS.area, "The area"),
      why: lengthProblem(form.why, LIMITS.why, "Why it belongs"),
    };
    setFieldErrors(errors);
    if (Object.values(errors).some(Boolean)) return;

    setSending(true);
    setFormError("");
    const message = await addSuggestion(userId, form);
    setSending(false);
    if (message) {
      setFormError(message);
      return;
    }
    setForm(EMPTY_FORM);
    setSent(true);
    await load(userId);
  }

  if (status !== "ready") return null;

  return (
    <section className="local-contrib" aria-labelledby="local-contrib-title">
      <h2 id="local-contrib-title" className="explore-list__title">
        Suggest a local business
      </h2>
      <p className="explore-note">
        Know an independent Bahraini business visitors should find? Suggest it here. If it checks out, it
        joins the planner's spotlight, credited to "a local". You can also add tips to spotlight businesses
        from any trip in the planner.
      </p>

      <form className="local-form" onSubmit={submit} noValidate>
        <FormField label="Business name" error={fieldErrors.name}>
          <input
            type="text"
            className="ui-input"
            maxLength={LIMITS.name.max}
            value={form.name}
            onChange={update("name")}
            autoComplete="off"
          />
        </FormField>
        <FormField label="Area" error={fieldErrors.area}>
          <input
            type="text"
            className="ui-input"
            maxLength={LIMITS.area.max}
            value={form.area}
            onChange={update("area")}
            placeholder="For example, Muharraq"
            autoComplete="off"
          />
        </FormField>
        <FormField label="Category">
          <select className="ui-input" value={form.category} onChange={update("category")}>
            {CATEGORIES.map((c) => (
              <option key={c.id} value={c.id}>
                {c.label}
              </option>
            ))}
          </select>
        </FormField>
        <FormField
          label="Why it belongs"
          hint={`What makes it worth a visit, and how you know it. ${LIMITS.why.min} to ${LIMITS.why.max} characters.`}
          error={fieldErrors.why}
          className="local-form__wide"
        >
          <textarea
            className="ui-input local-form__why"
            rows={4}
            maxLength={LIMITS.why.max}
            value={form.why}
            onChange={update("why")}
          />
        </FormField>
        <div className="local-form__actions">
          {/* Secondary: Profile's empty state already has the page's one
              primary ("Plan a Trip"), DESIGN_RULES §5. */}
          <Button type="submit" variant="secondary" disabled={sending}>
            {sending ? "Sending…" : "Send suggestion"}
          </Button>
          {sent && (
            <p className="explore-note" role="status">
              Thanks. It's waiting for review; its status is below.
            </p>
          )}
          {formError && (
            <p className="ui-field__error" role="alert">
              {formError}
            </p>
          )}
        </div>
      </form>

      {suggestions.length > 0 && (
        <>
          <h3 className="local-contrib__subtitle">Your suggestions</h3>
          <ul className="local-contrib__list">
            {suggestions.map((s) => (
              <li key={s.id} className="local-contrib__item">
                <span className="local-contrib__name">{s.name}</span>
                <span className={`local-status local-status--${s.status}`}>
                  {SUGGESTION_STATUS[s.status] || s.status}
                </span>
              </li>
            ))}
          </ul>
        </>
      )}

      {tips.length > 0 && (
        <>
          <h3 className="local-contrib__subtitle">Your tips</h3>
          <ul className="local-contrib__list">
            {tips.map((t) => (
              <li key={t.id} className="local-contrib__item">
                <span className="local-contrib__tip">
                  <span className="local-contrib__name">{t.local_businesses?.name || "A local business"}</span>
                  <span className="local-contrib__quote">{t.tip}</span>
                </span>
                <span className={`local-status ${t.approved ? "local-status--added" : "local-status--pending"}`}>
                  {t.approved ? "Live" : "Waiting for review"}
                </span>
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  );
}
