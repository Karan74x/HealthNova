import { RISK_VARIANT } from "../utils/format";

// How many of the three bars are filled for each risk band
const RISK_BARS = { Low: 1, Moderate: 2, High: 3 };

/*
 * The risk level of a prediction. The level is told three ways at once: the
 * word, the colour of the tag and the number of filled bars, so Low,
 * Moderate and High stay distinct for colour-blind readers and in greyscale.
 * `suffix` adds text after the level, as in "High risk".
 */
export default function RiskBadge({ level, suffix = "" }) {
  const variant = RISK_VARIANT[level] || "neutral";
  const filled = RISK_BARS[level] || 0;
  return (
    <span className={`badge badge-${variant} badge-risk`}>
      <span className="risk-meter" aria-hidden="true">
        {[1, 2, 3].map((bar) => (
          <i key={bar} className={bar <= filled ? "is-on" : undefined} />
        ))}
      </span>
      {level || "—"}
      {suffix}
    </span>
  );
}
