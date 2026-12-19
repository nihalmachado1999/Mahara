import { useEffect, useState } from "react";
import { supabase } from "../lib/supabaseClient";

/* ---------------------------------------------------------------
   The logged-in user's id, kept up to date:
     undefined  not known yet (the first moment after load)
     null       logged out
     "<uuid>"   logged in

   Reads auth the same way Nav does (getSession plus
   onAuthStateChange) and changes nothing about auth itself.
------------------------------------------------------------------ */

export function useAuthUserId() {
  const [userId, setUserId] = useState(undefined);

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

  return userId;
}
