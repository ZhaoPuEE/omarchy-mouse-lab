"""Compare pointer travel in an anonymous, offline CSV."""

import argparse
import csv
import re
import sys
from collections import defaultdict
from itertools import product
from pathlib import Path
from statistics import median

HEADER = "mouse,mode,speed,trial,mm,ms,logical_px"
MODES = ("baseline", "enabled")
SPEEDS = {"slow": 40, "medium": 100, "fast": 200}
MIN_TRIALS = 20


def read_trials(stream):
    rows = csv.reader(stream, strict=True)
    if next(rows, None) != HEADER.split(","):
        raise ValueError(f"expected header: {HEADER}")
    cells = defaultdict(dict)
    for row in rows:
        try:
            mouse, mode, speed, trial, mm, ms, px = row
            mm, ms, px = map(float, (mm, ms, px))
            if not (re.fullmatch(r"M[1-9][0-9]?", mouse) and mode in MODES
                    and speed in SPEEDS and re.fullmatch(r"[1-9][0-9]*", trial)
                    and 19.8 <= mm <= 20.2 and ms > 0 and 1 <= px < float("inf")):
                raise ValueError
        except ValueError:
            raise ValueError(f"line {rows.line_num}: invalid trial") from None
        velocity = 1000 * mm / ms
        target = SPEEDS[speed]
        if not 0.9 * target <= velocity <= 1.1 * target:
            raise ValueError(f"line {rows.line_num}: speed outside band")
        cell = cells[mouse, mode, speed]
        if trial in cell:
            raise ValueError(f"line {rows.line_num}: duplicate trial")
        cell[trial] = (px / mm, velocity)
    return cells


def report(cells):
    mice = sorted({mouse for mouse, _, _ in cells})
    if len(mice) < 2:
        print("INSUFFICIENT: need at least two mice")
        return 1
    missing = []
    for mouse, mode, speed in product(mice, MODES, SPEEDS):
        n = len(cells.get((mouse, mode, speed), ()))
        if n < MIN_TRIALS:
            missing.append(f"{mouse} {mode} {speed} n={n}/{MIN_TRIALS}")
    if missing:
        print("INSUFFICIENT", *missing, sep="\n")
        return 1

    print("speed mode mouse n median_mm_s median_px_mm mad_px_mm")
    for speed in SPEEDS:
        errors = {}
        for mode in MODES:
            centers = []
            for mouse in mice:
                gains, velocities = zip(*cells[mouse, mode, speed].values())
                center = median(gains)
                mad = median(abs(g - center) for g in gains)
                centers.append((center, mouse))
                print(speed, mode, mouse, len(gains), f"{median(velocities):.2f}",
                      f"{center:.4f}", f"{mad:.4f}")
            low, first = min(centers)
            high, last = max(centers)
            errors[mode] = 200 * ((high - low) / (high + low))
            print(speed, mode, f"pair={first}/{last} gap_px_at_20mm={20 * (high - low):.3f}",
                  f"error_pct={errors[mode]:.3f}")
        print(speed, f"reduction_pp={errors['baseline'] - errors['enabled']:.3f}")
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv_file", type=Path)
    path = parser.parse_args(argv).csv_file
    try:
        if not path.is_file():
            raise OSError
        with path.open("r", encoding="utf-8-sig", newline="") as stream:
            return report(read_trials(stream))
    except (OSError, UnicodeError, csv.Error):
        parser.error("cannot read regular UTF-8 CSV")
    except ValueError as error:
        parser.error(str(error))


if __name__ == "__main__":
    sys.exit(main())
