import AiSociety
import Tests.ValueChain

/-!
# Test suite (`lake test`)

Accounting identities and bounds along simulated paths, limiting cases (balanced growth without
automation, vanishing labour share under full automation), monotonicity of the policy and
technology levers, reproducibility, and speed. Run from the repository root.
-/

open AiSociety Lean

/-! ## A minimal check runner -/

structure Outcome where
  passed : Nat := 0
  failures : Array String := #[]

abbrev TestM := StateT Outcome IO

def check (name : String) (ok : Bool) (detail : String := "") : TestM Unit :=
  modify fun o =>
    if ok then { o with passed := o.passed + 1 }
    else { o with failures := o.failures.push (if detail.isEmpty then name else s!"{name}: {detail}") }

def close (a b tol : Float) : Bool := (a - b).abs ≤ tol * max 1 (max a.abs b.abs)

def finite (x : Float) : Bool := !x.isNaN && !x.isInf

def section_ (title : String) : TestM Unit := IO.println s!"· {title}"

/-! ## Helpers -/

def scenarioDir : System.FilePath := "scenarios"

def scenarioFiles : IO (Array System.FilePath) := do
  let entries ← scenarioDir.readDir
  let files := entries.filter fun e =>
    e.fileName.endsWith ".json" && e.fileName != "schema.json"
  return (files.map (·.path)).qsort (·.toString < ·.toString)

def load (name : String) : IO Params := do
  return (← loadScenario (scenarioDir / s!"{name}.json")).params

def last (run : Run) : YearRecord := run.records.back!

def recordAt (run : Run) (year : Float) : YearRecord :=
  (run.records.find? (·.year == year)).getD run.records.back!

def withGroups (p : Params) (f : Group → Group) : Params :=
  { p with groups := p.groups.map f }

/-- Labour force (employed + job-ready + mismatched) of a state. -/
def laborForce (s : State) : Float :=
  s.groups.foldl (fun a g => a + g.employed + g.unemployed + g.mismatched) 0

/-! ## Tests -/

def testScenarioFiles : TestM Unit := do
  section_ "scenario files load, validate and run"
  for path in ← scenarioFiles do
    let sc ← loadScenario path
    let run := simulate sc.params
    check s!"{path}: one record per year" (run.records.size == sc.params.simulation.years + 1)
    let allFinite := run.records.all fun r =>
      [r.gdpPerAdult, r.consumptionPerAdult, r.unemploymentRate, r.laborShare, r.gini,
       r.interestRate, r.meanWage].all finite && r.wageByGroup.all finite
    check s!"{path}: all outputs finite" allFinite
    check s!"{path}: name matches file" (s!"{sc.name}.json" == path.fileName.getD "")

