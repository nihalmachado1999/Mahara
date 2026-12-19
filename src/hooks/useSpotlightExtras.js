import { useEffect, useState } from "react";
import { supabase } from "../lib/supabaseClient";

/* ---------------------------------------------------------------
   Roadmap item 4. For the spotlight businesses in a trip (the stops
   with a businessId), loads:
     - suggestedByLocal: the public "Suggested by a local" credit
     - tips: approved local tips, newest first
   Returns { [businessId]: { suggestedByLocal, tips: [{ id, tip }] } }.

   Read-only, and RLS only returns approved tips on verified, active
   businesses. If either read fails (say, the SQL hasn't been run yet),
   that part is left out and the planner shows the stop as before.
   Fresh on every load, so a tip approved today shows on a trip saved
   last week.
------------------------------------------------------------------ */

export function businessIdsIn(days) {
  const ids = new Set();
  for (const day of days || []) {
    for (const act of day.activities || []) {
      if (typeof act.businessId === "string" && act.businessId) ids.add(act.businessId);
    }
  }
  return [...ids].sort();
}

export function useSpotlightExtras(days) {
  const key = businessIdsIn(days).join(",");
  const [loaded, setLoaded] = useState({ key: "", extras: {} });

  useEffect(() => {
    if (!key) return;
    let alive = true;
    const ids = key.split(",");
    Promise.all([
      supabase.from("local_businesses").select("id, suggested_by_local").in("id", ids),
      supabase
        .from("business_tips")
        .select("id, business_id, tip")
        .in("business_id", ids)
        .eq("approved", true)
        .order("created_at", { ascending: false }),
    ]).then(([businesses, tips]) => {
      if (!alive) return;
      const extras = {};
      for (const id of ids) extras[id] = { suggestedByLocal: false, tips: [] };
      if (businesses.error) {
        console.warn("Spotlight credit unavailable:", businesses.error.message);
      } else {
        for (const b of businesses.data || []) {
          if (extras[b.id]) extras[b.id].suggestedByLocal = b.suggested_by_local === true;
        }
      }
      if (tips.error) {
        console.warn("Local tips unavailable:", tips.error.message);
      } else {
        for (const t of tips.data || []) extras[t.business_id]?.tips.push({ id: t.id, tip: t.tip });
      }
      setLoaded({ key, extras });
    });
    return () => {
      alive = false;
    };
  }, [key]);

  // Only hand back results for the trip as it is now.
  return key && loaded.key === key ? loaded.extras : {};
}
