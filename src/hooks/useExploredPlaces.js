import { usePlaceList } from "./usePlaceList";

/* ---------------------------------------------------------------
   Roadmap item 3, "Explore Bahrain": which places the logged-in user
   has ticked off, from the explored_places table.

     const { status, explored, toggle, pending, error } = useExploredPlaces();

   explored is a Set of place ids, such as "fort" or "souq". Everything
   else (status values, saving, putting a tick back if a save fails)
   is described in usePlaceList.js.
------------------------------------------------------------------ */

export function useExploredPlaces() {
  const { ids, ...rest } = usePlaceList("explored_places");
  return { explored: ids, ...rest };
}
