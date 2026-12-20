import argparse
import csv
import io
import json
from pathlib import Path
import struct
from study_data import Study
import math
import numpy as np

FORMAL = "Code_and_Data/analysis/04_results/formal/"
PAYLOAD = "/anchor_W512_K32.bin"
POWERS = np.array([[3.0], [5.0]])
ANG = np.arange(32) * np.pi / 32
NORMAL = np.column_stack([np.cos(ANG), np.sin(ANG)])
NEXT = np.vstack([NORMAL[1:], -NORMAL[:1]])
INVERSE = np.linalg.inv(np.stack([NORMAL, NEXT], axis=1))


def open_study(path):
    return Study(path)


def rain(x):

    x = x[np.r_[True, np.diff(x) != 0]]
    if len(x) > 2:
        rising = np.diff(x) > 0
        x = x[np.r_[True, rising[:-1] != rising[1:], True]]
    stack, full, half = [], [], []
    for value in x.tolist():
        stack.append(value)
        while len(stack) >= 3:
            previous = abs(stack[-3] - stack[-2])
            if previous > abs(stack[-2] - stack[-1]):
                break
            if len(stack) == 3:
                half.append(previous)
                stack.pop(0)
            else:
                full.append(previous)
                del stack[-3:-1]
    half.extend(abs(b - a) for a, b in zip(stack, stack[1:]))
    return np.array([math.fsum(v**m for v in full) + 0.5 * math.fsum(v**m for v in half)
                     for m in (3, 5)])


def payload_roots(data):

    f = io.BytesIO(data)
    assert f.read(8) == b"DTANC001"
    version, samples, blocks, components = struct.unpack("<4I", f.read(16))
    assert version == 1 and components == 2
    f.read(40)
    costs = np.zeros((32, 2))
    residuals = [[] for _ in range(32)]
    seen = 0
    for _ in range(blocks):
        length = struct.unpack("<I", f.read(4))[0]
        pos = f.tell()
        assert f.read(8) == b"DTAN0001"
        n, count, k, m1, m2 = struct.unpack("<5I", f.read(20))
        assert (count, k, m1, m2) == (2, 32, 3, 5)
        seen += n
        theta = np.frombuffer(f.read(256), dtype="<f8")
        assert np.max(abs(theta - ANG)) <= 1e-14
        costs += np.frombuffer(f.read(512), dtype="<f8").reshape(32, 2)
        for i in range(32):
            size = struct.unpack("<I", f.read(4))[0]
            residuals[i].append(np.frombuffer(f.read(8 * size), dtype="<f8"))
        assert f.tell() == pos + length
    assert not f.read() and seen == samples
    costs += np.array([rain(np.concatenate(parts)) for parts in residuals])
    return costs.T ** (1 / POWERS)


def bounds(roots, angles):


    rhs = np.stack([roots, np.roll(roots, -1, axis=1)], axis=-1)
    vertices = np.einsum("ijk,mik->mij", INVERSE, rhs)
    scale = roots.max(axis=1, keepdims=True)
    assert np.all(abs(vertices @ NORMAL.T) <= roots[:, None, :] + 1e-10 * scale[:, None, :])
    p = vertices @ np.array([np.cos(angles), np.sin(angles)])
    q = np.concatenate([-p[:, -1:], p[:, :-1]], axis=1)
    upper = abs(p).max(axis=1)
    lower = np.maximum(0, np.maximum(np.minimum(p, q), -np.maximum(p, q)).max(axis=1))
    guard = 256 * np.spacing(np.maximum(1, upper.max(axis=1, keepdims=True) / scale)) * scale
    return np.maximum(lower - guard, 0) ** POWERS, (upper + guard) ** POWERS


def regret(lower, upper):

    top = np.partition(upper, -2, axis=-1)
    competitor = np.where(upper == top[..., -1:], top[..., -2:-1], top[..., -1:])
    assert np.all(competitor > 0)
    return np.maximum(0, 1 - np.max(lower / competitor, axis=-1)).max(axis=-1)


