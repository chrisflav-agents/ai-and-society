import AiSociety

/-!
# Value-chain tests

Identities of the surplus split along simulated paths, limiting cases (competitive chain, full
and zero pass-through), monotonicity in market structure, the demand-curve formulas, and the
scenario files in `scenarios/value-chain/`. Called from `Tests/Main.lean`.
-/

namespace Tests.ValueChain

open AiSociety AiSociety.ValueChain Lean

abbrev TestM := StateT (Nat × Array String) IO

def check (name : String) (ok : Bool) (detail : String := "") : TestM Unit :=
  modify fun (n, fs) =>
    if ok then (n + 1, fs) else (n, fs.push (if detail.isEmpty then name else s!"{name}: {detail}"))

def close (a b tol : Float) : Bool := (a - b).abs ≤ tol * max 1 (max a.abs b.abs)

def finite (x : Float) : Bool := !x.isNaN && !x.isInf

def section_ (title : String) : TestM Unit := IO.println s!"· {title}"

def dir : System.FilePath := "scenarios" / "value-chain"

def files : IO (Array System.FilePath) := do
  let entries ← dir.readDir
  let fs := entries.filter (·.fileName.endsWith ".json")
  return (fs.map (·.path)).qsort (·.toString < ·.toString)

def load (name : String) : IO (ValueChain.Params × AiSociety.Params) := do
  let (sc, eco) ← ValueChain.loadScenario (dir / s!"{name}.json")
  return (sc.valueChain, eco.params)

/-- A value chain in which every layer prices at cost and providers have no fixed costs. -/
def competitive (vc : ValueChain.Params) : ValueChain.Params :=
  { vc with
    compute := { markup := .const 0 },
    providers := { vc.providers with number := .const 1000, fixedCostShare := 0,
                                     openWeightPremium := .const 0 },
    intermediaries := { number := .const 1000, inHousePremium := 0 } }

def withPassThrough (vc : ValueChain.Params) (ρ : Float) : ValueChain.Params :=
  { vc with adopters := { passThrough := .const ρ } }

def parts (s : Spec.Split Float) : Array Float :=
  #[s.workers, s.compute, s.providers, s.intermediaries, s.owners, s.consumers]

def testFiles : TestM Unit := do
  section_ "value-chain scenario files load, validate and run"
  for path in ← files do
    let (sc, eco) ← ValueChain.loadScenario path
    let run := simulate eco.params sc.valueChain
    check s!"{path}: one record per year" (run.years.size == eco.params.simulation.years + 1)
    check s!"{path}: name matches file" (s!"{sc.name}.json" == path.fileName.getD "")
    let ok := run.years.all fun y =>
      (parts y.split).all finite && finite y.split.surplus && finite y.record.deliveredMarkup
    check s!"{path}: all outputs finite" ok
    let res := results sc eco run
    check s!"{path}: CSV has a row per year"
      ((((toCsv res).splitOn "\n").filter (· ≠ "")).length == run.years.size + 1)

def testIdentities (name : String) (vc : ValueChain.Params) (p : AiSociety.Params) : TestM Unit := do
  section_ s!"surplus identities along the {name} path"
  let run := simulate p vc
  let mut worstSum := 0.0
  let mut worstPrice := 0.0
  let mut worstAdopters := 0.0
  for y in run.years do
    let s := y.split
    let scale := max 1e-9 ((parts s).foldl (fun a x => max a x.abs) s.surplus.abs)
    worstSum := max worstSum ((parts s).foldl (· + ·) 0 - s.surplus).abs / scale
    worstAdopters := max worstAdopters ((s.owners + s.consumers - s.adopters).abs / scale)
    let c := chain vc y.record.demandElasticity (y.record.year - run.years[0]!.record.year)
    worstPrice := max worstPrice
      (c.deliveredPrice - (1 + c.computeRent + c.providerRent + c.intermediaryRent)).abs
    let r := y.record
    let recParts := #[r.workers, r.compute, r.providers, r.intermediaries, r.owners, r.consumers]
    worstSum := max worstSum ((recParts.foldl (· + ·) 0 - r.surplus).abs /
      max 1e-9 (recParts.foldl (fun a x => max a x.abs) r.surplus.abs))
  check "the six parts sum to the surplus" (worstSum < 1e-12) s!"{worstSum}"
  check "owners and consumers split the adopters' gain" (worstAdopters < 1e-12) s!"{worstAdopters}"
  check "delivered price = 1 + rents" (worstPrice < 1e-12) s!"{worstPrice}"
  let sm := run.summary
  let total := sm.workersShare + sm.computeShare + sm.providersShare + sm.intermediariesShare +
    sm.ownersShare + sm.consumersShare
  check "present-value shares sum to one" (close total 1 1e-12) s!"{total}"
  check "delivered price ≥ competitive cost" (run.years.all (·.record.deliveredMarkup ≥ -1e-15))
  check "AI use ∈ (0, 1]" (run.years.all fun y => y.record.aiUse > 0 && y.record.aiUse ≤ 1 + 1e-15)
  check "deadweight loss ≥ 0" (run.years.all (·.record.deadweightLoss ≥ -1e-15))
  -- (V6) the calibrated demand curve reproduces the gain
  let ok := run.years.all fun y =>
    let r := y.record
    r.outputGain ≤ 1e-9 || close (r.competitiveAiSpending / (r.demandElasticity - 1)) r.outputGain 1e-9
  check "competitive surplus under the demand curve equals the output gain" ok

