import { useEffect, useRef, useState } from "react";
import { PLACES } from "../../data/places";
import { useSavedPlaces } from "../../hooks/useSavedPlaces";
import TextLink from "../ui/TextLink";
import SaveHeart from "./SaveHeart";
import "../explore/explore.css";
import "./saved.css";

/* ---------------------------------------------------------------
   Saved places on Profile (roadmap item 5): the places this user has
   saved with the heart on Destinations. Unsaving here takes the
   place off the list; if that fails to save, it comes back.

   The footer's "Saved Places" link points at /profile#saved-places.
   The list loads after the page does, so the browser can't jump to it
   by itself: this scrolls to it once it's there.
------------------------------------------------------------------ */

export default function SavedPlacesList() {
  const { status, saved, toggle, pending, error } = useSavedPlaces();
  const sectionRef = useRef(null);
  const [jumped, setJumped] = useState(false);

  useEffect(() => {
    if (jumped || status === "loading" || status === "logged-out") return;
    if (window.location.hash === "#saved-places" && sectionRef.current) {
      sectionRef.current.scrollIntoView();
    }
    setJumped(true);
  }, [status, jumped]);

  // Profile already sends logged-out visitors to /login.
  if (status === "loading" || status === "logged-out") return null;

  const places = PLACES.filter((p) => saved.has(p.id) || pending.has(p.id));

  return (
    <section id="saved-places" ref={sectionRef} className="explore-list saved-list" aria-labelledby="saved-list-title">
      <div className="explore-list__head">
        <h2 id="saved-list-title" className="explore-list__title">
          Saved places
        </h2>
        {status === "ready" && places.length > 0 && (
          <p className="explore-list__count">
            <b>{places.length}</b> saved
          </p>
        )}
      </div>

      {status === "unavailable" ? (
        <p className="explore-note">Your saved places couldn't load right now. Try again later.</p>
      ) : places.length === 0 ? (
        <p className="explore-note">
          Nothing saved yet. Tap the heart on any place in{" "}
          <TextLink href="/destinations" arrow={false}>
            Destinations
          </TextLink>{" "}
          to keep it here.
        </p>
      ) : (
        <ul className="explore-list__items">
          {places.map((p) => (
            <li key={p.id} className="explore-list__item">
              <div className="explore-list__place">
                <span className="explore-list__name">{p.title}</span>
                <span className="explore-list__loc">{p.loc}</span>
              </div>
              <SaveHeart
                placeTitle={p.title}
                pressed={saved.has(p.id)}
                busy={pending.has(p.id)}
                onToggle={() => toggle(p.id)}
                className="saved-list__heart"
              />
            </li>
          ))}
        </ul>
      )}
      {error && (
        <p className="ui-field__error" role="alert">
          {error}
        </p>
      )}
    </section>
  );
}
