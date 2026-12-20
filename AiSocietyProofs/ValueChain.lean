import AiSociety.ValueChain.Spec

/-!
# Value chain: identities and bounds

The pricing and surplus-accounting equations of `AiSociety.ValueChain.Spec` (V1–V9 of
`docs/model.md`) hold exactly in every field. The simulator evaluates the same definitions in
`Float`; `lake test` checks the identities there up to rounding.
-/

namespace AiSociety.ValueChain.Spec

section Field

variable {α : Type} [Lean.Grind.Field α]

/-- The delivered price is the competitive cost plus the rents of the three layers:
`m = 1 + μ_H θ_H + (1 − ω) μ_M ((1 + μ_H) θ_H + θ_M) + μ_I (p_M + θ_I)`. -/
theorem Chain.deliveredPrice_eq (c : Chain α)
    (h : c.computeCost + c.providerCost + c.intermediaryCost = 1) :
    c.deliveredPrice = 1 + c.computeRent + c.providerRent + c.intermediaryRent := by
  simp only [Chain.deliveredPrice, Chain.modelPrice, Chain.closedModelPrice, Chain.openModelPrice,
    Chain.computePrice, Chain.computeRent, Chain.providerRent, Chain.intermediaryRent]
  grind

variable (s : Split α)

/-- The gain of the adopting firms is split between their owners and consumers. -/
theorem Split.owners_add_consumers : s.owners + s.consumers = s.adopters := by
  simp only [Split.owners, Split.consumers]
  grind

/-- The six parts add up to the AI surplus. -/
theorem Split.parts_sum :
    s.workers + s.compute + s.providers + s.intermediaries + s.owners + s.consumers =
      s.surplus := by
  simp only [Split.owners, Split.consumers, Split.adopters]
  grind

/-- The six shares of the surplus sum to one. -/
theorem Split.shares_sum_one (h : s.surplus ≠ 0) :
    s.workersShare + s.computeShare + s.providersShare + s.intermediariesShare +
      s.ownersShare + s.consumersShare = 1 := by
  simp only [Split.workersShare, Split.computeShare, Split.providersShare,
    Split.intermediariesShare, Split.ownersShare, Split.consumersShare, Split.owners,
    Split.consumers, Split.adopters]
  grind

end Field

section Ordered

variable {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.IsLinearOrder α] [Std.LawfulOrderLT α]
  [Lean.Grind.OrderedRing α]

/-- With non-negative cost shares and markups and an open-weight share in `[0, 1]`, the
delivered price is at least the competitive cost: markups never make AI services cheaper. -/
theorem Chain.one_le_deliveredPrice (c : Chain α)
    (h : c.computeCost + c.providerCost + c.intermediaryCost = 1)
    (hH : 0 ≤ c.computeCost) (hM : 0 ≤ c.providerCost) (hI : 0 ≤ c.intermediaryCost)
    (mH : 0 ≤ c.computeMarkup) (mM : 0 ≤ c.providerMarkup) (mI : 0 ≤ c.intermediaryMarkup)
    (ω0 : 0 ≤ c.openShare) (ω1 : c.openShare ≤ 1) :
    1 ≤ c.deliveredPrice := by
  rw [Chain.deliveredPrice_eq c h]
  simp only [Chain.modelPrice, Chain.closedModelPrice, Chain.openModelPrice,
    Chain.computePrice, Chain.computeRent, Chain.providerRent, Chain.intermediaryRent]
  have h1 : 0 ≤ c.computeMarkup * c.computeCost := Lean.Grind.OrderedRing.mul_nonneg mH hH
  have h2 : 0 ≤ (1 + c.computeMarkup) * c.computeCost + c.providerCost := by
    have := Lean.Grind.OrderedRing.mul_nonneg (by grind : (0 : α) ≤ 1 + c.computeMarkup) hH
    grind
  have h3 : 0 ≤ (1 - c.openShare) * c.providerMarkup *
      ((1 + c.computeMarkup) * c.computeCost + c.providerCost) :=
    Lean.Grind.OrderedRing.mul_nonneg
      (Lean.Grind.OrderedRing.mul_nonneg (by grind) mM) h2
  have h4 : 0 ≤ (1 - c.openShare) * ((1 + c.providerMarkup) *
      ((1 + c.computeMarkup) * c.computeCost + c.providerCost)) +
      c.openShare * ((1 + c.computeMarkup) * c.computeCost + c.providerCost) +
      c.intermediaryCost := by
    have a := Lean.Grind.OrderedRing.mul_nonneg (by grind : (0 : α) ≤ 1 - c.openShare)
      (Lean.Grind.OrderedRing.mul_nonneg (by grind : (0 : α) ≤ 1 + c.providerMarkup) h2)
    have b := Lean.Grind.OrderedRing.mul_nonneg ω0 h2
    grind
  have h5 := Lean.Grind.OrderedRing.mul_nonneg mI h4
  grind

end Ordered

end AiSociety.ValueChain.Spec
