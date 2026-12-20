import argparse
import csv
import json
import math
from pathlib import Path

import numpy as np

from quantize_benchmark import read
from study_data import Study


def rows(file):
    with file.open(encoding="utf-8-sig", newline="") as fp:
        return list(csv.DictReader(fp))


def count(v):
    values = v[np.r_[True, np.diff(v) != 0]]
    if len(values) < 2:
        return 0., 0.
    rises = np.diff(values) > 0
    turns = values[np.r_[True, rises[1:] != rises[:-1], True]].tolist()
    stack, whole, half = [], [], []
    for value in turns:
        stack.append(value)
        while len(stack) >= 3:
            prev = abs(stack[-3]-stack[-2])
            if prev > abs(stack[-2]-stack[-1]):
                break
            if len(stack) == 3:
                half.append(prev)
                del stack[0]
            else:
                whole.append(prev)
                del stack[-3:-1]
    half.extend(abs(u-v) for u, v in zip(stack, stack[1:]))
    return [math.fsum(a**m for a in whole) + .5*math.fsum(a**m for a in half) for m in (3, 5)]


def project(samples, angles):
    return np.array([count(samples[:, 0]*math.cos(t) + samples[:, 1]*math.sin(t))
                     for t in angles]).T


def run(root, destination):
    formal = root / "analysis/04_results/formal"
    records = rows(destination / "choices.csv")
    lookup = {(v["record"], v["K"], v["grid"]): v for v in records}
    eligible = list(dict.fromkeys(v["record"] for v in records))
    assert len(eligible) == 417
    meta = {x["RecordID"]: x for x in rows(root / "SOURCE_DATA_MAP.csv")}
    angles = np.array(json.loads((formal / "CONFIG_EXECUTED.json").read_text("utf-8-sig"))["QueryAngles"])
    powers = np.array([[3.], [5.]])
    results = []
    with Study(root) as study:
        for rid in eligible:
            samples = read(meta[rid], study)
            origin = samples[0, 1:]
            x = (samples[:, 1:]-origin)/max(1., max(abs(origin)))
            full = project(x, angles)
            anchor32 = project(x, np.arange(32)*np.pi/32)
            assert np.all(full > 0)
            data = rows(formal / "records" / rid / "query_metrics.csv")
            for k in (16, 32):
                roots = anchor32[:, ::(32//k)]**(1/powers)
                a = angles*k/np.pi
                left = a.astype(int)
                t = a-left
                linear = (1-t)*roots[:, left] + t*roots[:, (left+1) % k]
                center = np.floor(a+.5).astype(int)
                u = a-center
                x0, x1, x2 = (roots[:, (center+i) % k] for i in (-1, 0, 1))
                quadratic = np.maximum(0., x1 + u/2*(x2-x0) + u*u/2*(x2+x0-2*x1))
                lines = [r for r in data if r["Method"] == "anchor_residual"
                         and r["WindowSamples"] == "512" and r["K"] == str(k)]

                def field(key):
                    return np.array([[float(r[key]) for r in lines if r["Exponent"] == m]
                                     for m in ("3", "5")])

                lower, upper, recorded = map(field, ("LowerJ", "UpperJ", "TruthJ"))
                assert np.allclose(field("Theta"), [angles, angles], atol=1.e-13, rtol=0.)
                error = np.max(abs(full/recorded-1))
                assert error < 1.e-8
                for grid, sl in [("primary16", slice(64, 80)), ("common64", slice(0, 64))]:
                    lo, hi, observed = lower[:, sl], upper[:, sl], full[:, sl]
                    rivals = np.array([np.max(np.delete(hi, j, axis=1), axis=1)
                                       for j in range(lo.shape[1])]).T
                    bound = np.maximum(0., 1-lo/rivals)
                    loss = 1-observed/observed.max(axis=1, keepdims=True)
                    harmonic = 2*lo*hi/(lo+hi)
                    row = lookup[(rid, str(k), grid)]
                    outcome = dict(record=rid, source=meta[rid]["Dataset"], group=meta[rid]["Group"],
                                   K=k, grid=grid, max_relative_cost_difference=error)
                    for rule, score in (("linear", linear[:, sl]), ("quad", quadratic[:, sl]),
                                        ("harmonic", harmonic), ("cert", -bound)):
                        selected = score.argmax(axis=1)
                        actual = max(loss[np.arange(2), selected])
                        assert abs(actual-float(row[rule+"_actual"])) < 1.e-9
                        outcome[rule+"_regret"] = actual
                    results.append(outcome)
    with (destination / "direct_counts.csv").open("x", encoding="utf-8", newline="") as fp:
        writer = csv.DictWriter(fp, fieldnames=results[0].keys())
        writer.writeheader()
        writer.writerows(results)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Three-point counts on the two candidate grids.")
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    run(args.source.resolve(), args.output.resolve())

