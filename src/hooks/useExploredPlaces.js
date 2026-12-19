import { useCallback, useEffect, useState } from "react";
import { supabase } from "../lib/supabaseClient";

/* ---------------------------------------------------------------
   Roadmap item 3, "Explore Bahrain": which places the logged-in user
   has ticked off, from the explored_places table.

     const { status, explored, toggle, pending, error } = useExploredPlaces();

   status:   "loading" | "logged-out" | "ready" | "unavailable"
             "unavailable" means the table couldn't be read (for
             example, the SQL hasn't been run yet). Pages hide the
             checklist then, instead of showing an error to visitors.
   explored: Set of place ids, such as "fort" or "souq".
   toggle:   ticks a place off, or unticks it. The tick shows at once
             and is put back if saving fails.
   pending:  Set of place ids still being saved.
   error:    message for the last failed save, or "".

   It reads who is logged in the same way Nav does (getSession plus
   onAuthStateChange) and changes nothing about auth itself. Row
   security in the database decides whose rows can be read or written;
   the user_id sent here only has to match it.
------------------------------------------------------------------ */

const TABLE = "explored_places";

export function useExploredPlaces() {
  const [userId, setUserId] = useState(undefined); // undefined = not known yet
  const [status, setStatus] = useState("loading");
  const [explored, setExplored] = useState(() => new Set());
  const [pending, setPending] = useState(() => new Set());
  const [error, setError] = useState("");

  useEffect(() => {
    let alive = true;
    supabase.auth.getSession().then(({ data: { session } }) => {
      if (alive) setUserId(session?.user?.id ?? null);
    });
    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((_event, session) => {
      if (alive) setUserId(session?.user?.id ?? null);
    });
    return () => {
      alive = false;
      subscription.unsubscribe();
    };
  }, []);

  useEffect(() => {
    if (userId === undefined) return;
    if (userId === null) {
      setExplored(new Set());
      setStatus("logged-out");
      return;
    }
    let alive = true;
    setStatus("loading");
    supabase
      .from(TABLE)
      .select("place_id")
      .eq("user_id", userId)
      .then(({ data, error: readError }) => {
        if (!alive) return;
        if (readError) {
          console.warn("Explore Bahrain checklist unavailable:", readError.message);
          setStatus("unavailable");
          return;
        }
        setExplored(new Set((data || []).map((row) => row.place_id)));
        setStatus("ready");
      });
    return () => {
      alive = false;
    };
  }, [userId]);

  const toggle = useCallback(
    async (placeId) => {
      if (!userId || pending.has(placeId)) return;
      const wasExplored = explored.has(placeId);

      const flip = (on) =>
        setExplored((prev) => {
          const next = new Set(prev);
          if (on) next.add(placeId);
          else next.delete(placeId);
          return next;
        });

      setError("");
      flip(!wasExplored);
      setPending((prev) => new Set(prev).add(placeId));

      const { error: saveError } = wasExplored
        ? await supabase.from(TABLE).delete().eq("user_id", userId).eq("place_id", placeId)
        : await supabase.from(TABLE).insert({ user_id: userId, place_id: placeId });

      setPending((prev) => {
        const next = new Set(prev);
        next.delete(placeId);
        return next;
      });

      // 23505 = already ticked (say, in another tab): the tick is right.
      if (saveError && saveError.code !== "23505") {
        flip(wasExplored);
        setError("That didn't save. Check your connection and try again.");
      }
    },
    [userId, pending, explored],
  );

  return { status, explored, toggle, pending, error };
}