def testAccounting (name : String) (p : Params) : TestM Unit := do
  section_ s!"accounting identities along the {name} path"
  let run := simulate p
  let mut worstShares := 0.0
  let mut worstResource := 0.0
  let mut worstBudget := 0.0
  let mut worstLabor := 0.0
  let mut worstRealloc := 0.0
  let mut worstHouseholds := 0.0
  for k in [0:run.periods.size] do
    let per := run.periods[k]!
    let acc := per.accounts
    let shares := acc.laborShare + acc.capitalShare + acc.aiShare + acc.rentShare
    worstShares := max worstShares (shares - 1).abs
    let uses := acc.consumption + acc.saving + acc.govConsumption + acc.vacancyCost + acc.retraining
    worstResource := max worstResource ((acc.output - uses) / acc.output).abs
    let outlays := acc.govConsumption + acc.benefits + acc.ubi + acc.retraining + acc.lumpSum
    worstBudget := max worstBudget ((acc.taxRevenue - outlays) / acc.output).abs
    let s := run.states[k]!
    let expected := (1 - p.population.ownerShare) * per.exo.population
    worstLabor := max worstLabor ((laborForce s - expected) / expected).abs
    let inflow := per.reallocIn.foldl (· + ·) 0
    let outflow := per.reallocOut.foldl (· + ·) 0
    worstRealloc := max worstRealloc (inflow - outflow).abs
    let householdTotal := per.incomes.foldl (fun a (pop, y) => a + pop * y) 0
    worstHouseholds := max worstHouseholds
      ((householdTotal - (acc.disposable - acc.depreciation)) / acc.output).abs
  check "income shares sum to 1" (worstShares < 1e-12) s!"max error {worstShares}"
  check "resource constraint" (worstResource < 1e-12) s!"max relative error {worstResource}"
  check "government budget balances" (worstBudget < 1e-12) s!"max relative error {worstBudget}"
  check "labour force = (1 − owner share) · population" (worstLabor < 1e-12)
    s!"max relative error {worstLabor}"
  check "household incomes add up to net disposable income" (worstHouseholds < 1e-12)
    s!"max relative error {worstHouseholds}"
  check "reallocation is zero-sum" (worstRealloc < 1e-15) s!"max error {worstRealloc}"
  -- bounds
  let boundsOk := run.states.all fun s => s.groups.all fun g =>
    0 ≤ g.automated && g.automated ≤ g.feasible + 1e-15 && g.feasible ≤ 1 &&
    g.employed > 0 && g.unemployed ≥ 0 && g.mismatched ≥ 0
  check "0 ≤ automated ≤ feasible ≤ 1, stocks non-negative" boundsOk
  let ratesOk := run.records.all fun r =>
    0 ≤ r.unemploymentRate && r.unemploymentRate < 1 && 0 ≤ r.gini && r.gini < 1 &&
    r.laborShare > 0 && r.laborShare < 1
  check "rates within (0, 1)" ratesOk
  let wagesOk := run.periods.all fun per =>
    (Array.range per.wages.size).all fun i =>
      per.wages[i]! > 0 && per.wages[i]! ≤ per.prod.mpl[i]! && per.tightness[i]! ≥ 0
  check "0 < wage ≤ marginal product, tightness ≥ 0" wagesOk

def testCalibration : TestM Unit := do
  section_ "initial state is the calibrated labour-market steady state"
  let p ← load "baseline"
  let run := simulate p
  let per := run.periods[0]!
  for i in [0:p.groups.size] do
    let g := p.groups[i]!
    check s!"{g.name}: initial tightness 1" (close per.tightness[i]! 1 1e-9) s!"θ = {per.tightness[i]!}"
    let s := run.states[0]!.groups[i]!
    let u := s.unemployed / (s.employed + s.unemployed)
    check s!"{g.name}: initial unemployment s/(s+f₀)"
      (close u (g.separationRate / (g.separationRate + p.labourMarket.jobFindingRate)) 1e-12)
  check "initial GDP per adult is the unit" (close (run.records[0]!).gdpPerAdult 1 1e-12)

/-- No automation, no new tasks, no AI augmentation, a common productivity trend: the economy
converges to a balanced growth path. -/
def noAutomation (p : Params) : Params :=
  let p := withGroups p fun g =>
    { g with initialAutomation := 0, maxAutomation := 0, newTaskRate := 0, aiAugmentation := 0,
             productivityGrowth := 0.01 }
  { p with simulation := { p.simulation with years := 200 } }

