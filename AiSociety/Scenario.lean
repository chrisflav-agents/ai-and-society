import Lean.Data.Json
import AiSociety.Model

/-!
# Scenario files and results

A scenario file is a JSON object `{schemaVersion, name, description, params}`. It may name a
base file with `"extends": "<path relative to this file>"`; the base is loaded first and the
scenario's own fields are merged into it (objects key by key, arrays of objects element by
element when the lengths agree, everything else replaced).
-/

namespace AiSociety

open Lean

/-- Deep merge of `override` into `base`. -/
partial def mergeJson (base override : Json) : Json :=
  match base, override with
  | .obj b, .obj o =>
    .obj <| o.foldl (init := b) fun acc k v =>
      match acc.get? k with
      | some bv => acc.insert k (mergeJson bv v)
      | none => acc.insert k v
  | .arr b, .arr o =>
    if b.size == o.size && o.all (fun | .obj _ => true | _ => false) then
      .arr <| (Array.range b.size).map fun i => mergeJson b[i]! o[i]!
    else .arr o
  | _, o => o

/-- Parent directory of a path (`.` if none). -/
def parentDir (path : System.FilePath) : System.FilePath :=
  path.parent.getD "."

/-- Read a scenario file, resolving `extends` chains (depth-limited). -/
partial def loadScenarioJson (path : System.FilePath) (depth : Nat := 0) : IO Json := do
  if depth > 16 then throw <| IO.userError s!"{path}: 'extends' nested too deeply"
  let txt ← IO.FS.readFile path
  let j ← match Json.parse txt with
    | .ok j => pure j
    | .error e => throw <| IO.userError s!"{path}: invalid JSON: {e}"
  match j.getObjValAs? String "extends" with
  | .ok base =>
    let baseJson ← loadScenarioJson (parentDir path / base) (depth + 1)
    let own := match j with
      | .obj o => Json.obj (o.erase "extends")
      | other => other
    return mergeJson baseJson own
  | .error _ => return j

/-- Paths of all object keys in `j` that do not occur in `ref` (e.g. misspelt parameters). -/
partial def unknownKeys (j ref : Json) (path : String := "") : List String :=
  match j, ref with
  | .obj o, .obj r => o.foldl (init := []) fun acc k v =>
      let p := if path.isEmpty then k else s!"{path}.{k}"
      match r.get? k with
      | some rv => acc ++ unknownKeys v rv p
      | none => acc ++ [p]
  | .arr a, .arr r =>
      (List.range (min a.size r.size)).flatMap fun i => unknownKeys a[i]! r[i]! s!"{path}[{i}]"
  | _, _ => []

/-- Decode and validate a (merged) scenario. -/
def decodeScenario (j : Json) : Except String Scenario := do
  let sc ← fromJson? (α := Scenario) j
  match unknownKeys j (toJson sc) with
  | [] => pure ()
  | ks => throw ("unknown keys: " ++ ", ".intercalate ks)
  if sc.schemaVersion != schemaVersion then
    throw s!"unsupported schemaVersion {sc.schemaVersion} (expected {schemaVersion})"
  match sc.params.validate with
  | [] => pure sc
  | errs => throw ("invalid parameters:\n  " ++ "\n  ".intercalate errs)

def loadScenario (path : System.FilePath) : IO Scenario := do
  let j ← loadScenarioJson path
  match decodeScenario j with
  | .ok sc => pure sc
  | .error e => throw <| IO.userError s!"{path}: {e}"

/-- Results document written by `ai-society run`. -/
structure Results where
  schemaVersion : Nat
  scenario : String
  description : String
  /-- Groups in the order of all per-group arrays. -/
  groups : Array String
  /-- The fully resolved parameters the run used. -/
  params : Params
  records : Array YearRecord
  deriving ToJson, FromJson

def results (sc : Scenario) (run : Run) : Results :=
  { schemaVersion, scenario := sc.name, description := sc.description,
    groups := sc.params.groups.map (·.name), params := sc.params, records := run.records }

/-- CSV with one row per year; per-group series get one column per group. -/
def toCsv (res : Results) : String := Id.run do
  let gs := res.groups
  let scalar : List (String × (YearRecord → Float)) :=
    [("year", (·.year)), ("capability", (·.capability)), ("policy_intensity", (·.policyIntensity)),
     ("hours", (·.hours)), ("gdp_per_adult", (·.gdpPerAdult)),
     ("consumption_per_adult", (·.consumptionPerAdult)),
     ("unemployment_rate", (·.unemploymentRate)),
     ("frictional_unemployment_rate", (·.frictionalUnemploymentRate)),
     ("structural_unemployment_rate", (·.structuralUnemploymentRate)),
     ("mean_wage", (·.meanWage)), ("labor_share", (·.laborShare)),
     ("capital_share", (·.capitalShare)), ("ai_capital_share", (·.aiCapitalShare)),
     ("rent_share", (·.rentShare)), ("gini", (·.gini)), ("interest_rate", (·.interestRate)),
     ("capital_per_adult", (·.capitalPerAdult)),
     ("ai_capital_value_per_adult", (·.aiCapitalValuePerAdult)),
     ("investment_share", (·.investmentShare)), ("wealth_to_output", (·.wealthToOutput)),
     ("ai_capital_to_output", (·.aiCapitalToOutput)),
     ("tax_revenue_share", (·.taxRevenueShare)), ("ubi_per_adult", (·.ubiPerAdult)),
     ("lump_sum_per_adult", (·.lumpSumPerAdult))]
  let perGroup : List (String × (YearRecord → Array Float)) :=
    [("unemployment_rate", (·.unemploymentRateByGroup)), ("wage", (·.wageByGroup)),
     ("labor_force_share", (·.laborForceShareByGroup)),
     ("feasible_automation", (·.feasibleAutomation)), ("automation", (·.automation))]
  let header := scalar.map (·.1) ++
    perGroup.flatMap (fun (k, _) => gs.toList.map (fun g => s!"{k}_{g}"))
  let mut out := ",".intercalate header ++ "\n"
  for r in res.records do
    let vals := scalar.map (fun (_, f) => toString (f r)) ++
      perGroup.flatMap (fun (_, f) => (f r).toList.map toString)
    out := out ++ ",".intercalate vals ++ "\n"
  return out

end AiSociety
