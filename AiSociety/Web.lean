import Lean.Data.Json
import AiSociety.Scenario
import AiSociety.ValueChain.Scenario

/-!
# Entry point for the interactive website

The website runs this module compiled to WebAssembly (`web/wasm/`), so every chart on it comes
from the same code as the command-line tool. The single entry point takes a JSON request and
returns a JSON response, both as strings:

```json
{ "scenario":   [<scenario>, <patch>, …],
  "valueChain": [<value-chain scenario>, <patch>, …] }
```

`scenario` is a list of layers merged in order with `mergeJson` (the same deep merge as
`"extends"`), so the site sends a resolved scenario followed by the reader's changes.
`valueChain` is optional; its `economy` field is ignored, the economy is the merged `scenario`.
The response is `{"economy": <results>, "valueChain": <value-chain results or null>}`, in the
format `ai-society run` and `ai-society value-chain` write, or `{"error": "<message>"}`.
-/

namespace AiSociety.Web

open Lean

/-- Merge a non-empty list of JSON layers, first to last. -/
def mergeLayers (what : String) (j : Json) : Except String Json := do
  let layers ← match j with
    | .arr a => pure a
    | _ => throw s!"'{what}' must be a list of JSON objects"
  match layers.toList with
  | [] => throw s!"'{what}' is empty"
  | first :: rest => pure (rest.foldl mergeJson first)

/-- Layers must be resolved files: `"extends"` paths mean nothing in the browser. -/
def checkResolved (what : String) (j : Json) : Except String Unit :=
  match j.getObjVal? "extends" with
  | .ok _ => throw s!"'{what}' still has 'extends'; send resolved files"
  | .error _ => pure ()

/-- Run a request (see the module docstring). -/
def handle (request : Json) : Except String Json := do
  let scJson ← mergeLayers "scenario" (← request.getObjVal? "scenario")
  checkResolved "scenario" scJson
  let sc ← AiSociety.decodeScenario scJson
  let economy := toJson (results sc (simulate sc.params))
  let valueChain ← match request.getObjVal? "valueChain" with
    | .error _ | .ok .null => pure Json.null
    | .ok layers => do
      let vcJson ← mergeLayers "valueChain" layers
      checkResolved "valueChain" vcJson
      let vc ← ValueChain.decodeScenario vcJson
      pure <| toJson (ValueChain.results vc sc (ValueChain.simulate sc.params vc.valueChain))
  return Json.mkObj [("economy", economy), ("valueChain", valueChain)]

/-- String-to-string wrapper exported to C for the WebAssembly build. -/
@[export ai_society_web_handle]
def handleString (request : String) : String :=
  let response : Except String Json := match Json.parse request with
    | .error e => .error s!"invalid JSON request: {e}"
    | .ok j => handle j
  match response with
  | .ok j => j.compress
  | .error e => (Json.mkObj [("error", Json.str e)]).compress

end AiSociety.Web