def testLimits (vc : ValueChain.Params) (p : AiSociety.Params) : TestM Unit := do
  section_ "limiting cases"
  let run := simulate p (competitive vc)
  check "competitive chain: delivered price = cost"
    (run.years.all fun y => y.record.deliveredMarkup.abs < 1e-12 && y.record.aiUse == 1)
  check "competitive chain: no deadweight loss, no rents"
    (run.years.all fun y => y.record.deadweightLoss.abs < 1e-12 && y.split.compute.abs < 1e-12 &&
      y.split.providers.abs < 1e-12 && y.split.intermediaries.abs < 1e-12)
  check "competitive chain: surplus = output gain, workers get the wage gain"
    (run.years.all fun y => close y.record.surplus y.record.outputGain 1e-12 &&
      close y.record.workers y.record.wageGain 1e-12)
  let full := simulate p (withPassThrough vc 1)
  check "full pass-through: owners get nothing" (full.years.all (·.split.owners == 0))
  let none := simulate p (withPassThrough vc 0)
  check "zero pass-through: consumers get nothing" (none.years.all (·.split.consumers == 0))
  let noAi := simulate (counterfactual p) vc
  check "no AI progress: no output gain, no AI spending"
    (noAi.years.all fun y => y.record.outputGain.abs < 1e-12 && y.record.competitiveAiSpending == 0)

def testMonotonicity (vc : ValueChain.Params) (p : AiSociety.Params) : TestM Unit := do
  section_ "market structure"
  let withProviders (n : Float) : ValueChain.Params :=
    { vc with providers := { vc.providers with number := .const n, openWeightPremium := .const 100 } }
  let shares := [1, 2, 4, 8].map fun n => (simulate p (withProviders n)).summary.providersShare
  check "more providers → smaller provider share" ((shares.zip shares.tail).all fun (a, b) => a > b)
    s!"{shares}"
  let withOpen (ω : Float) : ValueChain.Params :=
    { vc with providers := { vc.providers with openWeightShare := .const ω } }
  let a := (simulate p (withOpen 0.1)).summary
  let b := (simulate p (withOpen 0.6)).summary
  check "more open-weight use → smaller provider share, larger surplus"
    (a.providersShare > b.providersShare && a.surplus < b.surplus)
  let withCompute (μ : Float) : ValueChain.Params := { vc with compute := { markup := .const μ } }
  let lo := (simulate p (withCompute 0.2)).summary
  let hi := (simulate p (withCompute 2.0)).summary
  check "higher compute markup → larger compute share, smaller surplus"
    (hi.computeShare > lo.computeShare && hi.surplus < lo.surplus)
  let withρ (ρ : Float) := (simulate p (withPassThrough vc ρ)).summary
  check "more pass-through → consumers gain at owners' expense"
    ((withρ 0.8).consumersShare > (withρ 0.2).consumersShare &&
     (withρ 0.8).ownersShare < (withρ 0.2).ownersShare &&
     close (withρ 0.8).surplus (withρ 0.2).surplus 1e-12)

