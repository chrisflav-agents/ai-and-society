import AiSociety

open AiSociety Lean

def usage : String := "usage:
  ai-society run <scenario.json> [--out <results.json>] [--csv <results.csv>]
      simulate a scenario; without --out the JSON results go to stdout
  ai-society resolve <scenario.json>
      print the scenario with 'extends' resolved and all parameters filled in
  ai-society calibrate <calibration.json> [--report <report.md>] [--compare <series.csv>]
      [--no-write]
      calibrate the parameters to data (see docs/calibration.md) and write the calibrated
      scenario named in the calibration file (unless --no-write), a Markdown report and the
      simulated and observed series of the comparisons
  ai-society value-chain <value-chain-scenario.json> [--out <results.json>] [--csv <results.csv>]
      split the AI surplus of a scenario between workers, the AI value chain, the owners of
      adopting firms and consumers
  ai-society resolve-value-chain <value-chain-scenario.json>
      print the value-chain scenario with 'extends' resolved and all parameters filled in
  ai-society web <request.json>
      answer a request of the website's model (AiSociety/Web.lean) natively"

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

structure CalibrateFlags where
  report : Option String := none
  compare : Option String := none
  write : Bool := true

partial def parseCalibrateFlags (args : List String) (f : CalibrateFlags) :
    Except String CalibrateFlags :=
  match args with
  | [] => .ok f
  | "--report" :: path :: rest => parseCalibrateFlags rest { f with report := some path }
  | "--compare" :: path :: rest => parseCalibrateFlags rest { f with compare := some path }
  | "--no-write" :: rest => parseCalibrateFlags rest { f with write := false }
  | arg :: _ => .error s!"unexpected argument '{arg}'"

def calibrate (path : String) (flags : CalibrateFlags) : IO Unit := do
  let spec ← Calibration.loadSpec path
  let r ← Calibration.runCalibration spec (fun msg => IO.eprintln msg)
  if flags.write then
    if let some (out, _, _) := spec.outputScenario then
      writeFile (spec.dir / out) ((Calibration.scenarioJson r).pretty ++ "\n")
      IO.eprintln s!"wrote {spec.dir / out}"
  if let some rp := flags.report then writeFile rp (Calibration.report r)
  if let some cp := flags.compare then writeFile cp (Calibration.comparisonCsv r)

def main (args : List String) : IO UInt32 := do
  try
    match args with
    | ["resolve", path] =>
      let sc ← loadScenario path
      IO.println (toJson sc).pretty
      return 0
    | ["resolve-value-chain", path] =>
      let (sc, _) ← ValueChain.loadScenario path
      IO.println (toJson sc).pretty
      return 0
    | ["web", path] =>
      IO.println (Web.handleString (← IO.FS.readFile path))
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
    | "calibrate" :: path :: rest =>
      match parseCalibrateFlags rest {} with
      | .ok flags => calibrate path flags
      | .error e => throw <| IO.userError e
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