def cost(lower, upper):
    return np.max((upper - lower) / (upper + lower))


def run(z):
    main = np.array(json.loads(z.read(FORMAL + "CONFIG_EXECUTED.json"))["QueryAngles"])
    assert np.allclose(main[64:], (np.arange(16) + np.sqrt(3)/10) * np.pi/16,
                       rtol=0, atol=1e-14)
    fixed = np.arange(512) * np.pi / 512
    gain = (1 + 0.05 * np.cos(2 * main[64:])) ** POWERS

    ref = {}
    for r in csv.DictReader(io.StringIO(z.read(FORMAL + "all_metrics.csv").decode("utf-8-sig"))):
        if r["Method"] == "anchor_residual" and r["K"] == "32" and r["WindowSamples"] == "512":
            row = ref.setdefault(r["RecordID"], [0.0, 0.0, r["Dataset"]])
            row[0] = max(row[0], float(r["RegretBound"]))
            row[1] = max(row[1], float(r["WorstCertifiedError"]))
    rows = []
    for rid, (official_regret, official_cost, dataset) in sorted(ref.items()):
        roots = payload_roots(z.read(FORMAL + "records/" + rid + PAYLOAD))
        lo, hi = bounds(roots, main)
        primary = regret(lo[:, 64:], hi[:, 64:])
        c64 = cost(lo[:, :64], hi[:, :64])
        altered = regret(lo[:, 64:] * gain, hi[:, 64:] * gain)
        low, high = bounds(roots, fixed)

        rotated = regret(low.reshape(2, 16, 32).transpose(2, 0, 1),
                         high.reshape(2, 16, 32).transpose(2, 0, 1))
        rows.append(dict(RecordID=rid, Dataset=dataset,
                         primary_regret=primary, primary_cost=c64,
                         regret_abs_diff=abs(primary - official_regret),
                         cost_abs_diff=abs(c64 - official_cost),
                         regret_r8=rotated[8], regret_worst_phase=rotated.max(),
                         cost_512=cost(low, high), regret_512=regret(low, high),
                         regret_gain005=altered,
                         **{f"phase_{r:02d}": val for r, val in enumerate(rotated)}))
    assert len(rows) == 417
    print("Records:", len(rows))
    for key in ("regret_abs_diff", "cost_abs_diff"):
        discrepancy = max(row[key] for row in rows)
        print("Largest primary difference from all_metrics.csv", key, f"{discrepancy:.4g}")
        assert discrepancy < 1e-10
    for key in ("primary_regret", "primary_cost", "regret_r8", "regret_worst_phase",
                "cost_512", "regret_512", "regret_gain005"):
        threshold = 0.05 if "cost" in key else 0.01
        failure = [r["RecordID"] for r in rows if r[key] > threshold]
        worst = max(rows, key=lambda r: r[key])
        print(key, "passes", len(rows) - len(failure), "maximum", f"{worst[key]:.8%}",
              worst["RecordID"], "outside" if len(failure) < 20 else "", failure if len(failure) < 20 else "")
    for key in ("primary_cost", "cost_512"):
        print(key, "and primary regret pass", sum(r[key] <= 0.05 and r["primary_regret"] <= 0.01
                                                for r in rows))
    print("Phase pass counts r=0..31:", [sum(int(row[f"phase_{r:02d}"] <= 0.01) for row in rows)
                                        for r in range(32)])
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    parser.add_argument("source", type=Path)
    parser.add_argument("--csv", type=Path, help="Create a new results CSV, never overwrite.")
    args = parser.parse_args()
    with open_study(args.source) as source:
        results = run(source)
    if args.csv:
        with args.csv.open("x", encoding="utf-8-sig", newline="") as out:
            writer = csv.DictWriter(out, fieldnames=list(results[0]))
            writer.writeheader()
            writer.writerows(results)