def testFormulas : TestM Unit := do
  section_ "demand-curve and markup formulas"
  check "no deadweight loss at the competitive price" (deadweightLoss 1.7 1 == 0)
  let ms := [1.1, 1.5, 2.0, 4.0]
  check "deadweight loss increases with the markup"
    (((ms.map (deadweightLoss 1.7)).zip (ms.tail.map (deadweightLoss 1.7))).all fun (a, b) =>
      0 < a && a < b)
  check "deadweight loss is continuous at ε = 1"
    (close (deadweightLoss 1 1.8) (deadweightLoss (1 + 1e-7) 1.8) 1e-6)
  check "Cournot: monopoly with ε = 2 doubles the price" (close (cournotMarkup 1 2) 1 1e-12)
  check "Cournot: markup capped when n ε ≤ 1" (close (cournotMarkup 1 0.5) 9 1e-12)
  -- a monopolist facing constant-elasticity demand takes (ε − 1)/(2ε − 1) of the realised surplus
  let ok := [1.3, 1.8, 3.0, 6.0].all fun ε =>
    let m := 1 + cournotMarkup 1 ε
    let rents := (m - 1) * aiUse ε m
    let realised := 1 / (ε - 1) - deadweightLoss ε m
    close (rents / realised) ((ε - 1) / (2 * ε - 1)) 1e-9
  check "monopoly share of the realised surplus = (ε − 1)/(2ε − 1)" ok
  -- linear demand with the same surplus at competitive prices: the area of the triangle above 1
  -- up to the choke price 1 + 2/(ε − 1) is 1/(ε − 1)
  check "linear demand: full use and no loss at the competitive price"
    (aiUseLinear 1.5 1 == 1 && deadweightLossLinear 1.5 1 == 0)
  check "linear demand: nothing sold and the whole surplus lost at the choke price"
    (aiUseLinear 1.5 5 == 0 && close (deadweightLossLinear 1.5 5) 2 1e-12 &&
     close (deadweightLossLinear 1.5 4.999999) 2 1e-5 && deadweightLossLinear 1.5 9 == 2)
  -- a monopolist facing linear demand prices at the midpoint 1 + 1/(ε − 1) and takes 2/3 of the
  -- realised surplus, 1/2 of the potential surplus
  let ok := [1.3, 1.8, 3.0, 6.0].all fun ε =>
    let m := 1 + 1 / (ε - 1)
    let rents := (m - 1) * aiUseLinear ε m
    let realised := 1 / (ε - 1) - deadweightLossLinear ε m
    close (rents / realised) (2 / 3) 1e-9 && close (rents * (ε - 1)) (1 / 2) 1e-9
  check "linear demand: monopoly share of the realised surplus = 2/3" ok
  let x : Path := { initial := 1, final := 0, halfLife := 5 }
  check "paths start at the initial value and halve the distance every half-life"
    (x.at 0 == 1 && close (x.at 5) 0.5 1e-12 && close (x.at 10) 0.25 1e-12)

def testValidation : TestM Unit := do
  section_ "value-chain scenario validation"
  let j ← loadScenarioJson (dir / "central.json")
  let bad := j.setObjVal! "valueChain" ((j.getObjValD "valueChain").setObjVal! "costShares"
    (Json.mkObj [("compute", toJson (0.5 : Float)), ("provider", toJson (0.5 : Float)),
      ("intermediary", toJson (0.5 : Float))]))
  check "cost shares must sum to 1"
    (match ValueChain.decodeScenario bad with | .error _ => true | .ok _ => false)
  let typo := j.setObjVal! "valueChian" (Json.mkObj [])
  check "unknown keys are rejected"
    (match ValueChain.decodeScenario typo with | .error _ => true | .ok _ => false)
  let demand (d : String) := j.setObjVal! "valueChain"
    ((j.getObjValD "valueChain").setObjVal! "demand" (toJson d))
  check "demand must be isoelastic or linear"
    ((match ValueChain.decodeScenario (demand "linear") with
      | .ok sc => sc.valueChain.linearDemand | .error _ => false) &&
     (match ValueChain.decodeScenario (demand "convex") with | .error _ => true | .ok _ => false))

def run : IO (Nat × Array String) := do
  let (vc, p) ← load "central"
  let (vcA, pA) ← load "automation-central"
  let (_, o) ← (do
      testFormulas
      testFiles
      testIdentities "central" vc p
      testIdentities "automation-monopoly-provider" (← load "automation-monopoly-provider").1 pA
      testIdentities "central-linear-demand" (← load "central-linear-demand").1 p
      testLimits vc p
      testMonotonicity vcA pA
      testValidation : TestM Unit).run (0, #[])
  return o

end Tests.ValueChain
