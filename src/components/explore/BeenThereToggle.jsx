import "./explore.css";

/* ---------------------------------------------------------------
   "Been there" toggle for the Explore Bahrain checklist (roadmap
   item 3). The pearl is the same tick the planner uses for "done",
   so ticking something off looks the same everywhere in the app.

     <BeenThereToggle placeTitle="Bahrain Fort" pressed busy onToggle={fn} />

   Screen readers hear "Been there: Bahrain Fort, toggle button,
   pressed / not pressed". The label starts with the visible words, so
   voice control ("click Been there") still works. While a save is in
   flight the button stays focusable and is marked aria-busy; the hook
   ignores repeat clicks.
------------------------------------------------------------------ */

export default function BeenThereToggle({ placeTitle, pressed, busy = false, onToggle, className = "" }) {
  const classes = ["been-there", pressed && "is-on", className].filter(Boolean).join(" ");
  return (
    <button
      type="button"
      className={classes}
      aria-label={`Been there: ${placeTitle}`}
      aria-pressed={pressed}
      aria-busy={busy || undefined}
      onClick={onToggle}
    >
      <span className="been-there__pearl" aria-hidden="true" />
      Been there
    </button>
  );
}
