import "./saved.css";

/* ---------------------------------------------------------------
   Heart for saved places (roadmap item 5). Used on each Destinations
   card and in the Saved places list on Profile, so saving looks and
   sounds the same in both places.

     <SaveHeart placeTitle="Bahrain Fort" pressed busy onToggle={fn} className="..." />

   Screen readers hear "Save: Bahrain Fort, toggle button, pressed /
   not pressed". Leave pressed undefined when the heart can't save
   (a visitor who isn't logged in): it is then a plain button, and
   the page decides what a click does. The heart is filled when on.
------------------------------------------------------------------ */

function HeartIcon() {
  return (
    <svg width="15" height="15" viewBox="0 0 24 24" fill="none" aria-hidden="true" focusable="false">
      <path
        d="M12 21s-7-4.5-9.5-9C.5 8 2 4 6 4c2 0 4 1.2 6 4 2-2.8 4-4 6-4 4 0 5.5 4 3.5 8-2.5 4.5-9.5 9-9.5 9z"
        stroke="currentColor"
        strokeWidth="1.6"
        strokeLinejoin="round"
      />
    </svg>
  );
}

export default function SaveHeart({ placeTitle, pressed, busy = false, onToggle, className = "" }) {
  const classes = ["save-heart", pressed && "is-on", className].filter(Boolean).join(" ");
  return (
    <button
      type="button"
      className={classes}
      aria-label={`Save: ${placeTitle}`}
      aria-pressed={pressed === undefined ? undefined : pressed}
      aria-busy={busy || undefined}
      onClick={onToggle}
    >
      <HeartIcon />
    </button>
  );
}
