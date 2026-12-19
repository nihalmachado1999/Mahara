import { PLACES } from "../../data/places";
import { useExploredPlaces } from "../../hooks/useExploredPlaces";
import BeenThereToggle from "./BeenThereToggle";
import "./explore.css";

/* ---------------------------------------------------------------
   Explore Bahrain checklist on Profile (roadmap item 3): every place
   on the Destinations page, each with a "Been there" toggle, and how
   many are ticked off. A count only: no points, streaks or badges
   (MAHARA_ROADMAP, "The core idea").
------------------------------------------------------------------ */

export default function ExploreChecklist() {
  const { status, explored, toggle, pending, error } = useExploredPlaces();

  // Profile already sends logged-out visitors to /login.
  if (status === "loading" || status === "logged-out") return null;

  const count = PLACES.filter((p) => explored.has(p.id)).length;

  return (
    <section className="explore-list" aria-labelledby="explore-list-title">
      <div className="explore-list__head">
        <h2 id="explore-list-title" className="explore-list__title">
          Explore Bahrain
        </h2>
        {status === "ready" && (
          <p className="explore-list__count">
            <b>{count}</b> of {PLACES.length} places
          </p>
        )}
      </div>

      {status === "unavailable" ? (
        <p className="explore-note">Your checklist couldn't load right now. Try again later.</p>
      ) : (
        <>
          <p className="explore-note">Tick off the places around Bahrain you've been to.</p>
          <ul className="explore-list__items">
            {PLACES.map((p) => (
              <li key={p.id} className="explore-list__item">
                <div className="explore-list__place">
                  <span className="explore-list__name">{p.title}</span>
                  <span className="explore-list__loc">{p.loc}</span>
                </div>
                <BeenThereToggle
                  placeTitle={p.title}
                  pressed={explored.has(p.id)}
                  busy={pending.has(p.id)}
                  onToggle={() => toggle(p.id)}
                />
              </li>
            ))}
          </ul>
          {error && (
            <p className="ui-field__error" role="alert">
              {error}
            </p>
          )}
        </>
      )}
    </section>
  );
}
