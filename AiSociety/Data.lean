import Lean.Data.Json

/-!
# Data files

Reader for the processed data in `data/*.csv` (written by `scripts/fetch_data.py`): comment
lines start with `#`, then a header row, then one row per observation. Cells are numbers,
strings (for example a country code) or empty (missing).
-/

namespace AiSociety

open Lean

/-- A CSV table: column names and raw cells. -/
structure Table where
  path : String
  columns : Array String
  rows : Array (Array String)
  deriving Inhabited

/-- Split one CSV line at commas, honouring double quotes. -/
def splitCsvLine (line : String) : Array String := Id.run do
  let mut out := #[]
  let mut cur := ""
  let mut quoted := false
  for c in line.toList do
    if c == '"' then quoted := !quoted
    else if c == ',' && !quoted then
      out := out.push cur
      cur := ""
    else cur := cur.push c
  return out.push cur

def parseCsv (path text : String) : Except String Table := do
  let lines := (text.splitOn "\n").filter fun l => !l.isEmpty && !l.startsWith "#"
  match lines with
  | [] => throw s!"{path}: no header"
  | header :: body =>
    let columns := splitCsvLine header
    let rows := body.toArray.map splitCsvLine
    for r in rows do
      if r.size != columns.size then
        throw s!"{path}: row with {r.size} cells, header has {columns.size}"
    return { path, columns, rows }

def loadTable (path : System.FilePath) : IO Table := do
  match parseCsv path.toString (← IO.FS.readFile path) with
  | .ok t => pure t
  | .error e => throw <| IO.userError e

/-- A number cell (via the JSON number parser); `none` for empty or non-numeric cells. -/
def parseNumber (s : String) : Option Float :=
  if s.isEmpty then none else
  match Json.parse s with
  | .ok (.num n) => some n.toFloat
  | _ => none

namespace Table

def columnIndex (t : Table) (name : String) : Except String Nat :=
  match t.columns.findIdx? (· == name) with
  | some i => .ok i
  | none => .error s!"{t.path}: no column '{name}'"

/-- `(year, value)` pairs of a numeric column, for rows matching every `(column, value)` filter,
sorted by year, skipping missing values. -/
def series (t : Table) (column : String) (filter : List (String × String) := []) :
    Except String (Array (Float × Float)) := do
  let yi ← t.columnIndex "year"
  let ci ← t.columnIndex column
  let fs ← filter.mapM fun (c, v) => do pure (← t.columnIndex c, v)
  let mut out := #[]
  for r in t.rows do
    if fs.all fun (i, v) => r[i]! == v then
      match parseNumber r[yi]!, parseNumber r[ci]! with
      | some y, some x => out := out.push (y, x)
      | _, _ => pure ()
  return out.qsort (·.1 < ·.1)

/-- Distinct values of a column, in order of first appearance. -/
def distinct (t : Table) (column : String) : Except String (Array String) := do
  let ci ← t.columnIndex column
  return t.rows.foldl (fun acc r => if acc.contains r[ci]! then acc else acc.push r[ci]!) #[]

end Table

end AiSociety
