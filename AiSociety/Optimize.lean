/-!
# Numerical tools for the calibration

A derivative-free minimiser (Nelder–Mead), central-difference Jacobians and Gauss–Jordan
inversion of small matrices. Everything is deterministic, so a calibration run is exactly
reproducible.
-/

namespace AiSociety

/-- Vectors and matrices as arrays (matrices row-major). -/
abbrev Vec := Array Float
abbrev Mat := Array (Array Float)

namespace Vec

def add (a b : Vec) : Vec := (Array.range a.size).map fun i => a[i]! + b[i]!
def sub (a b : Vec) : Vec := (Array.range a.size).map fun i => a[i]! - b[i]!
def scale (c : Float) (a : Vec) : Vec := a.map (c * ·)
def dot (a b : Vec) : Float := (Array.range a.size).foldl (fun s i => s + a[i]! * b[i]!) 0
def norm (a : Vec) : Float := (dot a a).sqrt

end Vec

namespace Mat

def zero (r c : Nat) : Mat := Array.replicate r (Array.replicate c 0)
def transpose (m : Mat) : Mat :=
  if m.isEmpty then #[] else
  (Array.range m[0]!.size).map fun j => m.map (·[j]!)
def mul (a b : Mat) : Mat :=
  let bt := transpose b
  a.map fun row => bt.map fun col => Vec.dot row col
def mulVec (a : Mat) (v : Vec) : Vec := a.map (Vec.dot · v)

/-- Inverse by Gauss–Jordan elimination with partial pivoting; `none` if (numerically)
singular, relative to the largest entry. -/
def inverse (m : Mat) : Option Mat := Id.run do
  let n := m.size
  let scaleM := m.foldl (fun s r => r.foldl (fun s x => max s x.abs) s) 0
  if n == 0 || scaleM == 0 then return none
  let mut a : Mat := (Array.range n).map fun i =>
    m[i]! ++ (Array.range n).map fun j => if i == j then 1 else 0
  for col in [0:n] do
    let mut piv := col
    for r in [col+1:n] do
      if a[r]![col]!.abs > a[piv]![col]!.abs then piv := r
    if a[piv]![col]!.abs < 1e-13 * scaleM then return none
    let tmp := a[col]!
    a := a.set! col a[piv]!
    a := a.set! piv tmp
    let p := a[col]![col]!
    a := a.set! col (a[col]!.map (· / p))
    for r in [0:n] do
      if r != col then
        let f := a[r]![col]!
        if f != 0 then
          a := a.set! r ((Array.range (2 * n)).map fun j => a[r]![j]! - f * a[col]![j]!)
  return some (a.map (·.extract n (2 * n)))

end Mat

/-- Result of a minimisation. -/
structure MinResult where
  x : Vec
  value : Float
  evaluations : Nat
  converged : Bool
  deriving Repr

/-- Nelder–Mead simplex minimisation of `f` from `x0` with initial step `step` in every
coordinate (standard coefficients 1, 2, 1/2, 1/2). Stops when the spread of function values
in the simplex falls below `ftol` (absolute) and its diameter below `xtol`, or after `maxEval`
evaluations. -/
def nelderMead (f : Vec → Float) (x0 : Vec) (step : Float := 0.5) (ftol : Float := 1e-10)
    (xtol : Float := 1e-7) (maxEval : Nat := 20000) : MinResult := Id.run do
  let n := x0.size
  let safe (v : Float) : Float := if v.isNaN then 1e300 else v
  let mut pts : Array (Vec × Float) := #[(x0, safe (f x0))]
  for i in [0:n] do
    let x := x0.set! i (x0[i]! + step)
    pts := pts.push (x, safe (f x))
  let mut evals := n + 1
  let mut converged := false
  while evals < maxEval do
    pts := pts.qsort (·.2 < ·.2)
    let best := pts[0]!
    let worst := pts[n]!
    let diam := pts.foldl (fun d p => max d (Vec.norm (Vec.sub p.1 best.1))) 0
    if (worst.2 - best.2).abs ≤ ftol && diam ≤ xtol then
      converged := true
      break
    let centroid := Vec.scale (1 / n.toFloat)
      ((pts.extract 0 n).foldl (fun acc p => Vec.add acc p.1) (Array.replicate n 0))
    let xr := Vec.add centroid (Vec.sub centroid worst.1)
    let fr := safe (f xr)
    evals := evals + 1
    if fr < best.2 then
      let xe := Vec.add centroid (Vec.scale 2 (Vec.sub centroid worst.1))
      let fe := safe (f xe)
      evals := evals + 1
      pts := pts.set! n (if fe < fr then (xe, fe) else (xr, fr))
    else if fr < pts[n - 1]!.2 then
      pts := pts.set! n (xr, fr)
    else
      let (xc, fc) :=
        if fr < worst.2 then
          let x := Vec.add centroid (Vec.scale 0.5 (Vec.sub xr centroid))
          (x, safe (f x))
        else
          let x := Vec.add centroid (Vec.scale 0.5 (Vec.sub worst.1 centroid))
          (x, safe (f x))
      evals := evals + 1
      if fc < min fr worst.2 then
        pts := pts.set! n (xc, fc)
      else
        -- shrink towards the best point
        for i in [1:n+1] do
          let x := Vec.add best.1 (Vec.scale 0.5 (Vec.sub pts[i]!.1 best.1))
          pts := pts.set! i (x, safe (f x))
        evals := evals + n
  pts := pts.qsort (·.2 < ·.2)
  return { x := pts[0]!.1, value := pts[0]!.2, evaluations := evals, converged }

/-- Nelder–Mead restarted from its own optimum until a restart no longer improves the value by
more than `ftol` (at most `restarts` times); restarts guard against a collapsed simplex. -/
def minimize (f : Vec → Float) (x0 : Vec) (restarts : Nat := 5) (ftol : Float := 1e-10)
    (xtol : Float := 1e-7) (maxEval : Nat := 20000) : MinResult := Id.run do
  let mut r := nelderMead f x0 0.5 ftol xtol maxEval
  let mut total := r.evaluations
  for _ in [0:restarts] do
    let r' := nelderMead f r.x 0.1 ftol xtol maxEval
    total := total + r'.evaluations
    let improved := r'.value < r.value - ftol
    if r'.value < r.value then r := r'
    if !improved then break
  return { r with evaluations := total }

/-- Central-difference Jacobian of `g : ℝⁿ → ℝᵐ` at `x`, with step `h · max 1 |x_j|`; rows are
outputs, columns inputs. -/
def jacobian (g : Vec → Vec) (x : Vec) (h : Float := 1e-4) : Mat := Id.run do
  let cols := (Array.range x.size).map fun j =>
    let d := h * max 1 x[j]!.abs
    let up := g (x.set! j (x[j]! + d))
    let dn := g (x.set! j (x[j]! - d))
    (Array.range up.size).map fun i => (up[i]! - dn[i]!) / (2 * d)
  return Mat.transpose cols

end AiSociety
