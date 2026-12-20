#!/usr/bin/env python3
"""Compare regenerated calibration outputs with the committed ones, number by number.

Standard library only. Used by the calibration job of CI (.github/workflows/calibration.yml):

    python3 -I scripts/compare_outputs.py <committed-dir> <regenerated-dir> [...more pairs]

Each pair is two directories (or two files). Every file under the first must exist under the
second and vice versa. Two files match when they are equal after replacing every number by a
placeholder (so all text, table layout and JSON keys must be identical) and every pair of
corresponding numbers a, b satisfies

    |a − b| ≤ RTOL · max(|a|, |b|) + ATOL + one unit in the last printed digit of either number

with RTOL = 1e-3 and ATOL = 1e-6. The calibration minimises an objective with Nelder–Mead over
a model with exp, log and pow; the libm of another machine or compiler can change the last bits
of these, which moves the optimiser's path and the reported estimates slightly. A difference of
0.1% is far below the reported standard errors (a few per cent of the estimates) but catches
any change of the data, the calibration files or the model that matters. The extra unit in the
last printed digit allows a rounded value such as 0.0940 to become 0.0941.

Exit status 0 if everything matches, 1 otherwise (with a list of the differences).
"""

import re
import sys
from pathlib import Path

RTOL = 1e-3
ATOL = 1e-6
NUMBER = re.compile(r"-?(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?")
MAX_REPORTED = 20


def last_digit_unit(token):
    """One unit in the last printed digit of a number token, e.g. 0.01 for '3.14', 1 for '42'."""
    mantissa, _, exponent = token.lower().partition("e")
    decimals = len(mantissa.split(".")[1]) if "." in mantissa else 0
    return 10.0 ** (int(exponent or 0) - decimals)


def close(ta, tb):
    a, b = float(ta), float(tb)
    tol = RTOL * max(abs(a), abs(b)) + ATOL + max(last_digit_unit(ta), last_digit_unit(tb))
    return abs(a - b) <= tol


def compare_file(fa, fb):
    """Return a list of differences between two files (empty if they match)."""
    ta, tb = fa.read_text(encoding="utf-8"), fb.read_text(encoding="utf-8")
    if ta == tb:
        return []
    diffs = []
    la, lb = ta.splitlines(), tb.splitlines()
    if len(la) != len(lb):
        return [f"{fb}: {len(lb)} lines instead of {len(la)}"]
    for n, (xa, xb) in enumerate(zip(la, lb), 1):
        if xa == xb:
            continue
        if NUMBER.sub("#", xa) != NUMBER.sub("#", xb):
            diffs.append(f"{fb}:{n}: text differs\n    - {xa}\n    + {xb}")
            continue
        for na, nb in zip(NUMBER.findall(xa), NUMBER.findall(xb)):
            if not close(na, nb):
                diffs.append(f"{fb}:{n}: {nb} instead of {na}")
    return diffs


def files(root):
    return {p.relative_to(root) for p in root.rglob("*") if p.is_file()}


def compare(a, b):
    if a.is_file() or b.is_file():
        if not (a.is_file() and b.is_file()):
            return [f"{b}: not a file like {a}"]
        return compare_file(a, b)
    fa, fb = files(a), files(b)
    diffs = [f"{b / p}: missing" for p in sorted(fa - fb)]
    diffs += [f"{b / p}: not in the committed outputs" for p in sorted(fb - fa)]
    for p in sorted(fa & fb):
        diffs += compare_file(a / p, b / p)
    return diffs


def main(args):
    if not args or len(args) % 2:
        print(__doc__, file=sys.stderr)
        return 2
    diffs = []
    for a, b in zip(args[::2], args[1::2]):
        diffs += compare(Path(a), Path(b))
    for d in diffs[:MAX_REPORTED]:
        print(d)
    if len(diffs) > MAX_REPORTED:
        print(f"... and {len(diffs) - MAX_REPORTED} more")
    if diffs:
        print(f"{len(diffs)} differences beyond the tolerance (relative {RTOL}, absolute {ATOL})")
        return 1
    print(f"all outputs match within the tolerance (relative {RTOL}, absolute {ATOL})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
