import AiSociety.Spec

/-!
# Bounds on the task block

The automation frontier stays in `[0, 1]` and adopted automation stays between zero and the
frontier (equations T2, T3 of `docs/model.md`), in every linearly ordered field.
-/

namespace AiSociety.Spec

variable {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.IsLinearOrder α]
  [Std.LawfulOrderLT α] [Lean.Grind.OrderedRing α] [DecidableLT α]

theorem clamp_mem {lo hi : α} (x : α) (h : lo ≤ hi) :
    lo ≤ clamp lo hi x ∧ clamp lo hi x ≤ hi := by
  unfold clamp
  split <;> (try split) <;> grind

theorem clamp_of_mem {lo hi x : α} (h₁ : lo ≤ x) (h₂ : x ≤ hi) : clamp lo hi x = x := by
  unfold clamp
  split <;> (try split) <;> grind

theorem pos_nonneg (x : α) : 0 ≤ pos x := by
  unfold pos
  split <;> grind

/-- (T2) The feasible-automation share stays in `[0, 1]`. -/
theorem frontierStep_mem (dt lamI phiMax nu phi : α) :
    0 ≤ frontierStep dt lamI phiMax nu phi ∧ frontierStep dt lamI phiMax nu phi ≤ 1 :=
  clamp_mem _ (by grind)

/-- (T3) Adopted automation stays between zero and the frontier. -/
theorem adoptionStep_mem (dt kappa profitable nu phiNext a : α) (h : 0 ≤ phiNext) :
    0 ≤ adoptionStep dt kappa profitable nu phiNext a ∧
      adoptionStep dt kappa profitable nu phiNext a ≤ phiNext :=
  clamp_mem _ h

/-- Limiting case: without adoption (`κ π = 0`) and without new tasks, automation that is
within the frontier stays where it is. -/
theorem adoptionStep_no_adoption (dt phiNext a : α) (h₀ : 0 ≤ a) (h₁ : a ≤ phiNext) :
    adoptionStep dt 0 0 0 phiNext a = a := by
  unfold adoptionStep adoptionFlow
  rw [clamp_of_mem] <;> grind

/-- Adoption flows are non-negative when the adoption hazard and the profitability weight are:
automation is never reversed by adoption itself (only diluted by new tasks). -/
theorem adoptionFlow_nonneg (dt kappa profitable phiNext a : α) (hdt : 0 ≤ dt)
    (hk : 0 ≤ kappa) (hp : 0 ≤ profitable) : 0 ≤ adoptionFlow dt kappa profitable phiNext a := by
  unfold adoptionFlow
  have := pos_nonneg (phiNext - a)
  have h1 : 0 ≤ dt * kappa := Lean.Grind.OrderedRing.mul_nonneg hdt hk
  have h2 : 0 ≤ dt * kappa * profitable := Lean.Grind.OrderedRing.mul_nonneg h1 hp
  exact Lean.Grind.OrderedRing.mul_nonneg h2 this

end AiSociety.Spec
