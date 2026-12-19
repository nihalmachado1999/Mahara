import { useCallback, useEffect, useState } from "react";
import { supabase } from "../lib/supabaseClient";
import { useAuthUserId } from "./useAuthUserId";

/* ---------------------------------------------------------------
   A logged-in user's own list of places, kept in a table with one
   row per (user_id, place_id). Shared by:
     - useExploredPlaces  (explored_places, roadmap item 3)
     - useSavedPlaces     (saved_places,    roadmap item 5)

     const { status, ids, toggle, pending, error } = usePlaceList("saved_places");

   status:  "loading" | "logged-out" | "ready" | "unavailable"
            "unavailable" means the table couldn't be read (for
            example, its SQL hasn't been run yet). Pages hide the
            feature then, instead of showing an error to visitors.
   ids:     Set of place ids from src/data/places.js, such as "fort".
   toggle:  adds a place, or removes it. The change shows at once and
            is put back if saving fails.
   pending: Set of place ids still being saved.
   error:   message for the last failed save, or "".

   Row security in the database decides whose rows can be read or
   written; the user_id sent here only has to match it.
------------------------------------------------------------------ */

export function usePlaceList(table) {
  const userId = useAuthUserId(); // undefined = not known yet, null = logged out
  const [status, setStatus] = useState("loading");
  const [ids, setIds] = useState(() => new Set());
  const [pending, setPending] = useState(() => new Set());
  const [error, setError] = useState("");

  useEffect(() => {
    if (userId === undefined) return;
    if (userId === null) {
      setIds(new Set());
      setStatus("logged-out");
      return;
    }
    let alive = true;
    setStatus("loading");
    supabase
      .from(table)
      .select("place_id")
      .eq("user_id", userId)
      .then(({ data, error: readError }) => {
        if (!alive) return;
        if (readError) {
          console.warn(`${table} unavailable:`, readError.message);
          setStatus("unavailable");
          return;
        }
        setIds(new Set((data || []).map((row) => row.place_id)));
        setStatus("ready");
      });
    return () => {
      alive = false;
    };
  }, [userId, table]);

  const toggle = useCallback(
    async (placeId) => {
      if (!userId || pending.has(placeId)) return;
      const wasOn = ids.has(placeId);

      const flip = (on) =>
        setIds((prev) => {
          const next = new Set(prev);
          if (on) next.add(placeId);
          else next.delete(placeId);
          return next;
        });

      setError("");
      flip(!wasOn);
      setPending((prev) => new Set(prev).add(placeId));

      const { error: saveError } = wasOn
        ? await supabase.from(table).delete().eq("user_id", userId).eq("place_id", placeId)
        : await supabase.from(table).insert({ user_id: userId, place_id: placeId });

      setPending((prev) => {
        const next = new Set(prev);
        next.delete(placeId);
        return next;
      });

      // 23505 = already there (say, added in another tab): the change is right.
      if (saveError && saveError.code !== "23505") {
        flip(wasOn);
        setError("That didn't save. Check your connection and try again.");
      }
    },
    [userId, pending, ids, table],
  );

  return { status, ids, toggle, pending, error };
}
