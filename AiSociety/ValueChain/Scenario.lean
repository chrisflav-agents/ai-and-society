import Lean.Data.Json
import AiSociety.Scenario
import AiSociety.ValueChain.Model

/-!
# Value-chain scenario files and results

A value-chain scenario file is a JSON object `{schemaVersion, name, description, economy,
valueChain}`: `economy` is the path of an ordinary scenario file (relative to the directory of
the file being run) that specifies the economy, `valueChain` the parameters of the value-chain
block. `"extends"` works as for ordinary scenarios.
-/

namespace AiSociety.ValueChain

open Lean

/-- A value-chain scenario as written in the file. -/
structure Scenario where
  schemaVersion : Nat
  name : String
  description : String
  /-- Path of the economy's scenario file, relative to the directory of the file being run. -/
  economy : String
  valueChain : Params
  deriving FromJson, ToJson, Repr, Inhabited

/-- The value-chain scenario schema version this code reads and writes. -/
def schemaVersion : Nat := 1

/-- Decode and validate a (merged) value-chain scenario. -/
def decodeScenario (j : Json) : Except String Scenario := do
  let sc ← fromJson? (α := Scenario) j
  match unknownKeys j (toJson sc) with
  | [] => pure ()
  | ks => throw ("unknown keys: " ++ ", ".intercalate ks)
  if sc.schemaVersion != schemaVersion then
    throw s!"unsupported schemaVersion {sc.schemaVersion} (expected {schemaVersion})"
  match sc.valueChain.validate with
  | [] => pure sc
  | errs => throw ("invalid parameters:\n  " ++ "\n  ".intercalate errs)

/-- Load a value-chain scenario and the economy it refers to. -/
def loadScenario (path : System.FilePath) : IO (Scenario × AiSociety.Scenario) := do
  let j ← loadScenarioJson path
  let sc ← match decodeScenario j with
    | .ok sc => pure sc
    | .error e => throw <| IO.userError s!"{path}: {e}"
  let eco ← AiSociety.loadScenario (parentDir path / sc.economy)
  return (sc, eco)

/-- Results document written by `ai-society value-chain`. -/
structure Results where
  schemaVersion : Nat
  scenario : String
  description : String
  /-- Name of the economy's scenario. -/
  economy : String
  valueChain : Params
  summary : Summary
  records : Array YearRecord
  deriving ToJson, FromJson

def results (sc : Scenario) (eco : AiSociety.Scenario) (run : Run) : Results :=
  { schemaVersion, scenario := sc.name, description := sc.description, economy := eco.name,
    valueChain := sc.valueChain, summary := run.summary, records := run.years.map (·.record) }

/-- CSV with one row per year. -/
def toCsv (res : Results) : String := Id.run do
  let cols : List (String × (YearRecord → Float)) :=
    [("year", (·.year)), ("output_gain", (·.outputGain)), ("wage_gain", (·.wageGain)),
     ("competitive_ai_spending", (·.competitiveAiSpending)), ("ai_spending", (·.aiSpending)),
     ("delivered_markup", (·.deliveredMarkup)), ("ai_use", (·.aiUse)),
     ("compute_markup", (·.computeMarkup)), ("provider_markup", (·.providerMarkup)),
     ("intermediary_markup", (·.intermediaryMarkup)), ("open_weight_share", (·.openWeightShare)),
     ("pass_through", (·.passThrough)), ("deadweight_loss", (·.deadweightLoss)),
     ("fixed_cost", (·.fixedCost)), ("surplus", (·.surplus)), ("workers", (·.workers)),
     ("compute", (·.compute)), ("providers", (·.providers)),
     ("intermediaries", (·.intermediaries)), ("owners", (·.owners)),
     ("consumers", (·.consumers))]
  let mut out := ",".intercalate (cols.map (·.1)) ++ "\n"
  for r in res.records do
    out := out ++ ",".intercalate (cols.map fun (_, f) => toString (f r)) ++ "\n"
  return out

end AiSociety.ValueChain
