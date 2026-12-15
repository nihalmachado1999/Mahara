/* ---------------------------------------------------------------
   Pending trip — keeps an unsaved itinerary alive across the trip
   to /login, so "Log in to save" doesn't throw the plan away.

   Flow:
     planner: user presses "Log in" to save  -> stashPendingTrip()
     /login -> signs in -> lands on /profile
     profile: hasPendingTrip()               -> navigate("/plan")
     planner: on mount, takePendingTrip()    -> trip is back

   localStorage, not sessionStorage, so it also survives a sign-up
   whose confirmation link opens in a new tab. Entries expire after
   an hour so an old trip never ambushes someone days later. Every
   access is wrapped in try/catch: storage can be full, disabled, or
   throw in private browsing, and none of that should break the app.
------------------------------------------------------------------ */

const KEY = "mahara-pending-trip";
const MAX_AGE_MS = 60 * 60 * 1000; // 1 hour

function clearPendingTrip() {
  try {
    localStorage.removeItem(KEY);
  } catch {
    /* storage unavailable: nothing to clear */
  }
}

function readPendingTrip() {
  let entry = null;
  try {
    const raw = localStorage.getItem(KEY);
    entry = raw ? JSON.parse(raw) : null;
  } catch {
    entry = null;
  }
  if (!entry || typeof entry.savedAt !== "number") return null;
  if (Date.now() - entry.savedAt > MAX_AGE_MS) {
    clearPendingTrip();
    return null;
  }
  if (!entry.itinerary || !Array.isArray(entry.itinerary.days)) return null;
  return entry;
}

// trip: { itinerary, prefs: { days, startDate, budgetTier, interests, pace, familyType } }
export function stashPendingTrip(trip) {
  if (!trip?.itinerary) return;
  try {
    localStorage.setItem(KEY, JSON.stringify({ ...trip, savedAt: Date.now() }));
  } catch {
    /* storage full or disabled: the old behaviour (trip lost) is the fallback */
  }
}

export function hasPendingTrip() {
  return readPendingTrip() !== null;
}

// Returns the stashed trip and removes it, so it is restored exactly once.
export function takePendingTrip() {
  const entry = readPendingTrip();
  clearPendingTrip();
  return entry;
}
