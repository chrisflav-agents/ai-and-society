import AiSociety

open AiSociety Lean

def usage : String := "usage:
  ai-society run <scenario.json> [--out <results.json>] [--csv <results.csv>]
      simulate a scenario; without --out the JSON results go to stdout
  ai-society resolve <scenario.json>
      print the scenario with 'extends' resolved and all parameters filled in
  ai-society value-chain <value-chain-scenario.json> [--out <results.json>] [--csv <results.csv>]
      split the AI surplus of a scenario between workers, the AI value chain, the owners of
      adopting firms and consumers"

def writeFile (path : System.FilePath) (content : String) : IO Unit := do
  if let some dir := path.parent then
    if dir.toString != "" then IO.FS.createDirAll dir
  IO.FS.writeFile path content

partial def parseRunFlags (args : List String) (out csv : Option String) :
    Except String (Option String × Option String) :=
  match args with
  | [] => .ok (out, csv)
  | "--out" :: path :: rest => parseRunFlags rest (some path) csv
  | "--csv" :: path :: rest => parseRunFlags rest out (some path)
  | arg :: _ => .error s!"unexpected argument '{arg}'"

def main (args : List String) : IO UInt32 := do
  try
    match args with
    | ["resolve", path] =>
      let sc ← loadScenario path
      IO.println (toJson sc).pretty
      return 0
    | "run" :: path :: rest =>
      let (out, csv) ← match parseRunFlags rest none none with
        | .ok v => pure v
        | .error e => throw <| IO.userError e
      let sc ← loadScenario path
      let res := results sc (simulate sc.params)
      let json := (toJson res).pretty ++ "\n"
      match out with
      | some o => writeFile o json
      | none => IO.print json
      if let some c := csv then writeFile c (toCsv res)
      return 0
    | "value-chain" :: path :: rest =>
      let (out, csv) ← match parseRunFlags rest none none with
        | .ok v => pure v
        | .error e => throw <| IO.userError e
      let (sc, eco) ← ValueChain.loadScenario path
      let res := ValueChain.results sc eco (ValueChain.simulate eco.params sc.valueChain)
      let json := (toJson res).pretty ++ "\n"
      match out with
      | some o => writeFile o json
      | none => IO.print json
      if let some c := csv then writeFile c (ValueChain.toCsv res)
      return 0
    | _ =>
      IO.eprintln usage
      return 2
  catch e =>
    IO.eprintln s!"error: {e}"
    return 1