def testBalancedGrowth : TestM Unit := do
  section_ "limiting case: no automation ⇒ balanced growth"
  let p := noAutomation (← load "baseline")
  let run := simulate p
  let r150 := recordAt run 2175
  let r200 := recordAt run 2225
  let g := Float.log (r200.gdpPerAdult / r150.gdpPerAdult) / 50
  let gExpected := 0.01 + p.production.tfpGrowth / (1 - p.production.capitalElasticity)
  check "GDP per adult grows at g_A + g_Z/(1 − β)" (close g gExpected 1e-4)
    s!"g = {g}, expected {gExpected}"
  check "labour share constant" ((r200.laborShare - r150.laborShare).abs < 1e-5)
    s!"{r150.laborShare} → {r200.laborShare}"
  check "unemployment constant" ((r200.unemploymentRate - r150.unemploymentRate).abs < 1e-5)
    s!"{r150.unemploymentRate} → {r200.unemploymentRate}"
  check "interest rate constant" ((r200.interestRate - r150.interestRate).abs < 1e-5)
  check "no structural unemployment" (r200.structuralUnemploymentRate == 0)
  check "no AI capital income" (r200.aiCapitalShare == 0)
  let wageGrowth := (Array.range p.groups.size).all fun i =>
    close (Float.log (r200.wageByGroup[i]! / r150.wageByGroup[i]!) / 50) gExpected 1e-4
  check "wages grow with GDP per adult" wageGrowth

def testFullAutomation : TestM Unit := do
  section_ "limiting case: full automation without new tasks ⇒ labour share → 0"
  let p ← load "full-automation"
  let run := simulate p
  let r := last run
  check "labour share near zero at the end" (r.laborShare < 1e-3) s!"{r.laborShare}"
  let tail := run.records.extract (run.records.size - 20) run.records.size
  let decreasing := (Array.range (tail.size - 1)).all fun i =>
    tail[i + 1]!.laborShare ≤ tail[i]!.laborShare
  check "labour share decreasing over the last 20 years" decreasing
  check "automation complete" (r.automation.all (· > 0.999))

def peak (run : Run) : Float := run.records.foldl (fun m r => max m r.unemploymentRate) 0

def testMonotonicity : TestM Unit := do
  section_ "monotonicity of technology and policy levers"
  let base ← load "baseline"
  let fast ← load "fast-ai"
  let b := simulate base
  -- new tasks raise the labour share and lower automation
  let nt := simulate (withGroups base fun g => { g with newTaskRate := g.newTaskRate + 0.01 })
  check "more new tasks ⇒ higher final labour share" ((last nt).laborShare > (last b).laborShare)
  check "more new tasks ⇒ less automation"
    ((Array.range base.groups.size).all fun i => (last nt).automation[i]! < (last b).automation[i]!)
  -- earlier AI capability raises automation by 2040
  let early := simulate { base with capability := { base.capability with midpointYear := 2032 } }
  check "earlier capability ⇒ more automation by 2040"
    ((recordAt early 2040).automation[0]! > (recordAt b 2040).automation[0]!)
  -- faster adoption raises automation
  let quick := simulate { base with adoption := { base.adoption with speed := 0.4 } }
  check "faster adoption ⇒ more automation by 2040"
    ((recordAt quick 2040).automation[0]! > (recordAt b 2040).automation[0]!)
  -- policies, applied to the fast-AI scenario
  let f := simulate fast
  let taxed := simulate { fast with policy := { fast.policy with aiTax := 0.3 } }
  check "AI tax ⇒ less AI capital" ((last taxed).aiCapitalValuePerAdult < (last f).aiCapitalValuePerAdult)
  let ubi := simulate { fast with policy := { fast.policy with ubiShare := 0.1 } }
  check "UBI ⇒ lower Gini" ((last ubi).gini < (last f).gini)
  let retrain := simulate { fast with policy := { fast.policy with retrainingBoost := 3 } }
  check "retraining ⇒ lower peak unemployment" (peak retrain < peak f)
    s!"{peak retrain} vs {peak f}"
  let shorter := simulate { fast with policy := { fast.policy with hoursReduction := 0.1 } }
  check "shorter hours ⇒ lower GDP per adult" ((last shorter).gdpPerAdult < (last f).gdpPerAdult)
  check "shorter hours ⇒ higher hourly wage"
    ((last shorter).wageByGroup[0]! / (last shorter).hours > (last f).wageByGroup[0]! / (last f).hours)
  -- faster displacement raises transitional unemployment
  let harsh := simulate { fast with labourMarket := { fast.labourMarket with displacementIntensity := 1 } }
  check "more displacement ⇒ higher peak unemployment" (peak harsh > peak f)

