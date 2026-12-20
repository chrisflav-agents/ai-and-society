import Lean.Data.Json
import AiSociety.Scenario
import AiSociety.Data
import AiSociety.Optimize

/-!
# Calibration

A calibration is described by a JSON file (see `calibration/*.json` and `docs/calibration.md`):

* `base`: the scenario whose parameters are the starting point;
* `assigned`: parameters set directly from a statistic of the data (for example the job-finding
  hazard from CPS flows);
* `estimated`: parameters chosen by moment matching — they minimise
  `Σ_k ((m_k(θ) − d_k) / sd_k)²` over the box `[lower, upper]`, where `m_k` are statistics of the
  simulated path, `d_k` the same statistics of the data and `sd_k` the uncertainty of the target;
* `sensitivity`: parameters kept at literature values, each with a range; for each end of the
  range the estimated parameters are re-calibrated and the scenarios re-run;
* `compare`: simulated and observed series to set side by side (used by the back-tests).

Parameters are addressed by JSON paths into the scenario's `params` (`groups[1].taskShare`); one
calibrated quantity may set several paths as `offset + factor · θ` (for example
`laborForceShare` of both groups, or both groups' productivity growth).

Uncertainty of the estimated parameters uses the delta method: with `J = ∂m/∂θ` at the optimum
and `W = diag(1/sd²)`, `Var θ ≈ (J' W J)⁻¹`; for scenario outputs `o(θ)`,
`Var o ≈ g' (J' W J)⁻¹ g` with `g = ∂o/∂θ`.
-/

namespace AiSociety.Calibration

open Lean

/-! ## JSON paths -/

inductive PathSeg where
  | key (k : String)
  | idx (i : Nat)
  deriving Repr, Inhabited

/-- Parse `a.b[2].c` into segments. -/
def parsePath (s : String) : Except String (List PathSeg) := do
  let mut out : Array PathSeg := #[]
  for part in s.splitOn "." do
    match part.splitOn "[" with
    | [] => throw s!"bad path '{s}'"
    | k :: idxs =>
      if !k.isEmpty then out := out.push (.key k)
      for ix in idxs do
        match (ix.replace "]" "").toNat? with
        | some i => out := out.push (.idx i)
        | none => throw s!"bad index in path '{s}'"
  return out.toList

partial def getPath (j : Json) : List PathSeg → Except String Json
  | [] => pure j
  | .key k :: rest => do getPath (← j.getObjVal? k) rest
  | .idx i :: rest => do getPath (← j.getArrVal? i) rest

partial def setPath (j : Json) (path : List PathSeg) (v : Json) : Except String Json :=
  match path, j with
  | [], _ => pure v
  | .key k :: rest, .obj o => do
    let child ← match o.get? k with
      | some c => pure c
      | none => throw s!"no key '{k}'"
    pure (.obj (o.insert k (← setPath child rest v)))
  | .idx i :: rest, .arr a => do
    if h : i < a.size then pure (.arr (a.set i (← setPath a[i] rest v)))
    else throw s!"index {i} out of range"
  | _, _ => throw "path does not match the scenario"

def jsonFloat (x : Float) : Json :=
  match JsonNumber.fromFloat? x with
  | .inr n => .num n
  | .inl _ => .null

def getFloat (j : Json) (path : String) : Except String Float := do
  match ← getPath j (← parsePath path) with
  | .num n => pure n.toFloat
  | _ => throw s!"{path} is not a number"

/-! ## Statistics of series -/

/-- A series of `(year, value)` pairs, sorted by year. -/
abbrev Series := Array (Float × Float)

def Series.at? (s : Series) (y : Float) : Option Float :=
  (s.find? (·.1 == y)).map (·.2)

/-- Values over the years `[a, b]`. -/
def Series.window (s : Series) (a b : Float) : Array Float :=
  (s.filter fun (y, _) => a ≤ y && y ≤ b).map (·.2)

def Series.div (s t : Series) : Series :=
  s.filterMap fun (y, x) => (t.at? y).map fun d => (y, x / d)

def Series.scale (c : Float) (s : Series) : Series := s.map fun (y, x) => (y, c * x)

def meanOf (xs : Array Float) : Float :=
  if xs.isEmpty then 0.0 / 0.0 else xs.foldl (· + ·) 0 / xs.size.toFloat

/-- Logistic diffusion speed of one adoption series: the slope `k` of the OLS regression of
`ln(s/(1 − s))` on the year, with `s` the adoption share relative to the series' maximum,
using the years in which `s` lies in `[lo, hi]`; `none` with fewer than `minPoints` such years. -/
def logisticSlope (s : Series) (lo hi : Float) (minPoints : Nat) : Option Float := Id.run do
  let smax := s.foldl (fun m (_, x) => max m x) 0
  if smax ≤ 0 then return none
  let pts := s.filterMap fun (y, x) =>
    let r := x / smax
    if lo ≤ r && r ≤ hi && r < 1 then some (y, Float.log (r / (1 - r))) else none
  if pts.size < minPoints then return none
  let my := meanOf (pts.map (·.1))
  let ml := meanOf (pts.map (·.2))
  let sxy : Float := pts.foldl (fun a (y, l) => a + (y - my) * (l - ml)) 0
  let sxx : Float := pts.foldl (fun a (y, _) => a + (y - my) * (y - my)) 0
  if sxx ≤ 0 then return none
  return some (sxy / sxx)

/-- Empirical quantile (linear interpolation) of a sample. -/
def quantile (xs : Array Float) (q : Float) : Float :=
  let s := xs.qsort (· < ·)
  if s.isEmpty then 0.0 / 0.0 else
  let pos := q * (s.size - 1).toFloat
  let i := pos.floor.toUInt64.toNat
  let j := min (i + 1) (s.size - 1)
  let w := pos - i.toFloat
  s[i]! * (1 - w) + s[j]! * w

/-! ## Specifications -/

/-- Where a series comes from: a field of the simulated `YearRecord` (optionally one group's
entry) or a column of a data file (optionally filtered), optionally divided by another series
and scaled. -/
inductive Source where
  | model (field : String) (group : Option Nat)
  | data (file : String) (column : String) (filter : List (String × String))
  deriving Repr, Inhabited

structure SeriesSpec where
  source : Source
  divideBy : Option SeriesSpec := none
  scale : Float := 1
  deriving Repr, Inhabited

/-- A statistic of a series. -/
inductive Stat where
  /-- Value in one year. -/
  | value (year : Float)
  /-- Mean over the given years (missing years are skipped). -/
  | mean (years : Array Float)
  /-- `x(to) − x(from)`. -/
  | change (fromY toY : Float)
  /-- `ln(x(to)/x(from)) / (to − from)`, the average log growth rate. -/
  | growth (fromY toY : Float)
  /-- `x(to) / x(from)`. -/
  | ratio (fromY toY : Float)
  /-- Largest / smallest value over `[from, to]`. -/
  | max (fromY toY : Float)
  | min (fromY toY : Float)
  /-- A quantile across the groups in `groupColumn` of their logistic diffusion slopes. -/
  | diffusion (groupColumn : String) (startYear : Float) (q : Float)
  deriving Repr, Inhabited

/-- Arithmetic on named values: `["div", ["sub", "a", "b"], "c"]` in the spec files. -/
inductive Expr where
  | num (x : Float)
  | var (name : String)
  | bin (op : String) (a b : Expr)
  deriving Repr, Inhabited

/-- A target or input value: a literal, a statistic of a series times `multiply` (`window`
averages each point value over `year ± window`), or a formula in other values. -/
inductive ValueSpec where
  | literal (x : Float)
  | stat (series : SeriesSpec) (stat : Stat) (window : Float) (multiply : Float)
  | formula (expr : Expr) (inputs : Array (String × ValueSpec))
  deriving Inhabited

/-- One calibrated quantity and the scenario paths it sets: `path := offset + factor · θ`. -/
structure Target where
  path : String
  factor : Float := 1
  offset : Float := 0
  deriving Repr, Inhabited

structure Assigned where
  name : String
  symbol : String
  targets : Array Target
  value : ValueSpec
  note : String
  deriving Inhabited

structure Estimated where
  name : String
  symbol : String
  targets : Array Target
  lower : Float
  upper : Float
  note : String
  deriving Inhabited

structure Moment where
  name : String
  model : ValueSpec
  data : ValueSpec
  sd : Float
  note : String
  /-- If set, the model statistic is taken from a counterfactual run: the scenario with this
  object merged into its `params`, and a description of it. -/
  counterfactual : Option (Json × String) := none
  deriving Inhabited

structure SensParam where
  name : String
  symbol : String
  targets : Array Target
  low : ValueSpec
  high : ValueSpec
  note : String
  deriving Inhabited

structure Output where
  name : String
  value : ValueSpec
  deriving Inhabited

/-- How a compared pair of series is put on a common footing: `level` (as is), `difference`
(change since `baseYear`) or `logratio` (log change since `baseYear`). -/
structure Comparison where
  name : String
  model : SeriesSpec
  data : SeriesSpec
  transform : String
  baseYear : Float
  deriving Inhabited

structure Spec where
  name : String
  description : String
  /-- Directory of the spec file; relative paths are resolved against it. -/
  dir : System.FilePath
  base : String
  dataDir : String
  /-- Calibrated scenario to write (relative path), with its name and description. -/
  outputScenario : Option (String × String × String)
  /-- Years to simulate for evaluating the moments (default: the base scenario's). -/
  momentYears : Option Nat
  assigned : Array Assigned
  estimated : Array Estimated
  moments : Array Moment
  sensitivity : Array SensParam
  sensitivityScenarios : Array String
  outputs : Array Output
  compare : Array Comparison
  deriving Inhabited

/-! ## Decoding -/

def strD (j : Json) (k : String) (d : String := "") : String :=
  (j.getObjValAs? String k).toOption.getD d

def floatD (j : Json) (k : String) (d : Float) : Float :=
  match j.getObjVal? k with
  | .ok (.num n) => n.toFloat
  | _ => d

def arrD (j : Json) (k : String) : Array Json :=
  match j.getObjVal? k with
  | .ok (.arr a) => a
  | _ => #[]

def floatReq (j : Json) (k : String) : Except String Float :=
  match j.getObjVal? k with
  | .ok (.num n) => pure n.toFloat
  | _ => throw s!"missing number '{k}' in {j.compress}"

partial def decodeSeries (j : Json) : Except String SeriesSpec := do
  let source ← match j.getObjValAs? String "field", j.getObjValAs? String "file" with
    | .ok f, _ => pure (Source.model f (j.getObjValAs? Nat "group").toOption)
    | _, .ok file =>
      let filter := match j.getObjVal? "filter" with
        | .ok (.obj o) => o.toArray.toList.filterMap fun ⟨k, v⟩ =>
            (v.getStr?).toOption.map (k, ·)
        | _ => []
      pure (Source.data file (← j.getObjValAs? String "column") filter)
    | _, _ => throw s!"series needs 'field' or 'file': {j.compress}"
  let divideBy ← match j.getObjVal? "divideBy" with
    | .ok d => some <$> decodeSeries d
    | .error _ => pure none
  return { source, divideBy, scale := floatD j "scale" 1 }

def yearsOf (j : Json) : Except String (Array Float) := do
  match j.getObjVal? "years" with
  | .ok (.arr a) => a.mapM fun v => match v with
    | .num n => pure n.toFloat
    | _ => throw "years must be numbers"
  | _ =>
    let a ← floatReq j "from"
    let b ← floatReq j "to"
    pure ((List.range ((b - a).toUInt64.toNat + 1)).toArray.map (a + ·.toFloat))

def decodeStat (j : Json) : Except String Stat := do
  match strD j "stat" "value" with
  | "value" => pure (.value (← floatReq j "year"))
  | "mean" => pure (.mean (← yearsOf j))
  | "change" => pure (.change (← floatReq j "from") (← floatReq j "to"))
  | "growth" => pure (.growth (← floatReq j "from") (← floatReq j "to"))
  | "ratio" => pure (.ratio (← floatReq j "from") (← floatReq j "to"))
  | "max" => pure (.max (← floatReq j "from") (← floatReq j "to"))
  | "min" => pure (.min (← floatReq j "from") (← floatReq j "to"))
  | "diffusion" => pure (.diffusion (strD j "groupColumn" "technology")
      (floatD j "startYear" 0) (floatD j "quantile" 0.5))
  | s => throw s!"unknown stat '{s}'"

partial def decodeExpr (j : Json) : Except String Expr := do
  match j with
  | .num n => pure (.num n.toFloat)
  | .str v => pure (.var v)
  | .arr #[.str op, a, b] =>
    if ["add", "sub", "mul", "div"].contains op then pure (.bin op (← decodeExpr a) (← decodeExpr b))
    else throw s!"unknown operation '{op}' in formula"
  | _ => throw s!"bad formula {j.compress}: expected a number, a name or [op, a, b]"

partial def decodeValue (j : Json) : Except String ValueSpec := do
  match j with
  | .num n => pure (.literal n.toFloat)
  | _ =>
    match j.getObjVal? "value", j.getObjVal? "formula" with
    | .ok (.num n), _ => pure (.literal n.toFloat)
    | _, .ok f =>
      let inputs ← match j.getObjVal? "inputs" with
        | .ok (.obj o) => o.toArray.mapM fun ⟨k, v⟩ => do pure (k, ← decodeValue v)
        | _ => throw s!"formula without 'inputs': {j.compress}"
      pure (.formula (← decodeExpr f) inputs)
    | _, _ => pure (.stat (← decodeSeries j) (← decodeStat j) (floatD j "window" 0)
        (floatD j "multiply" 1))

def decodeTargets (j : Json) : Except String (Array Target) := do
  match j.getObjValAs? String "path" with
  | .ok p => pure #[{ path := p }]
  | .error _ => (arrD j "paths").mapM fun t => do
      pure { path := ← t.getObjValAs? String "path", factor := floatD t "factor" 1,
             offset := floatD t "offset" 0 }

def decodeSpec (path : System.FilePath) (j : Json) : Except String Spec := do
  let assigned ← (arrD j "assigned").mapM fun a => do
    pure { name := ← a.getObjValAs? String "name", symbol := strD a "symbol",
           targets := ← decodeTargets a, value := ← decodeValue (← a.getObjVal? "data"),
           note := strD a "note" : Assigned }
  let estimated ← (arrD j "estimated").mapM fun e => do
    pure { name := ← e.getObjValAs? String "name", symbol := strD e "symbol",
           targets := ← decodeTargets e, lower := ← floatReq e "lower",
           upper := ← floatReq e "upper", note := strD e "note" : Estimated }
  let moments ← (arrD j "moments").mapM fun m => do
    pure { name := ← m.getObjValAs? String "name", model := ← decodeValue (← m.getObjVal? "model"),
           data := ← decodeValue (← m.getObjVal? "data"), sd := ← floatReq m "sd",
           note := strD m "note",
           counterfactual := ← match m.getObjVal? "counterfactual" with
             | .ok c => do pure (some (← c.getObjVal? "params", strD c "description"))
             | .error _ => pure none : Moment }
  let sens := (j.getObjVal? "sensitivity").toOption.getD (.obj {})
  let sensitivity ← (arrD sens "parameters").mapM fun s => do
    pure { name := ← s.getObjValAs? String "name", symbol := strD s "symbol",
           targets := ← decodeTargets s, low := ← decodeValue (← s.getObjVal? "low"),
           high := ← decodeValue (← s.getObjVal? "high"), note := strD s "note" : SensParam }
  let outputs ← (arrD sens "outputs").mapM fun o => do
    pure { name := ← o.getObjValAs? String "name", value := ← decodeValue o : Output }
  let compare ← (arrD j "compare").mapM fun c => do
    pure { name := ← c.getObjValAs? String "name", model := ← decodeSeries (← c.getObjVal? "model"),
           data := ← decodeSeries (← c.getObjVal? "data"),
           transform := strD c "transform" "level", baseYear := floatD c "baseYear" 0 }
  let outputScenario := match j.getObjVal? "output" with
    | .ok o => (o.getObjValAs? String "scenario").toOption.map fun s =>
        (s, strD o "name", strD o "description")
    | .error _ => none
  return { name := ← j.getObjValAs? String "name", description := strD j "description",
           dir := path.parent.getD ".", base := ← j.getObjValAs? String "base",
           dataDir := strD j "dataDir" "../data", outputScenario,
           momentYears := (j.getObjValAs? Nat "momentYears").toOption,
           assigned, estimated, moments, sensitivity,
           sensitivityScenarios := (arrD sens "scenarios").filterMap (·.getStr?.toOption),
           outputs, compare }

/-- Read a calibration file, resolving `extends`: the parent is loaded first; the child's lists
(`assigned`, `estimated`, `moments`, `compare`) are appended to the parent's, its other keys
are merged into the parent's (objects key by key) or replace them. -/
partial def loadSpecJson (path : System.FilePath) (depth : Nat := 0) : IO Json := do
  if depth > 8 then throw <| IO.userError s!"{path}: 'extends' nested too deeply"
  let j ← match Json.parse (← IO.FS.readFile path) with
    | .ok j => pure j
    | .error e => throw <| IO.userError s!"{path}: {e}"
  match j.getObjValAs? String "extends", j with
  | .ok parent, .obj own =>
    -- paths inside the parent are relative to the parent's directory; both live in the same
    -- directory here
    let pj ← loadSpecJson (parentDir path / parent) (depth + 1)
    let .obj po := pj | throw <| IO.userError s!"{parent}: not an object"
    let merged := own.foldl (init := po) fun acc k v =>
      if k == "extends" then acc else
      match acc.get? k, v with
      | some (.arr a), .arr b =>
        if ["assigned", "estimated", "moments", "compare"].contains k then acc.insert k (.arr (a ++ b))
        else acc.insert k v
      | some (.obj a), .obj _ => acc.insert k (mergeJson (.obj a) v)
      | _, _ => acc.insert k v
    return .obj merged
  | _, _ => return j

def loadSpec (path : System.FilePath) : IO Spec := do
  let j ← loadSpecJson path
  match decodeSpec path j with
  | .ok s => pure s
  | .error e => throw <| IO.userError s!"{path}: {e}"

/-! ## Evaluating series and statistics -/

/-- Loaded data tables, by file name. -/
abbrev Tables := Array (String × Table)

def recordValue (r : YearRecord) (field : String) (group : Option Nat) : Except String Float := do
  let v ← (toJson r).getObjVal? field
  let v ← match group with
    | some g => v.getArrVal? g
    | none => pure v
  match v with
  | .num n => pure n.toFloat
  | _ => throw s!"record field {field} is not a number"

partial def evalSeries (tables : Tables) (records : Array YearRecord) (s : SeriesSpec) :
    Except String Series := do
  let base ← match s.source with
    | .model field group => records.mapM fun r => do pure (r.year, ← recordValue r field group)
    | .data file column filter => do
      let some (_, t) := tables.find? (·.1 == file) | throw s!"data file {file} not loaded"
      t.series column filter
  let base := Series.scale s.scale base
  match s.divideBy with
  | some d => pure (base.div (← evalSeries tables records d))
  | none => pure base

def pointValue (s : Series) (y window : Float) : Except String Float :=
  let xs := s.window (y - window) (y + window)
  if xs.isEmpty then throw s!"no observation for {y}" else pure (meanOf xs)

def evalStat (s : Series) (stat : Stat) (window : Float) : Except String Float := do
  match stat with
  | .value y => pointValue s y window
  | .mean ys =>
    let xs := ys.filterMap s.at?
    if xs.isEmpty then throw "no observations for mean" else pure (meanOf xs)
  | .change a b => pure ((← pointValue s b window) - (← pointValue s a window))
  | .growth a b => pure (Float.log ((← pointValue s b window) / (← pointValue s a window)) / (b - a))
  | .ratio a b => pure ((← pointValue s b window) / (← pointValue s a window))
  | .max a b =>
    let xs := s.window a b
    if xs.isEmpty then throw "no observations for max" else pure (xs.foldl Max.max (-1e300))
  | .min a b =>
    let xs := s.window a b
    if xs.isEmpty then throw "no observations for min" else pure (xs.foldl Min.min 1e300)
  | .diffusion _ _ _ => throw "diffusion statistic needs a grouped data series"

def diffusionSlopes (tables : Tables) (s : SeriesSpec) (groupColumn : String) (startYear : Float) :
    Except String (Array (String × Float)) := do
  let .data file column filter := s.source | throw "diffusion statistic needs data"
  let some (_, t) := tables.find? (·.1 == file) | throw s!"data file {file} not loaded"
  let groups ← t.distinct groupColumn
  let mut out := #[]
  for g in groups do
    let ser ← t.series column ((groupColumn, g) :: filter)
    if ser.isEmpty then continue
    -- technologies first observed below 20% adoption from `startYear` on
    let (y0, x0) := ser[0]!
    let smax := ser.foldl (fun m (_, x) => max m x) 0
    if y0 < startYear || x0 > 0.2 * smax then continue
    if let some k := logisticSlope ser 0.1 0.9 4 then out := out.push (g, k)
  return out

partial def evalExpr (env : Array (String × Float)) : Expr → Except String Float
  | .num x => pure x
  | .var v => match env.find? (·.1 == v) with
    | some (_, x) => pure x
    | none => throw s!"formula uses '{v}', which is not among its inputs"
  | .bin op a b => do
    let x ← evalExpr env a
    let y ← evalExpr env b
    match op with
    | "add" => pure (x + y)
    | "sub" => pure (x - y)
    | "mul" => pure (x * y)
    | _ => pure (x / y)

partial def evalValue (tables : Tables) (records : Array YearRecord) : ValueSpec → Except String Float
  | .literal x => pure x
  | .formula e inputs => do
    evalExpr (← inputs.mapM fun (k, v) => do pure (k, ← evalValue tables records v)) e
  | .stat s (.diffusion gc y0 q) _ mult => do
    let ks := (← diffusionSlopes tables s gc y0).map (·.2)
    pure (mult * s.scale * quantile ks q)
  | .stat s stat window mult => do
    pure (mult * (← evalStat (← evalSeries tables records s) stat window))

partial def addSeriesFiles (out : Array String) (s : SeriesSpec) : Array String :=
  let out := match s.source with
    | .data f _ _ => if out.contains f then out else out.push f
    | _ => out
  match s.divideBy with
  | some d => addSeriesFiles out d
  | none => out

partial def addValueFiles (out : Array String) : ValueSpec → Array String
  | .literal _ => out
  | .stat s _ _ _ => addSeriesFiles out s
  | .formula _ inputs => inputs.foldl (fun o (_, v) => addValueFiles o v) out

/-- Data files referenced by a spec. -/
def dataFiles (spec : Spec) : Array String := Id.run do
  let mut out : Array String := #[]
  for a in spec.assigned do out := addValueFiles out a.value
  for m in spec.moments do out := addValueFiles (addValueFiles out m.model) m.data
  for s in spec.sensitivity do out := addValueFiles (addValueFiles out s.low) s.high
  for c in spec.compare do out := addSeriesFiles (addSeriesFiles out c.model) c.data
  return out

def loadTables (spec : Spec) : IO Tables :=
  (dataFiles spec).mapM fun (f : String) => do
    let t ← loadTable (spec.dir / spec.dataDir / f)
    pure (f, t)

/-! ## Setting parameters and running the model -/

def applyTargets (j : Json) (targets : Array Target) (θ : Float) : Except String Json :=
  targets.foldlM (m := Except String) (init := j) fun (j : Json) (t : Target) => do
    setPath j (.key "params" :: (← parsePath t.path)) (jsonFloat (t.offset + t.factor * θ))

def applyAll (j : Json) (ts : Array (Array Target)) (θ : Vec) : Except String Json :=
  (Array.range ts.size).foldlM (m := Except String) (init := j) fun (j : Json) (i : Nat) =>
    applyTargets j ts[i]! θ[i]!

/-- Decode and validate a scenario JSON. -/
def scenarioOf (j : Json) : Except String Scenario := decodeScenario j

/-- Value of the first path of a calibrated quantity, inverted through `offset + factor · θ`. -/
def currentValue (j : Json) (targets : Array Target) : Except String Float := do
  let t := targets[0]!
  let v ← getFloat j ("params." ++ t.path)
  return (v - t.offset) / t.factor

def withYears (j : Json) (years : Option Nat) : Except String Json :=
  match years with
  | some y => setPath j [.key "params", .key "simulation", .key "years"] (toJson y)
  | none => pure j

def runJson (j : Json) : Except String (Scenario × Array YearRecord) := do
  let sc ← scenarioOf j
  pure (sc, (simulate sc.params).records)

/-- The scenario JSON `j` with `patch` merged into its `params`. -/
def patchParams (j : Json) (patch : Json) : Except String Json := do
  setPath j [.key "params"] (mergeJson (← j.getObjVal? "params") patch)

/-- Model moments for a scenario JSON. Moments with a counterfactual are evaluated on the run of
the patched scenario (one run per distinct patch). -/
def modelMoments (tables : Tables) (spec : Spec) (j : Json) : Except String Vec := do
  let j ← withYears j spec.momentYears
  let (_, recs) ← runJson j
  let mut runs : Array (String × Array YearRecord) := #[]
  for m in spec.moments do
    if let some (patch, _) := m.counterfactual then
      let key := patch.compress
      unless runs.any (·.1 == key) do
        let (_, r) ← runJson (← patchParams j patch)
        runs := runs.push (key, r)
  spec.moments.mapM fun m => do
    let rs := match m.counterfactual with
      | some (patch, _) => ((runs.find? (·.1 == patch.compress)).map (·.2)).getD recs
      | none => recs
    evalValue tables rs m.model

/-! ## Calibration -/

/-- Map an unconstrained coordinate to `(lower, upper)` and back. -/
def toBox (lo hi z : Float) : Float := lo + (hi - lo) / (1 + Float.exp (-z))
def fromBox (lo hi x : Float) : Float :=
  let r := fclamp 1e-6 (1 - 1e-6) ((x - lo) / (hi - lo))
  Float.log (r / (1 - r))

structure Fit where
  /-- Scenario JSON with the assigned values set (before estimation). -/
  assignedJson : Json
  assignedValues : Array Float
  /-- Scenario JSON with assigned and estimated values. -/
  json : Json
  estimates : Vec
  dataMoments : Vec
  modelMoments : Vec
  objective : Float
  evaluations : Nat
  converged : Bool
  /-- `(J' W J)⁻¹`, if the moments identify the parameters locally. -/
  covariance : Option Mat
  jacobian : Mat
  deriving Inhabited

def objectiveOf (spec : Spec) (data model : Vec) : Float :=
  (Array.range data.size).foldl (fun s k =>
    let e := (model[k]! - data[k]!) / spec.moments[k]!.sd
    s + e * e) 0

/-- Calibrate the estimated parameters of `spec`, starting from scenario JSON `j0` with the
assigned values already applied. -/
def estimate (tables : Tables) (spec : Spec) (j0 : Json) (data : Vec) : Except String Fit := do
  let ts := spec.estimated.map (·.targets)
  let lo := spec.estimated.map (·.lower)
  let hi := spec.estimated.map (·.upper)
  let n := spec.estimated.size
  let θof (z : Vec) : Vec := (Array.range n).map fun i => toBox lo[i]! hi[i]! z[i]!
  let momentsAt (θ : Vec) : Except String Vec := do modelMoments tables spec (← applyAll j0 ts θ)
  let f (z : Vec) : Float :=
    match momentsAt (θof z) with
    | .ok m => let v := objectiveOf spec data m; if v.isNaN || v.isInf then 1e300 else v
    | .error _ => 1e300
  let start ← (Array.range n).mapM fun i => do
    pure (fromBox lo[i]! hi[i]! (← currentValue j0 ts[i]!))
  let res := if n == 0 then { x := #[], value := f #[], evaluations := 1, converged := true }
    else minimize f start
  let θ := θof res.x
  let json ← applyAll j0 ts θ
  let mm ← momentsAt θ
  -- Jacobian in θ space and the delta-method covariance
  let g (t : Vec) : Vec := match momentsAt t with
    | .ok m => m
    | .error _ => Array.replicate spec.moments.size (0.0 / 0.0)
  let J := if n == 0 then #[] else jacobian g θ
  let w := spec.moments.map fun m => 1 / (m.sd * m.sd)
  let JtW : Mat := (Mat.transpose J).map fun row => (Array.range row.size).map fun k => row[k]! * w[k]!
  let cov := if n == 0 then none else Mat.inverse (Mat.mul JtW J)
  return { assignedJson := j0, assignedValues := #[], json, estimates := θ, dataMoments := data,
           modelMoments := mm, objective := res.value, evaluations := res.evaluations,
           converged := res.converged, covariance := cov, jacobian := J }

/-- Load the base scenario JSON (with `extends` resolved). -/
def baseJson (spec : Spec) : IO Json := loadScenarioJson (spec.dir / spec.base)

/-- Apply the assigned values to `j`. -/
def assign (tables : Tables) (spec : Spec) (j : Json) : Except String (Json × Array Float) := do
  let vals ← spec.assigned.mapM fun a => evalValue tables #[] a.value
  let j ← (Array.range vals.size).foldlM (init := j) fun j i =>
    applyTargets j spec.assigned[i]!.targets vals[i]!
  return (j, vals)

def calibrateFrom (tables : Tables) (spec : Spec) (j : Json) : Except String Fit := do
  let (j0, vals) ← assign tables spec j
  let data ← spec.moments.mapM fun m => evalValue tables #[] m.data
  let fit ← estimate tables spec j0 data
  return { fit with assignedValues := vals }

/-! ## Sensitivity and comparisons -/

/-- Resolve a scenario file like `loadScenarioJson`, except that the file `basePath` (wherever
it occurs in the `extends` chain) is replaced by the JSON `base`. -/
partial def resolveWith (path basePath : System.FilePath) (base : Json) (depth : Nat := 0) :
    IO Json := do
  if depth > 16 then throw <| IO.userError s!"{path}: 'extends' nested too deeply"
  if path == basePath then return base
  if (← path.pathExists) && (← IO.FS.realPath path) == basePath then return base
  let j ← match Json.parse (← IO.FS.readFile path) with
    | .ok j => pure j
    | .error e => throw <| IO.userError s!"{path}: invalid JSON: {e}"
  match j.getObjValAs? String "extends" with
  | .ok parent =>
    let pj ← resolveWith (parentDir path / parent) basePath base (depth + 1)
    let own := match j with
      | .obj o => Json.obj (o.erase "extends")
      | other => other
    return mergeJson pj own
  | .error _ => return j

/-- Outputs of the sensitivity scenarios when the calibrated scenario (written to
`outputScenario`) has the parameters `calibrated`: for each scenario, each output. -/
def scenarioOutputs (tables : Tables) (spec : Spec) (calibrated : Json) :
    IO (Array (Array Float)) := do
  let some (outPath, _, _) := spec.outputScenario | return #[]
  let outFile := spec.dir / outPath
  let basePath ← if ← outFile.pathExists then IO.FS.realPath outFile else pure outFile
  spec.sensitivityScenarios.mapM fun (path : String) => do
    let j ← resolveWith (spec.dir / path) basePath calibrated
    let res : Except String (Array Float) := do
      let (_, recs) ← runJson j
      spec.outputs.mapM fun (o : Output) => evalValue tables recs o.value
    match res with
    | .ok v => pure v
    | .error e => throw <| IO.userError s!"{path}: {e}"

/-- One row of the sensitivity table: a parameter at its low and high value, with the
estimated parameters re-calibrated, and the resulting scenario outputs. -/
structure SensRow where
  name : String
  symbol : String
  low : Float
  high : Float
  centralValue : Float
  estimatesLow : Vec
  estimatesHigh : Vec
  objectiveLow : Float
  objectiveHigh : Float
  outputsLow : Array (Array Float)
  outputsHigh : Array (Array Float)


/-! ## Formatting -/

/-- `x` rounded to `d` decimals, as text (`–` for NaN). -/
def fmt (x : Float) (d : Nat := 3) : String :=
  if x.isNaN || x.isInf then "–" else
  let p := (10 : Float) ^ d.toFloat
  let r := (x.abs * p).round
  let neg := x < 0 && r > 0
  let n := r.toUInt64.toNat
  let ip := n / (10 ^ d)
  let fp := n % (10 ^ d)
  let fs := toString fp
  let fs := "".pushn '0' (d - fs.length) ++ fs
  (if neg then "-" else "") ++ toString ip ++ (if d == 0 then "" else "." ++ fs)

/-- Number of decimals that show `x` with about four significant digits. -/
def digitsFor (x : Float) : Nat :=
  let a := x.abs
  if a == 0 || a.isNaN then 3
  else if a ≥ 100 then 1 else if a ≥ 10 then 2 else if a ≥ 1 then 3
  else if a ≥ 0.1 then 4 else if a ≥ 0.01 then 4 else 5

def fmtA (x : Float) : String := fmt x (digitsFor x)

def mdRow (cells : List String) : String := "| " ++ " | ".intercalate cells ++ " |"

/-! ## The calibration run -/

/-- Everything a calibration produces. -/
structure Result where
  spec : Spec
  fit : Fit
  /-- Provisional values of the assigned and estimated parameters (from the base scenario). -/
  provisionalAssigned : Array Float
  provisionalEstimated : Array Float
  /-- Outputs of the sensitivity scenarios at the calibrated values and their delta-method
  standard errors from the uncertainty of the estimated parameters. -/
  outputs : Array (Array Float)
  outputSe : Array (Array Float)
  /-- Outputs with the provisional parameters, for comparison. -/
  outputsProvisional : Array (Array Float)
  sensitivity : Array SensRow
  /-- Compared series: name, transform, and `(year, model, data)` rows. -/
  comparisons : Array (Comparison × Array (Float × Float × Float))
  /-- Diffusion slopes by technology, if a diffusion statistic is used. -/
  diffusion : Array (String × Float)

def seOf (fit : Fit) (i : Nat) : Float :=
  match fit.covariance with
  | some c => (max 0 c[i]![i]!).sqrt
  | none => 0.0 / 0.0

def transformSeries (c : Comparison) (s : Series) : Series :=
  match c.transform with
  | "difference" => match s.at? c.baseYear with
    | some b => s.map fun (y, x) => (y, x - b)
    | none => #[]
  | "logratio" => match s.at? c.baseYear with
    | some b => s.map fun (y, x) => (y, Float.log (x / b))
    | none => #[]
  | _ => s

def compareRows (tables : Tables) (recs : Array YearRecord) (c : Comparison) :
    Except String (Array (Float × Float × Float)) := do
  let m := transformSeries c (← evalSeries tables recs c.model)
  let d := transformSeries c (← evalSeries tables recs c.data)
  return m.map fun (y, x) => (y, x, (d.at? y).getD (0.0 / 0.0))

def runCalibration (spec : Spec) (log : String → IO Unit := fun _ => pure ()) : IO Result := do
  let tables ← loadTables spec
  let base ← baseJson spec
  let ex {α} (e : Except String α) : IO α := match e with
    | .ok a => pure a
    | .error err => throw <| IO.userError s!"{spec.name}: {err}"
  let provA ← ex (spec.assigned.mapM fun a => currentValue base a.targets)
  let provE ← ex (spec.estimated.mapM fun e => currentValue base e.targets)
  log s!"{spec.name}: calibrating {spec.estimated.size} parameters to {spec.moments.size} moments"
  let fit ← ex (calibrateFrom tables spec base)
  log s!"  objective {fmtA fit.objective} after {fit.evaluations} evaluations"
  -- outputs at the calibrated values and their delta-method uncertainty
  let outs ← scenarioOutputs tables spec fit.json
  let outsProv ← scenarioOutputs tables spec base
  let ts := spec.estimated.map (·.targets)
  let mut grads : Array (Array (Array Float)) := #[]  -- [param][scenario][output]
  if !spec.outputs.isEmpty && fit.covariance.isSome then
    for i in [0:spec.estimated.size] do
      let h := 1e-3 * max 0.01 fit.estimates[i]!.abs
      let up ← scenarioOutputs tables spec (← ex (applyAll fit.json ts (fit.estimates.set! i (fit.estimates[i]! + h))))
      let dn ← scenarioOutputs tables spec (← ex (applyAll fit.json ts (fit.estimates.set! i (fit.estimates[i]! - h))))
      grads := grads.push ((Array.range up.size).map fun s =>
        (Array.range up[s]!.size).map fun o => (up[s]![o]! - dn[s]![o]!) / (2 * h))
  let outSe := (Array.range outs.size).map fun s => (Array.range outs[s]!.size).map fun o =>
    match fit.covariance with
    | some c =>
      if grads.isEmpty then 0.0 / 0.0 else
      let g := grads.map (·[s]![o]!)
      (max 0 (Vec.dot g (Mat.mulVec c g))).sqrt
    | none => 0.0 / 0.0
  -- one-at-a-time sensitivity with re-calibration
  let mut rows := #[]
  for sp in spec.sensitivity do
    let lo ← ex (evalValue tables #[] sp.low)
    let hi ← ex (evalValue tables #[] sp.high)
    let mid ← ex (currentValue fit.json sp.targets)
    log s!"  sensitivity: {sp.name} ∈ [{fmtA lo}, {fmtA hi}]"
    let fitAt (v : Float) : IO Fit := do
      let j ← ex (applyTargets fit.assignedJson sp.targets v)
      ex (estimate tables spec j fit.dataMoments)
    let fl ← fitAt lo
    let fh ← fitAt hi
    let outLow ← scenarioOutputs tables spec fl.json
    let outHigh ← scenarioOutputs tables spec fh.json
    let row : SensRow :=
      { name := sp.name, symbol := sp.symbol, low := lo, high := hi, centralValue := mid,
        estimatesLow := fl.estimates, estimatesHigh := fh.estimates,
        objectiveLow := fl.objective, objectiveHigh := fh.objective,
        outputsLow := outLow, outputsHigh := outHigh }
    rows := rows.push row
  -- comparisons along the calibrated path
  let (_, recs) ← ex (runJson fit.json)
  let comparisons ← ex (spec.compare.mapM fun c => do pure (c, ← compareRows tables recs c))
  let mut diffusion := #[]
  for a in spec.assigned do
    if let .stat s (.diffusion gc y0 _) _ _ := a.value then
      diffusion := ← ex (diffusionSlopes tables s gc y0)
  return { spec, fit, provisionalAssigned := provA, provisionalEstimated := provE,
           outputs := outs, outputSe := outSe, outputsProvisional := outsProv,
           sensitivity := rows, comparisons, diffusion }

/-- The calibrated scenario as a scenario file. -/
def scenarioJson (r : Result) : Json :=
  let (_, name, desc) := r.spec.outputScenario.getD ("", r.spec.name, r.spec.description)
  match r.fit.json with
  | .obj o => .obj ((o.insert "name" (toJson name)).insert "description" (toJson desc))
  | j => j

/-- Long-format CSV of the comparisons: `series,year,model,data`. -/
def comparisonCsv (r : Result) : String := Id.run do
  let mut out := "series,year,model,data\n"
  for (c, rows) in r.comparisons do
    for (y, m, d) in rows do
      out := out ++ s!"{c.name},{fmt y 0},{fmt m 6},{if d.isNaN then "" else fmt d 6}\n"
  return out

/-- Mean and root-mean-square of `model − data` over the years where both exist. -/
def fitStats (rows : Array (Float × Float × Float)) : Float × Float × Nat :=
  let ds := rows.filterMap fun (_, m, d) => if d.isNaN || m.isNaN then none else some (m - d)
  if ds.isEmpty then (0.0 / 0.0, 0.0 / 0.0, 0) else
  (meanOf ds, (meanOf (ds.map fun d => d * d)).sqrt, ds.size)

/-- Infix form of a formula; `prec` is the precedence of the context (0 top, 1 additive,
2 multiplicative, 3 right operand of `/`). -/
partial def exprText (prec : Nat := 0) : Expr → String
  | .num x => fmtA x
  | .var v => v
  | .bin op a b =>
    let (p, sym) := match op with
      | "add" => (1, " + ") | "sub" => (1, " − ") | "mul" => (2, " · ") | _ => (2, " / ")
    let rp := if op == "sub" then 2 else if op == "div" then 3 else p
    let t := exprText p a ++ sym ++ exprText rp b
    if p < prec then "(" ++ t ++ ")" else t

partial def valueSource : ValueSpec → String
  | .literal x => s!"literature value {fmtA x}"
  | .formula e inputs =>
    let parts := inputs.toList.map fun (k, v) => s!"{k} = {valueSource v}"
    s!"`{exprText 0 e}` with " ++ "; ".intercalate parts
  | .stat s st w mult =>
    let src := match s.source with
      | .data f c filt =>
        let fs := filt.map (fun (k, v) => s!"{k}={v}")
        s!"`{f}`: `{c}`" ++ (if fs.isEmpty then "" else s!" ({", ".intercalate fs})")
      | .model f g => s!"model `{f}`" ++ (match g with | some i => s!"[{i}]" | none => "")
    let src := match s.divideBy with
      | some d => match d.source with
        | .data f c _ => src ++ s!" / `{f}`: `{c}`"
        | .model f g => src ++ s!" / model `{f}`" ++ (match g with | some i => s!"[{i}]" | none => "")
      | none => src
    let src := if s.scale != 1 then s!"{fmtA s.scale} × " ++ src else src
    let src := if mult != 1 then s!"{fmtA mult} × " ++ src else src
    let win := if w > 0 then s!", ±{fmt w 0}-year average" else ""
    let st := match st with
      | .value y => s!"value in {fmt y 0}{win}"
      | .mean ys =>
        let a := ys.foldl min 1e9
        let b := ys.foldl max (-1e9)
        if ys.size.toFloat == b - a + 1 then s!"mean {fmt a 0}–{fmt b 0}"
        else
          let yl := ", ".intercalate (ys.toList.map (fmt · 0))
          s!"mean of {yl}"
      | .change a b => s!"change {fmt a 0}–{fmt b 0}{win}"
      | .growth a b => s!"log growth rate {fmt a 0}–{fmt b 0}{win}"
      | .ratio a b => s!"ratio {fmt b 0}/{fmt a 0}{win}"
      | .max a b => s!"maximum {fmt a 0}–{fmt b 0}"
      | .min a b => s!"minimum {fmt a 0}–{fmt b 0}"
      | .diffusion _ y0 q => s!"quantile {fmt q 2} of logistic diffusion slopes (technologies from {fmt y0 0})"
    s!"{src}, {st}"

/-- Markdown report of a calibration run. -/
def report (r : Result) : String := Id.run do
  let spec := r.spec
  let fit := r.fit
  let mut L : Array String := #[]
  L := L.push s!"# Calibration `{spec.name}`"
  L := L.push ""
  L := L.push "*Generated by `lake exe ai-society calibrate`; do not edit by hand. The method and the discussion are in [`docs/calibration.md`](../calibration.md).*"
  L := L.push ""
  L := L.push spec.description
  L := L.push ""
  if !spec.assigned.isEmpty then
    L := L.push "## Parameters set from data"
    L := L.push ""
    L := L.push (mdRow ["Parameter", "Symbol", "Value", "Provisional", "Source"])
    L := L.push (mdRow ["---", "---", "---:", "---:", "---"])
    for i in [0:spec.assigned.size] do
      let a := spec.assigned[i]!
      L := L.push (mdRow [a.name, a.symbol, fmtA fit.assignedValues[i]!, fmtA r.provisionalAssigned[i]!,
        valueSource a.value ++ (if a.note.isEmpty then "" else s!". {a.note}")])
    L := L.push ""
  if !spec.estimated.isEmpty then
    L := L.push "## Estimated parameters"
    L := L.push ""
    L := L.push s!"Moment matching: {spec.estimated.size} parameters, {spec.moments.size} moments; weighted sum of squared deviations {fmtA fit.objective} after {fit.evaluations} model runs{if fit.converged then "" else " (not converged)"}. Standard errors by the delta method from the target uncertainties; the 90% interval is ±1.645 standard errors, cut at the search bounds."
    L := L.push ""
    L := L.push (mdRow ["Parameter", "Symbol", "Estimate", "Std. error", "90% interval", "Provisional", "Bounds", "Note"])
    L := L.push (mdRow ["---", "---", "---:", "---:", "---", "---:", "---", "---"])
    for i in [0:spec.estimated.size] do
      let e := spec.estimated[i]!
      let v := fit.estimates[i]!
      let se := seOf fit i
      let lo := max e.lower (v - 1.645 * se)
      let hi := min e.upper (v + 1.645 * se)
      L := L.push (mdRow [e.name, e.symbol, fmtA v, fmtA se, s!"{fmtA lo} – {fmtA hi}",
        fmtA r.provisionalEstimated[i]!, s!"[{fmtA e.lower}, {fmtA e.upper}]", e.note])
    if fit.covariance.isNone then
      L := L.push ""
      L := L.push "**The moments do not identify the parameters locally** (`J'WJ` is singular); no standard errors."
    L := L.push ""
    L := L.push "## Targeted moments"
    L := L.push ""
    L := L.push (mdRow ["Moment", "Data", "Model", "Target s.d.", "(model − data)/s.d.", "Data source", "Note"])
    L := L.push (mdRow ["---", "---:", "---:", "---:", "---:", "---", "---"])
    for k in [0:spec.moments.size] do
      let m := spec.moments[k]!
      let d := fit.dataMoments[k]!
      let x := fit.modelMoments[k]!
      let note := match m.counterfactual with
        | some (patch, desc) =>
          s!"model run: {if desc.isEmpty then "counterfactual" else desc} (`params` ← `{patch.compress}`)" ++
            (if m.note.isEmpty then "" else s!"; {m.note}")
        | none => m.note
      L := L.push (mdRow [m.name, fmtA d, fmtA x, fmtA m.sd, fmt ((x - d) / m.sd) 2,
        valueSource m.data, note])
    L := L.push ""
  if !r.diffusion.isEmpty then
    L := L.push "## Diffusion speeds of past technologies"
    L := L.push ""
    L := L.push "Slope `k` of `ln(s/(1 − s))` on time for each technology, where `s` is adoption relative to the technology's highest observed adoption, over the years with `s` between 0.1 and 0.9. A technology that becomes available at once and is then adopted at hazard `κ` takes `ln 9/κ` years from 10% to 90%, a logistic one `ln 81/k`; equal times give `κ = k/2`."
    L := L.push ""
    L := L.push (mdRow ["Technology", "k (per year)", "10–90% time (years)"])
    L := L.push (mdRow ["---", "---:", "---:"])
    for (t, k) in r.diffusion.qsort (fun a b => a.2 > b.2) do
      L := L.push (mdRow [t, fmt k 3, fmt (Float.log 81 / k) 0])
    let ks := r.diffusion.map (·.2)
    L := L.push ""
    L := L.push s!"{r.diffusion.size} technologies; quartiles of `k`: {fmt (quantile ks 0.25) 3}, {fmt (quantile ks 0.5) 3}, {fmt (quantile ks 0.75) 3}."
    L := L.push ""
  if !r.outputs.isEmpty then
    L := L.push "## Scenario outputs"
    L := L.push ""
    L := L.push "Calibrated values with the delta-method standard error that comes from the estimated parameters only (it ignores the uncertainty of the parameters set from data or the literature, which the sensitivity table covers), next to the values of the base scenario before calibration."
    L := L.push ""
    L := L.push (mdRow (["Scenario"] ++ spec.outputs.toList.map (·.name)))
    L := L.push (mdRow (["---"] ++ spec.outputs.toList.map fun _ => "---:"))
    for s in [0:spec.sensitivityScenarios.size] do
      let nm := (spec.sensitivityScenarios[s]!.splitOn "/").getLast!.replace ".json" ""
      L := L.push (mdRow ([s!"{nm}"] ++ (List.range spec.outputs.size).map fun o =>
        s!"{fmtA r.outputs[s]![o]!} ± {fmtA r.outputSe[s]![o]!}"))
      L := L.push (mdRow ([s!"{nm} (base scenario, before calibration)"] ++ (List.range spec.outputs.size).map fun o =>
        fmtA r.outputsProvisional[s]![o]!))
    L := L.push ""
  if !r.sensitivity.isEmpty && !r.outputs.isEmpty then
    L := L.push "## Sensitivity"
    L := L.push ""
    L := L.push ("Each row moves one parameter to the low and the high end of its range, re-calibrates the estimated parameters to the same moments, and re-runs the scenarios. Entries are `low / high` outputs; the fit column gives the objective after re-calibration (calibrated: " ++ fmtA fit.objective ++ ").")
    L := L.push ""
    for s in [0:spec.sensitivityScenarios.size] do
      let nm := (spec.sensitivityScenarios[s]!.splitOn "/").getLast!.replace ".json" ""
      let cal := ", ".intercalate ((List.range spec.outputs.size).map fun o =>
        s!"{spec.outputs[o]!.name} {fmtA r.outputs[s]![o]!}")
      L := L.push s!"**{nm}** — calibrated: {cal}"
      L := L.push ""
      L := L.push (mdRow (["Parameter", "Range"] ++ spec.outputs.toList.map (·.name) ++ ["Fit"]))
      L := L.push (mdRow (["---", "---"] ++ spec.outputs.toList.map (fun _ => "---") ++ ["---"]))
      for row in r.sensitivity do
        L := L.push (mdRow ([s!"{row.name} {row.symbol}", s!"{fmtA row.low} – {fmtA row.high} ({fmtA row.centralValue})"] ++
          (List.range spec.outputs.size).map (fun o =>
            s!"{fmtA row.outputsLow[s]![o]!} / {fmtA row.outputsHigh[s]![o]!}") ++
          [s!"{fmtA row.objectiveLow} / {fmtA row.objectiveHigh}"]))
      L := L.push ""
    L := L.push "Re-calibrated estimates at the ends of each range:"
    L := L.push ""
    L := L.push (mdRow (["Parameter", "End"] ++ spec.estimated.toList.map fun e => s!"{e.symbol}"))
    L := L.push (mdRow (["---", "---"] ++ spec.estimated.toList.map fun _ => "---:"))
    for row in r.sensitivity do
      L := L.push (mdRow ([row.name, s!"low {fmtA row.low}"] ++ row.estimatesLow.toList.map fmtA))
      L := L.push (mdRow ([row.name, s!"high {fmtA row.high}"] ++ row.estimatesHigh.toList.map fmtA))
    L := L.push ""
  if !r.comparisons.isEmpty then
    L := L.push "## Simulated and observed paths"
    L := L.push ""
    L := L.push "Not targeted unless listed among the moments above. `difference`: change since the base year; `logratio`: log change since the base year. Mean error and RMSE over the years with data."
    L := L.push ""
    let years : Array Float := #[1980, 1985, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2024]
    let present := years.filter fun y => r.comparisons.any fun (_, rows) => rows.any (·.1 == y)
    L := L.push (mdRow (["Series", "Transform"] ++ present.toList.map (fmt · 0) ++ ["Mean error", "RMSE"]))
    L := L.push (mdRow (["---", "---"] ++ present.toList.map (fun _ => "---:") ++ ["---:", "---:"]))
    for (c, rows) in r.comparisons do
      let (me, rmse, _) := fitStats rows
      let cell (y : Float) := match rows.find? (·.1 == y) with
        | some (_, m, d) => s!"{fmt m 3} ({if d.isNaN then "–" else fmt d 3})"
        | none => ""
      L := L.push (mdRow ([c.name, c.transform ++ (if c.transform == "level" then "" else s!" from {fmt c.baseYear 0}")] ++
        present.toList.map cell ++ [fmt me 3, fmt rmse 3]))
    L := L.push ""
    L := L.push "Cells: model (data)."
    L := L.push ""
  return "\n".intercalate L.toList ++ "\n"

end AiSociety.Calibration
