import { useId, useState } from "react";
import Button from "../ui/Button";
import TextLink from "../ui/TextLink";
import FormField from "../ui/FormField";
import { addTip, lengthProblem, LIMITS } from "../../lib/localContributions";

/* ---------------------------------------------------------------
   Local tips under a spotlight stop (roadmap item 4).
   - Shows up to two approved tips, newest first.
   - Logged-in users can add a tip. It stays hidden until Nihal
     approves it, so the form says so instead of showing it.
   Rendered by DayTimeline only for stops with a businessId.
------------------------------------------------------------------ */

const SHOWN = 2;

export default function StopTips({ businessId, placeName, tips = [], userId }) {
  const inputId = useId();
  const [open, setOpen] = useState(false);
  const [text, setText] = useState("");
  const [sending, setSending] = useState(false);
  const [sent, setSent] = useState(false);
  const [error, setError] = useState("");

  async function send() {
    const problem = lengthProblem(text, LIMITS.tip, "Your tip");
    if (problem) {
      setError(problem);
      return;
    }
    setSending(true);
    setError("");
    const message = await addTip(userId, businessId, text);
    setSending(false);
    if (message) {
      setError(message);
      return;
    }
    setSent(true);
    setOpen(false);
    setText("");
  }

  const canAdd = typeof userId === "string";
  if (tips.length === 0 && !canAdd) return null;

  return (
    <div className="planner-stop__tips">
      {tips.length > 0 && (
        <>
          <span className="planner-stop__tips-label">Local tips</span>
          <ul className="planner-stop__tip-list">
            {tips.slice(0, SHOWN).map((t) => (
              <li key={t.id} className="planner-stop__tip">
                {t.tip}
              </li>
            ))}
          </ul>
        </>
      )}

      {canAdd && sent && (
        <p className="planner-stop__tip-thanks" role="status">
          Thanks. Your tip will show here once it's been checked.
        </p>
      )}

      {canAdd && !sent && !open && (
        <TextLink arrow={false} onClick={() => setOpen(true)}>
          Add a tip
        </TextLink>
      )}

      {canAdd && open && (
        <div className="planner-inline-form">
          <FormField
            label={`Your tip for ${placeName}`}
            hint={`${LIMITS.tip.min} to ${LIMITS.tip.max} characters. It shows here once it's been checked.`}
            error={error}
          >
            <textarea
              id={inputId}
              className="ui-input planner-stop__tip-input"
              rows={3}
              maxLength={LIMITS.tip.max}
              value={text}
              onChange={(e) => setText(e.target.value)}
              placeholder="What should a visitor know? Best time to go, what to order…"
            />
          </FormField>
          <div className="planner-inline-form__actions">
            <Button size="sm" onClick={send} disabled={sending}>
              {sending ? "Sending…" : "Send tip"}
            </Button>
            <Button
              variant="quiet"
              size="sm"
              onClick={() => {
                setOpen(false);
                setError("");
              }}
              disabled={sending}
            >
              Cancel
            </Button>
          </div>
        </div>
      )}
    </div>
  );
}