/-- After-tax net income (D1) of a single asset with gross rental income `rent` and economic
depreciation `dep`, taxed as in A3 with the tax rates of `acc`. -/
def assetNetIncome (acc : Spec.Accounts Float) (isAi : Bool) (rent dep : Float) : Float :=
  let one : Spec.Accounts Float :=
    { output := rent, wageBill := 0, rentK := if isAi then 0 else rent,
      rentC := if isAi then rent else 0, vacancyCost := 0,
      capitalDepreciation := if isAi then 0 else dep, aiDepreciation := if isAi then dep else 0,
      laborTax := acc.laborTax, capitalTax := acc.capitalTax, aiTax := acc.aiTax,
      govConsumption := 0, benefits := 0, ubi := 0, retraining := 0, savingRate := 0 }
  one.netCapitalIncome

def testAiTaxWedge : TestM Unit := do
  section_ "AI tax: the K1 split equalises the after-tax returns that D1 pays"
  let fast ← load "fast-ai"
  for τC in [0.0, 0.3, 0.6] do
    let p := { fast with policy := { fast.policy with aiTax := τC } }
    let run := simulate p
    let mut worst := 0.0
    for k in [0:run.periods.size] do
      if k % 20 != 0 then continue
      let per := run.periods[k]!
      let s := run.states[k]!
      let x := per.exo
      let employed := s.groups.map (·.employed)
      let automated := s.groups.map (·.automated)
      let (K, C) := splitWealth p x (s.capital + x.aiPrice * s.aiCapital) employed automated
      if C ≤ 0 then continue
      let pr := produce p x K C employed automated
      -- one unit of wealth in each asset
      let netK := assetNetIncome per.accounts false pr.mpk p.capital.depreciation
      let netC := assetNetIncome per.accounts true (pr.mpc / x.aiPrice)
        (p.aiCapital.depreciation + p.aiCapital.priceDecline)
      worst := max worst (netK - netC).abs
    check s!"equal after-tax net returns at the K1 split (τ_C = {τC})" (worst < 1e-9)
      s!"max gap {worst}"

def testReproducibility : TestM Unit := do
  section_ "reproducibility"
  let sc ← loadScenario (scenarioDir / "baseline.json")
  let a := (toJson (results sc (simulate sc.params))).compress
  let b := (toJson (results sc (simulate sc.params))).compress
  check "identical results for identical inputs" (a == b)
  let rt := match decodeScenario (toJson sc) with
    | .ok sc' => ((toJson sc').compress == (toJson sc).compress, "")
    | .error e => (false, e)
  check "resolved scenario round-trips through JSON" rt.1 rt.2
  let res := results sc (simulate sc.params)
  let rt := match fromJson? (α := Results) (toJson res) with
    | .ok res' => ((toJson res').compress == (toJson res).compress, "")
    | .error e => (false, e)
  check "results round-trip through JSON" rt.1 rt.2
  let csv := toCsv res
  let lines := (csv.splitOn "\n").filter (· ≠ "")
  check "CSV has a header and one row per year" (lines.length == res.records.size + 1)

def testSpeed : TestM Unit := do
  section_ "speed"
  let p ← load "fast-ai"
  let t0 ← IO.monoMsNow
  let run := simulate p
  -- force evaluation
  let r := last run
  let t1 ← IO.monoMsNow
  check "a 50-year run takes well under a second" (t1 - t0 < 500 && finite r.gdpPerAdult)
    s!"{t1 - t0} ms"

