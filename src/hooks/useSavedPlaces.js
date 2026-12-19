import { usePlaceList } from "./usePlaceList";

/* ---------------------------------------------------------------
   Roadmap item 5, saved places: which places the logged-in user has
   saved with the heart, from the saved_places table.

     const { status, saved, toggle, pending, error } = useSavedPlaces();

   saved is a Set of place ids, such as "fort" or "souq". Everything
   else (status values, saving, putting a heart back if a save fails)
   is described in usePlaceList.js.
------------------------------------------------------------------ */

export function useSavedPlaces() {
  const { ids, ...rest } = usePlaceList("saved_places");
  return { saved: ids, ...rest };
}
