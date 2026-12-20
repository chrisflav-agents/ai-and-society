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

/-- The provisional (uncalibrated) scenarios. The structural tests use them, so that they test
the model's equations independently of the calibration. -/
def provisionalDir : System.FilePath := "scenarios/provisional"

def scenarioFiles : IO (Array System.FilePath) := do
  let mut out := #[]
  for dir in [scenarioDir, provisionalDir, scenarioDir / "backtest"] do
    let entries ← dir.readDir
    let files := entries.filter fun e =>
      e.fileName.endsWith ".json" && e.fileName != "schema.json"
    out := out ++ files.map (·.path)
  return out.qsort (·.toString < ·.toString)

def load (name : String) : IO Params := do
  return (← loadScenario (provisionalDir / s!"{name}.json")).params

/-- A calibrated scenario (`scenarios/<name>.json`). -/
def loadCal (name : String) : IO Params := do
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

/-- No automation, no new tasks, no AI augmentation, a common productivity trend and no
reallocation across groups (which otherwise moves workers as long as wages differ): the economy
converges to a balanced growth path. -/
def noAutomation (p : Params) : Params :=
  let p := withGroups p fun g =>
    { g with initialAutomation := 0, maxAutomation := 0, newTaskRate := 0, aiAugmentation := 0,
             productivityGrowth := 0.01 }
  { p with simulation := { p.simulation with years := 300 },
           labourMarket := { p.labourMarket with reallocationRate := 0 } }

def testBalancedGrowth (label : String) (p0 : Params) : TestM Unit := do
  section_ s!"limiting case: no automation ⇒ balanced growth ({label})"
  let p := noAutomation p0
  let y0 := p.simulation.startYear.toFloat
  let run := simulate p
  let r250 := recordAt run (y0 + 250)
  let r300 := recordAt run (y0 + 300)
  let g := Float.log (r300.gdpPerAdult / r250.gdpPerAdult) / 50
  let gExpected := 0.01 + p.production.tfpGrowth / (1 - p.production.capitalElasticity)
  check "GDP per adult grows at g_A + g_Z/(1 − β)" (close g gExpected 1e-4)
    s!"g = {g}, expected {gExpected}"
  check "labour share constant" ((r300.laborShare - r250.laborShare).abs < 1e-5)
    s!"{r250.laborShare} → {r300.laborShare}"
  check "unemployment constant" ((r300.unemploymentRate - r250.unemploymentRate).abs < 1e-5)
    s!"{r250.unemploymentRate} → {r300.unemploymentRate}"
  check "interest rate constant" ((r300.interestRate - r250.interestRate).abs < 1e-5)
    s!"{r250.interestRate} → {r300.interestRate}"
  check "no structural unemployment" (r300.structuralUnemploymentRate == 0)
  check "no AI capital income" (r300.aiCapitalShare == 0)
  let wageGrowth := (Array.range p.groups.size).all fun i =>
    close (Float.log (r300.wageByGroup[i]! / r250.wageByGroup[i]!) / 50) gExpected 1e-4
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
  let sc ← loadScenario (provisionalDir / "baseline.json")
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


/-! ## Nested task aggregate, demography, calibration tools and data -/

def testNesting : TestM Unit := do
  section_ "nested task aggregate (P2)"
  let p ← load "baseline"
  let x := exogenous p 0
  let (cal, s) := initialState p
  let _ := cal
  let employed := s.groups.map (·.employed)
  let automated := #[0.3, 0.1]
  -- with σ_L = σ the nested aggregate is the single CES over all tasks
  let pr := produce p x s.capital s.aiCapital employed automated
  let sC := automated[0]! * p.groups[0]!.taskShare + automated[1]! * p.groups[1]!.taskShare
  let flat := taskAggregate p.production.taskElasticity
    (#[{ share := sC, input := s.aiCapital : Factor }] ++ (Array.range 2).map fun i =>
      { share := (1 - automated[i]!) * p.groups[i]!.taskShare,
        input := x.hours * x.laborProductivity[i]! * employed[i]! })
  check "σ_L = σ: nested aggregate equals the single CES" (close pr.taskAggregate flat 1e-12)
    s!"{pr.taskAggregate} vs {flat}"
  -- Euler's theorem with σ_L ≠ σ
  for σL in [0.5, 1.0, 1.4, 2.9] do
    let q := { p with production := { p.production with skillElasticity := σL } }
    let pr := produce q x s.capital s.aiCapital employed automated
    let paid := pr.mpk * s.capital + pr.mpc * s.aiCapital +
      (Array.range 2).foldl (fun a i => a + pr.mpl[i]! * employed[i]!) 0
    check s!"factor payments exhaust output (σ_L = {σL})" (close paid pr.output 1e-12)
  -- a higher σ_L makes relative wages less sensitive to relative supply
  let premium (σL : Float) (shift : Float) : Float :=
    let q := { p with production := { p.production with skillElasticity := σL } }
    let e := #[employed[0]! * (1 - shift), employed[1]! * (1 + shift)]
    let pr := produce q x s.capital s.aiCapital e automated
    pr.mpl[1]! / pr.mpl[0]!
  let fallLow := premium 0.7 0 / premium 0.7 0.3
  let fallHigh := premium 2.0 0 / premium 2.0 0.3
  check "more college supply lowers the premium less when σ_L is higher"
    (fallLow > fallHigh && fallHigh > 1) s!"{fallLow} vs {fallHigh}"

