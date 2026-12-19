import { MinusIcon, PlusIcon } from "./icons";
import Button from "../ui/Button";
import FormField, { FieldGroup } from "../ui/FormField";
import { ACCESS_NEEDS } from "../../data/accessNeeds";

/* The trip form. Presentational only: every value and setter comes from
   ItineraryPlanner, which still owns the state and builds the payload.
   The option ids below are sent to the edge functions — do not rename. */

const INTERESTS = [
  { id: "heritage", label: "Pearling & Heritage" },
  { id: "food", label: "Food & Souqs" },
  { id: "beaches", label: "Beaches & Coast" },
  { id: "nightlife", label: "Nightlife" },
  { id: "family", label: "Family Fun" },
  { id: "nature", label: "Nature & Outdoors" },
  { id: "shopping", label: "Shopping" },
  { id: "culture", label: "Art & Museums" },
];

const PACE_OPTIONS = [
  { id: "relaxed", label: "Relaxed", desc: "2–3 stops/day" },
  { id: "balanced", label: "Balanced", desc: "4–5 stops/day" },
  { id: "packed", label: "Packed", desc: "6+ stops/day" },
];

const FAMILY_OPTIONS = [
  { id: "solo", label: "Solo" },
  { id: "couple", label: "Couple" },
  { id: "family", label: "Family w/ Kids" },
  { id: "friends", label: "Friends Group" },
];

const BUDGET_TIERS = [
  { id: "budget", label: "Budget", desc: "Under 15 BD/day" },
  { id: "comfort", label: "Comfort", desc: "15–40 BD/day" },
  { id: "luxury", label: "Luxury", desc: "40+ BD/day" },
];

function Segmented({ legend, options, value, onChange }) {
  // Four options read badly four-across in a 400px column, so they go 2 × 2.
  const cols = options.length > 3 ? 2 : options.length;
  return (
    <FieldGroup legend={legend}>
      <div className="planner-seg" style={{ "--planner-seg-cols": cols }}>
        {options.map((opt) => (
          <button
            key={opt.id}
            type="button"
            className="planner-seg__btn"
            aria-pressed={value === opt.id}
            onClick={() => onChange(opt.id)}
          >
            <span className="planner-seg__label">{opt.label}</span>
            {opt.desc && <span className="planner-seg__desc">{opt.desc}</span>}
          </button>
        ))}
      </div>
    </FieldGroup>
  );
}

export default function PlannerForm({
  days,
  setDays,
  startDate,
  setStartDate,
  budgetTier,
  setBudgetTier,
  pace,
  setPace,
  familyType,
  setFamilyType,
  interests,
  toggleInterest,
  accessNeeds = [],
  toggleAccessNeed,
  status,
  onSubmit,
}) {
  return (
    <form className="planner-form" onSubmit={onSubmit} aria-label="Trip details">
      <FieldGroup legend="Trip length">
        <div className="planner-stepper">
          <button
            type="button"
            className="planner-stepper__btn"
            aria-label="One day fewer"
            disabled={days <= 1}
            onClick={() => setDays((d) => Math.max(1, d - 1))}
          >
            <MinusIcon />
          </button>
          <output className="planner-stepper__value" aria-live="polite">
            {days} {days === 1 ? "day" : "days"}
          </output>
          <button
            type="button"
            className="planner-stepper__btn"
            aria-label="One day more"
            disabled={days >= 14}
            onClick={() => setDays((d) => Math.min(14, d + 1))}
          >
            <PlusIcon />
          </button>
        </div>
      </FieldGroup>

      <FormField label="Start date">
        <input
          type="date"
          className="ui-input"
          value={startDate}
          min={new Date().toISOString().split("T")[0]}
          onChange={(e) => setStartDate(e.target.value)}
        />
      </FormField>

      <Segmented legend="Budget tier" options={BUDGET_TIERS} value={budgetTier} onChange={setBudgetTier} />
      <Segmented legend="Pace" options={PACE_OPTIONS} value={pace} onChange={setPace} />
      <Segmented legend="Traveling as" options={FAMILY_OPTIONS} value={familyType} onChange={setFamilyType} />

      <FieldGroup legend="Interests">
        <div className="planner-chips">
          {INTERESTS.map((opt) => (
            <button
              key={opt.id}
              type="button"
              className="planner-chip"
              aria-pressed={interests.includes(opt.id)}
              onClick={() => toggleInterest(opt.id)}
            >
              {opt.label}
            </button>
          ))}
        </div>
      </FieldGroup>

      {/* Roadmap item 6. Optional; Replan and Swap use the same choices. */}
      <FieldGroup
        legend="Access needs"
        hint="Optional. Pick any that apply to someone in your group, and the plan favours places that suit them."
      >
        <div className="planner-chips">
          {ACCESS_NEEDS.map((opt) => (
            <button
              key={opt.id}
              type="button"
              className="planner-chip"
              aria-pressed={accessNeeds.includes(opt.id)}
              onClick={() => toggleAccessNeed(opt.id)}
            >
              {opt.label}
            </button>
          ))}
        </div>
      </FieldGroup>

      <Button type="submit" fullWidth disabled={status === "loading"}>
        {status === "loading" ? "Building your itinerary…" : "Generate itinerary"}
      </Button>
    </form>
  );
}