def testEquations : TestM Unit := do
  section_ "building blocks"
  -- Euler's theorem for the task aggregate
  for σ in [0.5, 0.7, 1.0, 1.5] do
    let fs : Array Factor := #[⟨0.2, 3.0⟩, ⟨0.5, 1.2⟩, ⟨0.3, 0.7⟩]
    let X := taskAggregate σ fs
    let euler := fs.foldl (fun a f => a + f.input * taskMarginal σ X f) 0
    check s!"Euler's theorem for the task aggregate (σ = {σ})" (close euler X 1e-12)
    let X2 := taskAggregate σ (fs.map fun f => { f with input := 2 * f.input })
    check s!"task aggregate homogeneous of degree 1 (σ = {σ})" (close X2 (2 * X) 1e-12)
  -- equal inputs per task give X = Σ x_i
  check "X = total input when inputs are proportional to shares"
    (close (taskAggregate 0.7 #[⟨0.25, 1⟩, ⟨0.75, 3⟩]) 4 1e-12)
  -- Gini
  check "Gini of equal incomes is 0" (gini #[(1, 2), (3, 2)] == 0)
  check "Gini of (0, 1) with equal weights is 1/2" (close (gini #[(1, 0), (1, 1)]) 0.5 1e-15)
  check "Gini is scale invariant"
    (close (gini #[(1, 1), (2, 3), (0.5, 7)]) (gini #[(1, 10), (2, 30), (0.5, 70)]) 1e-12)
  -- matching flows: steady state is exact
  let (h, s) := matchingFlows 0.3 4 (1 - 0.3 / 4.3) (0.3 / 4.3) 0.25
  check "matching flows balance at u = s/(s+f)" (close h s 1e-12)
  -- JSON merge
  let base := Json.mkObj [("a", 1), ("b", Json.mkObj [("c", 2), ("d", 3)]),
    ("g", Json.arr #[Json.mkObj [("x", 1), ("y", 2)], Json.mkObj [("x", 3), ("y", 4)]])]
  let over := Json.mkObj [("b", Json.mkObj [("d", 5)]),
    ("g", Json.arr #[Json.mkObj [("y", 20)], Json.mkObj [("x", 30)]])]
  let merged := mergeJson base over
  let expected := Json.mkObj [("a", 1), ("b", Json.mkObj [("c", 2), ("d", 5)]),
    ("g", Json.arr #[Json.mkObj [("x", 1), ("y", 20)], Json.mkObj [("x", 30), ("y", 4)]])]
  check "extends: deep merge of objects and of arrays of objects"
    (merged.compress == expected.compress) merged.compress
  -- validation
  let typo := Json.mkObj [("schemaVersion", 1), ("name", "t"), ("description", ""),
    ("params", (toJson (← load "baseline")).setObjVal! "capitl" (Json.mkObj []))]
  check "unknown keys are rejected"
    (match decodeScenario typo with | .error e => (e.splitOn "params.capitl").length > 1 | .ok _ => false)
  let p ← load "baseline"
  let bad := withGroups p fun g => { g with taskShare := 0.9 }
  check "validation rejects task shares not summing to 1" (!bad.validate.isEmpty)

def main : IO UInt32 := do
  let fast ← load "fast-ai"
  let (_, o) ← (do
      testEquations
      testScenarioFiles
      testCalibration
      testAccounting "baseline" (← load "baseline")
      testAccounting "fast-AI with all policies"
        { fast with policy := { fast.policy with aiTax := 0.3, ubiShare := 0.1,
                                                 retrainingBoost := 3, hoursReduction := 0.1 } }
      testAccounting "full-automation" (← load "full-automation")
      testBalancedGrowth
      testFullAutomation
      testMonotonicity
      testAiTaxWedge
      testReproducibility
      testSpeed : TestM Unit).run {}
  let (vcPassed, vcFailures) ← Tests.ValueChain.run
  let o := { o with passed := o.passed + vcPassed, failures := o.failures ++ vcFailures }
  for f in o.failures do IO.eprintln s!"FAIL {f}"
  IO.println s!"{o.passed} passed, {o.failures.size} failed"
  return if o.failures.isEmpty then 0 else 1
