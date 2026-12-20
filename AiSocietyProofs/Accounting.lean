import AiSociety.Spec

/-!
# Accounting identities

The income accounts of `AiSociety.Spec` (equations A1–A8 of `docs/model.md`) and the
labour-market flow equations (L5–L7) satisfy their identities exactly in every field — in
particular in `ℚ` and `ℝ`. The simulator evaluates the same definitions in `Float`, where the
identities hold up to rounding (checked by `lake test`).
-/

namespace AiSociety.Spec

variable {α : Type} [Lean.Grind.Field α]

namespace Accounts

variable (x : Accounts α)

/-- The four income shares (labour, traditional capital, AI capital, rents) sum to one. -/
theorem shares_sum_one (h : x.output ≠ 0) :
    x.laborShare + x.capitalShare + x.aiShare + x.rentShare = 1 := by
  simp only [laborShare, capitalShare, aiShare, rentShare, rents]
  grind

/-- The government budget balances by construction of the lump-sum transfer. -/
theorem budget_balanced :
    x.taxRevenue = x.govConsumption + x.benefits + x.ubi + x.retraining + x.lumpSum := by
  simp only [lumpSum]
  grind

/-- Disposable income is output net of the resources used by recruiting, government
consumption and retraining: taxes and transfers only redistribute. -/
theorem disposable_eq :
    x.disposable = x.output - x.vacancyCost - x.govConsumption - x.retraining := by
  simp only [disposable, lumpSum, capitalIncome, rents]
  grind

/-- Resource constraint: output is used for consumption, investment (= saving), government
consumption, recruiting and retraining. -/
theorem resource_constraint :
    x.output = x.consumption + x.saving + x.govConsumption + x.vacancyCost + x.retraining := by
  simp only [consumption, saving, disposable, lumpSum, capitalIncome, rents]
  grind

/-- (D1) Owners keep `1 − τ_K` of net capital income other than AI income and
`(1 − τ_K)(1 − τ_C)` of net AI income: the AI tax is a wedge of exactly `τ_C` between the
after-tax returns, which is what the portfolio choice (K1) and the adoption user cost (T4)
use. -/
theorem netCapitalIncome_split :
    x.netCapitalIncome =
      (1 - x.capitalTax) * (x.capitalIncome - x.depreciation - x.netAiIncome) +
        (1 - x.capitalTax) * (1 - x.aiTax) * x.netAiIncome := by
  simp only [netCapitalIncome, capitalTaxRevenue]
  grind

end Accounts

/-- Workers are conserved: the labour force of a group changes only by entry, retirement and
reallocation across groups. -/
theorem labour_force_step (e u m hires separations displaced entrants retrained reallocIn
    reallocOut retiredE retiredU retiredM : α) :
    employmentStep e hires separations displaced retiredE +
      unemploymentStep u hires separations entrants retrained reallocIn reallocOut retiredU +
      mismatchStep m displaced retrained retiredM =
    e + u + m + entrants + reallocIn - reallocOut - (retiredE + retiredU + retiredM) := by
  simp only [employmentStep, unemploymentStep, mismatchStep]
  grind

/-- The flow steady state `u* = s/(s + f)` equates inflows `s (1 − u*)` and outflows `f u*`. -/
theorem flowSteadyState_balances (s f : α) (h : s + f ≠ 0) :
    s * (1 - flowSteadyStateUnemployment s f) = f * flowSteadyStateUnemployment s f := by
  simp only [flowSteadyStateUnemployment]
  grind

end AiSociety.Spec