def testDemography : TestM Unit := do
  section_ "retirement and entrant mix"
  let p ← load "baseline"
  let q := { p with population := { p.population with retirementRate := 0.025 },
                    groups := #[{ p.groups[0]! with entrantShare := 0.3 },
                                { p.groups[1]! with entrantShare := 0.7 }],
                    labourMarket := { p.labourMarket with reallocationRate := 0 },
                    simulation := { p.simulation with years := 150 } }
  let run := simulate q
  let mut worst := 0.0
  for k in [0:run.states.size] do
    let s := run.states[k]!
    let N := (exogenous q s.time).population
    worst := max worst ((laborForce s - (1 - q.population.ownerShare) * N).abs / N)
  check "labour force = (1 − owner share) · population with retirement" (worst < 1e-12)
    s!"max relative error {worst}"
  let share := (last run).laborForceShareByGroup[1]!
  check "without reallocation the group mix converges to the entrant mix" ((share - 0.7).abs < 0.01)
    s!"non-routine share {share}"

def testCalibrationTools : TestM Unit := do
  section_ "calibration tools"
  -- Nelder–Mead on the Rosenbrock function
  let rosen (v : Vec) : Float :=
    let a : Float := v[0]!
    let b : Float := v[1]!
    (1 - a) * (1 - a) + 100 * (b - a * a) * (b - a * a)
  let r := minimize rosen #[-1.2, 1]
  check "Nelder–Mead finds the Rosenbrock minimum" (close r.x[0]! 1 1e-5 && close r.x[1]! 1 1e-5)
    s!"{r.x}"
  -- matrix inverse
  let m : Mat := #[#[4, 1, 0], #[1, 3, 1], #[0, 1, 2]]
  match Mat.inverse m with
  | some inv =>
    let id := Mat.mul m inv
    let err := (Array.range 3).foldl (fun e i => (Array.range 3).foldl (fun e j =>
      max e (id[i]![j]! - if i == j then 1 else 0).abs) e) 0
    check "Gauss–Jordan inverse" (err < 1e-14) s!"{err}"
  | none => check "Gauss–Jordan inverse" false "singular"
  check "singular matrix detected" (Mat.inverse #[#[1, 2], #[2, 4]]).isNone
  -- logistic diffusion slope of an exact logistic
  let ser : Calibration.Series := (Array.range 140).map fun (t : Nat) =>
    (1950 + t.toFloat, 0.8 / (1 + Float.exp (-0.15 * (t.toFloat - 30))))
  match Calibration.logisticSlope ser 0.1 0.9 4 with
  | some k => check "logistic slope recovered" (close k 0.15 1e-6) s!"{k}"
  | none => check "logistic slope recovered" false
  -- JSON paths
  let j := Json.mkObj [("params", Json.mkObj [("groups", Json.arr #[Json.mkObj [("a", 1)],
    Json.mkObj [("a", 2)]])])]
  let ok := match Calibration.setPath j (.key "params" :: (Calibration.parsePath "groups[1].a").toOption.getD [])
      (Calibration.jsonFloat 5) with
    | .ok j' => (Calibration.getFloat j' "params.groups[1].a").toOption == some 5 &&
                (Calibration.getFloat j' "params.groups[0].a").toOption == some 1
    | .error _ => false
  check "JSON path set/get" ok

/-- Every processed data file has its metadata and a well-formed, plausible table. -/
def testData : TestM Unit := do
  section_ "data files"
  let dir : System.FilePath := "data"
  let entries ← dir.readDir
  let files := (entries.filter (·.fileName.endsWith ".csv")).qsort (·.fileName < ·.fileName)
  check "processed data files present" (files.size ≥ 10) s!"{files.size}"
  for e in files do
    let text ← IO.FS.readFile e.path
    let lines := text.splitOn "\n"
    for key in ["# title:", "# source:", "# licence:", "# raw:"] do
      check s!"{e.fileName}: has '{key}'" (lines.any (·.startsWith key))
    check s!"{e.fileName}: retrieval date recorded" (lines.any fun l =>
      l.startsWith "# raw:" && (l.splitOn "retrieved 20").length > 1)
    let t ← loadTable e.path
    check s!"{e.fileName}: has a year column" (t.columns.contains "year")
  -- plausible ranges of the series used by the calibration
  let rng (file column : String) (filter : List (String × String)) (lo hi : Float) : TestM Unit := do
    let t ← loadTable (dir / file)
    match t.series column filter with
    | .ok s =>
      let bad := s.filter fun (_, x) => x < lo || x > hi
      check s!"{file}: {column} {filter} within [{lo}, {hi}]" (bad.isEmpty && !s.isEmpty)
        s!"{bad.size} of {s.size} outside"
      let years := s.map (·.1)
      check s!"{file}: {column} {filter} has one value per year"
        ((Array.range (years.size - 1)).all fun i => years[i]! < years[i + 1]!)
    | .error err => check s!"{file}: {column}" false err
  for c in ["USA", "DEU", "FRA", "GBR", "JPN"] do
    rng "pwt-11.csv" "labsh" [("country", c)] 0.4 0.8
    rng "pwt-11.csv" "delta" [("country", c)] 0.01 0.08
  rng "pwt-11.csv" "capital_output_current" [("country", "USA")] 2 5
  rng "us-labour-market.csv" "unemployment_rate" [] 0.02 0.12
  rng "us-labour-market.csv" "job_finding_hazard" [] 1.5 15
  rng "us-labour-market.csv" "separation_hazard" [] 0.1 0.8
  rng "us-labour-market.csv" "unemployment_rate_college" [] 0.01 0.06
  rng "us-labour-market.csv" "unemployment_rate_noncollege" [] 0.02 0.12
  rng "us-earnings-by-education.csv" "college_premium_mean" [] 1.5 2.5
  rng "us-earnings-by-education.csv" "college_share_of_earners" [] 0.1 0.5
  rng "us-ict-capital.csv" "ict_stock_to_gdp" [] 0.01 0.2
  rng "us-ict-capital.csv" "ict_depreciation_rate" [] 0.1 0.4
  rng "us-national-accounts.csv" "investment_share" [] 0.03 0.35  -- 1932–33: 4–6%
  rng "uk-industrial-revolution.csv" "wage_share_clark" [] 0.4 0.9
  rng "technology-diffusion-us.csv" "adoption_share" [("technology", "Internet")] 0 1
  rng "ilo-labour-income-share.csv" "labour_income_share" [("country", "DEU")] 0.4 0.8
  rng "eurostat-unemployment.csv" "unemployment_rate" [("geo", "EU27_2020")] 0.03 0.15
  rng "oecd-unemployment.csv" "unemployment_rate" [("country", "USA")] 0.02 0.12
  -- the worker-flow hazards are consistent with the unemployment rate: the flow steady state
  -- s/(s + f) tracks the measured rate (1990–2019 mean within half a point)
  let t ← loadTable (dir / "us-labour-market.csv")
  match t.series "unemployment_rate", t.series "job_finding_hazard", t.series "separation_hazard" with
  | .ok u, .ok f, .ok x =>
    let ys := (Array.range 30).map (1990 + ·.toFloat)
    let gap := ys.filterMap fun y => do
      let uu ← (u.find? (·.1 == y)).map (·.2)
      let ff ← (f.find? (·.1 == y)).map (·.2)
      let xx ← (x.find? (·.1 == y)).map (·.2)
      pure (xx / (xx + ff) - uu)
    let m := gap.foldl (· + ·) 0 / gap.size.toFloat
    check "flow steady state matches the unemployment rate (1990–2019)" (gap.size == 30 && m.abs < 0.005)
      s!"mean gap {m}"
  | _, _, _ => check "us-labour-market.csv columns" false

/-- Re-running the 2025 calibration from the data reproduces the committed baseline, and the
committed back-test scenarios reproduce their targeted moments. -/
def testCalibrationReproducible : TestM Unit := do
  section_ "calibration reproducibility"
  let spec ← Calibration.loadSpec "calibration/us-2025.json"
  let tables ← Calibration.loadTables spec
  let base ← Calibration.baseJson spec
  match Calibration.calibrateFrom tables spec base with
  | .error e => check "us-2025 calibrates" false e
  | .ok fit =>
    check "us-2025: the optimiser converged" fit.converged
    let committed ← loadScenarioJson "scenarios/baseline.json"
    let mut worst := 0.0
    for tgts in spec.assigned.map (·.targets) ++ spec.estimated.map (·.targets) do
      for t in tgts do
        let a := (Calibration.getFloat fit.json ("params." ++ t.path)).toOption.getD (0.0 / 0.0)
        let b := (Calibration.getFloat committed ("params." ++ t.path)).toOption.getD (0.0 / 0.0)
        worst := max worst ((a - b).abs / max 1e-3 b.abs)
    check "us-2025: re-calibration reproduces scenarios/baseline.json" (worst < 1e-6)
      s!"max relative difference {worst}"
    check "us-2025: the moments identify the parameters" fit.covariance.isSome
  -- the non-ICT depreciation rate is total depreciation net of ICT over the non-ICT stock
  let res : Except String Bool := do
    let a := spec.assigned.find? (·.symbol == "δ_K")
    let some a := a | throw "no δ_K"
    let .formula _ inputs := a.value | throw "δ_K is not a formula"
    let v (k : String) : Except String Float := do
      let some (_, x) := inputs.find? (·.1 == k) | throw s!"no input {k}"
      Calibration.evalValue tables #[] x
    let δK ← Calibration.evalValue tables #[] a.value
    let (δ, Ω, δC, c) := (← v "δ", ← v "Ω", ← v "δ_C", ← v "c")
    pure (close (δK * (Ω - c) + δC * c) (δ * Ω) 1e-12 && δK < δ)
  check "us-2025: δ_K · (Ω − ICT/Y) + δ_C · ICT/Y = δ · Ω, below the all-asset rate"
    (res.toOption.getD false) (toString (repr res.toOption))
  -- the growth moment is taken from the run without new AI
  let committed ← loadScenarioJson "scenarios/baseline.json"
  let res : Except String (Float × Float) := do
    let k := (spec.moments.findIdx? (·.name == "growth of output per adult")).getD 0
    let mm ← Calibration.modelMoments tables spec committed
    let (_, recs) ← Calibration.runJson (← Calibration.withYears committed spec.momentYears)
    pure (mm[k]!, ← Calibration.evalValue tables recs spec.moments[k]!.model)
  match res with
  | .ok (cf, withAi) =>
    check "us-2025: growth moment uses the no-new-AI counterfactual (lower than with AI)"
      (spec.moments.any (·.counterfactual.isSome) && cf < withAi) s!"{cf} vs {withAi}"
  | .error e => check "us-2025: counterfactual moments evaluate" false e
  for (specPath, scen) in [("calibration/us-1980-backtest.json", "scenarios/backtest/computerisation.json"),
      ("calibration/us-1980-backtest-sbtc.json", "scenarios/backtest/computerisation-sbtc.json")] do
    let spec ← Calibration.loadSpec specPath
    let tables ← Calibration.loadTables spec
    let j ← loadScenarioJson scen
    let res : Except String Float := do
      let data ← spec.moments.mapM fun m => Calibration.evalValue tables #[] m.data
      let model ← Calibration.modelMoments tables spec j
      pure (Calibration.objectiveOf spec data model)
    match res with
    | .ok obj =>
      -- the objective of the committed scenario is what the calibration report states (up to the
      -- rounding of the scenario's parameters and of the reported number)
      let report ← IO.FS.readFile s!"docs/calibration/{spec.name}.md"
      let marker := "weighted sum of squared deviations "
      let reported := match (report.splitOn marker)[1]? with
        | some rest => ((rest.splitOn " ")[0]!).toList.filter (fun c => c.isDigit || c == '.')
            |> String.ofList |> parseNumber
        | none => none
      match reported with
      | some r =>
        check s!"{scen}: reproduces the objective of its report" (finite obj && (obj - r).abs ≤ 0.01 * r + 1e-3)
          s!"objective {obj}, reported {r}"
      | none => check s!"{scen}: report states the objective" false
    | .error e => check s!"{scen}: evaluates" false e

/-- Run a website request, or fail with the error. -/
def webRun (request : Json) : IO Json :=
  match Web.handle request with
  | .ok r => pure r
  | .error e => throw <| IO.userError s!"web request failed: {e}"

def webRequest (layers : List Json) (vc : Option Json := none) : Json :=
  Json.mkObj ([("scenario", Json.arr layers.toArray)] ++
    (vc.map fun v => [("valueChain", Json.arr #[v])]).getD [])

def runJson (sc : Scenario) : Json := toJson (results sc (simulate sc.params))

/-- The website's entry point (AiSociety/Web.lean): layering, value chain and errors. -/
def testWeb : TestM Unit := do
  section_ "website entry point"
  let resolved ← loadScenarioJson (scenarioDir / "fast-ai.json")
  let direct := runJson (← loadScenario (scenarioDir / "fast-ai.json"))
  let r ← webRun (webRequest [resolved])
  check "web: a resolved preset runs exactly as its file"
    ((r.getObjValD "economy").compress == direct.compress)
  -- fast-ai + {aiTax 0.3} equals fast-ai-ai-tax-ubi with the UBI set back to zero
  let tax := Json.mkObj [("params", Json.mkObj [("policy", Json.mkObj [("aiTax", toJson (0.3 : Float))])])]
  let r ← webRun (webRequest [resolved, tax])
  let noUbi := Json.mkObj [("params", Json.mkObj [("policy", Json.mkObj [("ubiShare", toJson (0 : Float))])])]
  let base ← loadScenarioJson (scenarioDir / "fast-ai-ai-tax-ubi.json")
  match decodeScenario (mergeJson base noUbi) with
  | .ok sc =>
    let same := ((r.getObjValD "economy").getObjValD "records").compress ==
      ((runJson sc).getObjValD "records").compress
    check "web: a patch layer changes the scenario like an extending file" same
  | .error e => check "web: patched scenario decodes" false e
  let vc ← loadScenarioJson "scenarios/value-chain/central.json"
  let r ← webRun (webRequest [resolved] (some vc))
  let (vsc, eco) ← ValueChain.loadScenario "scenarios/value-chain/central.json"
  let want := toJson (ValueChain.results vsc eco (ValueChain.simulate eco.params vsc.valueChain))
  check "web: value chain matches `ai-society value-chain`"
    ((r.getObjValD "valueChain").compress == want.compress)
  let bad := Json.mkObj [("params", Json.mkObj
    [("labourMarket", Json.mkObj [("bargainingPower", toJson (1.5 : Float))])])]
  check "web: invalid parameters are an error" (Web.handle (webRequest [resolved, bad])).toBool.not
  check "web: unresolved 'extends' is an error"
    (Web.handle (webRequest [Json.mkObj [("extends", "baseline.json")]])).toBool.not
  let isError (s : String) : Bool := s.startsWith "{\"error\""
  check "web: malformed requests are errors"
    (isError (Web.handleString "not json") && isError (Web.handleString "{}") &&
     isError (Web.handleString "{\"scenario\": []}"))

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
      testAccounting "calibrated baseline" (← loadCal "baseline")
      let fastCal ← loadCal "fast-ai"
      testAccounting "calibrated fast-AI with all policies"
        { fastCal with policy := { fastCal.policy with aiTax := 0.3, ubiShare := 0.1,
                                                       retrainingBoost := 3, hoursReduction := 0.1 } }
      testAccounting "computerisation back-test" (← loadScenario "scenarios/backtest/computerisation.json").params
      testBalancedGrowth "provisional" (← load "baseline")
      testBalancedGrowth "calibrated" (← loadCal "baseline")
      testFullAutomation
      testMonotonicity
      testAiTaxWedge
      testReproducibility
      testSpeed
      testNesting
      testDemography
      testCalibrationTools
      testData
      testCalibrationReproducible
      testWeb : TestM Unit).run {}
  let (vcPassed, vcFailures) ← Tests.ValueChain.run
  let o := { o with passed := o.passed + vcPassed, failures := o.failures ++ vcFailures }
  for f in o.failures do IO.eprintln s!"FAIL {f}"
  IO.println s!"{o.passed} passed, {o.failures.size} failed"
  return if o.failures.isEmpty then 0 else 1
