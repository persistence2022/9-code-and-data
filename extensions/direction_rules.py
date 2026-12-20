import argparse
import csv
import io
import json
import math
from pathlib import Path
import struct

import warm_queries as rain
import numpy as np

POWERS = np.array([[3.0], [5.0]])
RULES = ("linear", "quad", "harmonic", "cert")
PAIRS = np.arange(2)
GRIDS = {"primary16": np.arange(64, 80), "common64": np.arange(64),
         **{f"offset{i}": np.arange(i, 64, 4) for i in range(4)},
         "gain_cos_1pct": np.arange(64, 80)}


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as fp:
        return list(csv.DictReader(fp))


def write(path, rows):
    with path.open("x", encoding="utf-8", newline="") as fp:
        table = csv.DictWriter(fp, fieldnames=rows[0].keys())
        table.writeheader()
        table.writerows(rows)


def anchor_roots(blob, k):
    f = io.BytesIO(blob)
    tag, version, count, blocks, dim = struct.unpack("<8s4I", f.read(24))
    assert (tag, version, blocks, dim) == (b"DTANC001", 1, math.ceil(count / 512), 2)
    f.read(40)
    closed = np.empty((blocks, k, 2))
    residuals = [[] for _ in range(k)]
    for i in range(blocks):
        length, = struct.unpack("<I", f.read(4))
        end = f.tell() + length
        header = struct.unpack("<8s5I", f.read(28))
        assert header == (b"DTAN0001", min(512, count - 512*i), 2, k, 3, 5)
        theta = np.frombuffer(f.read(8*k), dtype="<f8")
        assert np.max(abs(theta - np.arange(k)*np.pi/k)) < 1.e-14
        closed[i] = np.frombuffer(f.read(16*k), dtype="<f8").reshape(k, 2)
        for seq in residuals:
            n, = struct.unpack("<I", f.read(4))
            seq.append(np.frombuffer(f.read(8*n), dtype="<f8"))
        assert f.tell() == end
    assert not f.read()
    remaining = np.array([rain.four_point(np.concatenate(seq)) for seq in residuals])
    return (closed.sum(axis=0) + remaining).T**(1/POWERS)


def interpolate(roots, theta):
    k = roots.shape[1]
    angle = theta*k/np.pi
    left = np.floor(angle).astype(int)
    t = angle-left
    linear = (1-t)*roots[:, left] + t*roots[:, (left+1) % k]
    center = np.floor(angle+.5).astype(int)
    u = angle-center
    quadratic = (roots[:, (center-1) % k]*(u*(u-1)/2)
                 + roots[:, center % k]*(1-u*u)
                 + roots[:, (center+1) % k]*(u*(u+1)/2))
    return linear**POWERS, np.maximum(0, quadratic)**POWERS


def evaluate(truth, low, high, linear, quadratic):
    rival = np.repeat(high.max(axis=1)[:, None], high.shape[1], axis=1)
    rival[PAIRS, high.argmax(axis=1)] = np.sort(high, axis=1)[:, -2]
    assert (rival > 0).all() and (truth > 0).all()
    bound = np.maximum(0., 1-low/rival)
    harmonic = np.divide(2*low*high, low+high, out=np.zeros_like(low), where=low+high > 0)
    choices = dict(linear=linear.argmax(axis=1), quad=quadratic.argmax(axis=1),
                   harmonic=harmonic.argmax(axis=1), cert=bound.argmin(axis=1))
    loss = 1-truth/truth.max(axis=1, keepdims=True)
    result = {}
    for rule, choice in choices.items():
        result[rule+"_m3"] = int(choice[0])+1
        result[rule+"_m5"] = int(choice[1])+1
        result[rule+"_actual"] = float(loss[PAIRS, choice].max())
        result[rule+"_bound"] = float(bound[PAIRS, choice].max())
        assert result[rule+"_actual"] <= result[rule+"_bound"]+1.e-10
    return result


def generate(root):
    formal = root / rain.FORMAL
    extra = root / "extensions/results"
    theta = np.array(json.loads((formal / "CONFIG_EXECUTED.json").read_text("utf-8-sig"))["QueryAngles"])
    assert theta.shape == (80,) and np.all((theta >= 0) & (theta < np.pi))
    quant = {b: {r["id"]: r for r in read(extra / f"quant{b}.csv")} for b in (12, 14)}
    histories = read(extra / "decision_analysis.csv")
    assert len(histories) == len({r["id"] for r in histories}) == 417
    for item in histories:
        rid = item["id"]
        p = formal / "records" / rid
        data = read(p / "query_metrics.csv")
        for k in (16, 32):
            blob = (p / f"anchor_W512_K{k}.bin").read_bytes()
            linear, quad = interpolate(anchor_roots(blob, k), theta)
            part = [r for r in data if r["Method"] == "anchor_residual"
                    and r["WindowSamples"] == "512" and r["K"] == str(k)]

            def values(field):
                return np.array([[float(r[field]) for r in part if r["Exponent"] == m]
                                 for m in ("3", "5")])

            np.testing.assert_allclose(values("Theta"), [theta, theta], rtol=0., atol=1.e-13)
            truth, low, high = map(values, ("TruthJ", "LowerJ", "UpperJ"))
            assert (low <= truth).all() and (truth <= high).all()
            for key, ix in GRIDS.items():
                gain = (1+.01*np.cos(2*theta[ix]))**POWERS if key == "gain_cos_1pct" else 1.
                data_row = evaluate(*(a[:, ix]*gain for a in (truth, low, high, linear, quad)))
                yield dict(record=rid, dataset=item["dataset"], group=item["group"],
                           grid=key, K=k, anchor_bytes=len(blob),
                           quant12_bytes=int(quant[12][rid]["quant_bytes"]),
                           quant14_bytes=int(quant[14][rid]["quant_bytes"]), **data_row)


