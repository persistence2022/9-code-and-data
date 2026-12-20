import argparse
import csv
import json
from pathlib import Path
import numpy as np
from check_anchor_dictionaries import (
    FORMAL, PAYLOAD, POWERS, bounds, open_study, payload_roots, rain, regret
)


def check(z):
    paths = sorted(name for name in z.namelist()
                   if name.startswith(FORMAL + "records/") and name.endswith(PAYLOAD))
    assert len(paths) == 417
    grid = np.arange(512) * np.pi / 512
    theta = np.array(json.loads(z.read(FORMAL + "CONFIG_EXECUTED.json"))["QueryAngles"])[64:]
    gain = 1 + 0.05 * np.cos(2 * theta)
    for path in paths:
        rid = path.split("/")[-2]
        h = payload_roots(z.read(path))
        lo, hi = bounds(h, grid)
        phase_test = regret(lo.reshape(2, 16, 32).transpose(2, 0, 1),
                            hi.reshape(2, 16, 32).transpose(2, 0, 1))
        cases = [(f"phase_{r:02d}", grid[r::32], np.ones(16), lo[:, r::32], hi[:, r::32])
                 for r in np.flatnonzero(phase_test > .01)]
        lo, hi = bounds(h, theta)
        lo, hi = lo * gain**POWERS, hi * gain**POWERS
        if regret(lo, hi) > .01:
            cases.append(("gain005", theta, gain, lo, hi))
        if not cases:
            continue
        raw = z.read(path[:-len(PAYLOAD)] + "/raw.bin")
        x = np.frombuffer(raw, dtype="<f8", offset=64).reshape(-1, 2)
        for case, angle, factor, lower, upper in cases:
            values = (x @ np.array([np.cos(angle), np.sin(angle)])) * factor
            j = np.array([rain(signal) for signal in values.T]).T
            competitors = np.array([np.max(np.delete(upper, i, axis=1), axis=1)
                                    for i in range(16)]).T
            b = np.maximum(0, 1 - lower / competitors)
            for idx, m in enumerate([3, 5]):
                choice = b[idx].argmin()
                if b[idx, choice] <= .01:
                    continue
                yield dict(RecordID=rid, Case=case, Exponent=m,
                           Selected_1based=choice+1, Best_1based=j[idx].argmax()+1,
                           RegretBound=b[idx, choice],
                           ActualRegret=1-j[idx, choice]/j[idx].max(),
                           All16Contained=np.all((lower[idx] <= j[idx]) & (j[idx] <= upper[idx])))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    parser.add_argument("source", type=Path)
    parser.add_argument("--csv", type=Path, help="Create a new results CSV, never overwrite.")
    args = parser.parse_args()
    with open_study(args.source) as source:
        rows = list(check(source))
    for row in rows:
        print(row["RecordID"], row["Case"], row["Exponent"],
              f'bound {row["RegretBound"]:.8%}, realized {row["ActualRegret"]:.8%}')
    if args.csv and rows:
        with args.csv.open("x", encoding="utf-8-sig", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