def storage_policies(root, records, output):
    """Choose by bounds and serialized size on the prescribed primary grids."""
    folder = root / "extensions/results"
    tables = {b: {r["id"]: r for r in read(folder / f"quant{b}.csv")} for b in (12, 14)}
    candidates = {
        "decision_vs14": ("Q14", "A16"),
        "decision_vs12": ("Q12", "A16"),
        "joint": ("Q12", "Q14", "A16", "A32"),
    }
    details = []
    primary = {(a["record"], a["K"]): a for a in records if a["grid"] == "primary16"}
    for rid in tables[14]:
        original = root / rain.FORMAL / "records" / rid / "query_metrics.csv"
        costs = read(original)
        item = {"record": rid}
        for k in (16, 32):
            a = primary[rid, k]
            predictions = [r for r in costs if r["Method"] == "anchor_residual"
                           and int(r["K"]) == k and r["WindowSamples"] == "512"]
            assert len(predictions) == 160
            selected = [r for m in ("3", "5")
                        for r in [v for v in predictions if v["Exponent"] == m][:64]]
            assert len(selected) == 128
            item[f"A{k}_cost_bound"] = max(float(r["Certificate"]) for r in selected)
            item[f"A{k}_regret_bound"] = a["cert_bound"]
            item[f"A{k}_bytes"] = a["anchor_bytes"]
        for b in (12, 14):
            a = tables[b][rid]
            item[f"Q{b}_cost_bound"] = max(float(a[f"cert_error{m}"]) for m in (3, 5))
            item[f"Q{b}_regret_bound"] = max(float(a[f"regret_bound{m}"]) for m in (3, 5))
            item[f"Q{b}_bytes"] = int(a["quant_bytes"])
        for task, options in candidates.items():
            eligible = [fmt for fmt in options if item[fmt+"_regret_bound"] <= 0.01
                        and (task != "joint" or item[fmt+"_cost_bound"] <= 0.05)]
            assert eligible
            chosen = min(eligible, key=lambda fmt: item[fmt+"_bytes"])
            item[task+"_choice"] = chosen
            item[task+"_bytes"] = item[chosen+"_bytes"]
        details.append(item)
    assert len(details) == 417
    write(output / "file_choices.csv", details)
    summary = []
    for task, reference in (("decision_vs14", "Q14"), ("decision_vs12", "Q12"), ("joint", "Q14")):
        baseline = sum(r[reference+"_bytes"] for r in details)
        total = sum(r[task+"_bytes"] for r in details)
        counts = {fmt: sum(r[task+"_choice"] == fmt for r in details)
                  for fmt in ("A16", "A32", "Q12", "Q14")}
        summary.append(dict(task=task, reference=reference, reference_bytes=baseline,
                            selected_bytes=total, saving_pct=100*(1-total/baseline), **counts))
    write(output / "file_summary.csv", summary)


def run(root, output):
    out = list(generate(root))
    summary, storage = [], []
    for k in (16, 32):
        for key in GRIDS:
            sample = [a for a in out if a["grid"] == key and a["K"] == k]
            assert len(sample) == 417
            for rule in RULES:
                actual = [a[rule+"_actual"] for a in sample]
                bounds = [a[rule+"_bound"] for a in sample]
                summary.append(dict(K=k, grid=key, rule=rule, n=len(sample),
                                    optimal_both=sum(x <= 1.e-12 for x in actual),
                                    within_one_pct=sum(x <= .01 for x in actual),
                                    certified_one_pct=sum(x <= .01 for x in bounds),
                                    max_regret_pct=100*max(actual), max_bound_pct=100*max(bounds)))
            if key != "primary16":
                continue
            for group in ("all", "historical", "external", "simulation", "external_new_dtu"):
                subset = [a for a in sample if group == "all" or a["dataset"] == group]
                passed = [a for a in subset if a["cert_bound"] <= .01]
                storage.append(dict(K=k, dataset=group, records=len(subset),
                                    pass_decision=len(passed),
                                    pass_smaller12=sum(a["anchor_bytes"] < a["quant12_bytes"] for a in passed),
                                    pass_smaller14=sum(a["anchor_bytes"] < a["quant14_bytes"] for a in passed)))
    output.mkdir(exist_ok=False, parents=True)
    write(output / "choices.csv", out)
    write(output / "comparison_summary.csv", summary)
    write(output / "storage.csv", storage)
    storage_policies(root, out, output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Compare decisions on identical directional archives.")
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    run(args.source.resolve(), args.output.resolve())
