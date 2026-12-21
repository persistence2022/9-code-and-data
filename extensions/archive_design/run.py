"""Compare archives at fixed decision requirements, then freeze the selected format."""

import argparse
import csv
import json
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

from archives import decode_scalar, encode_scalar, intervals, quantize, read_record
from constructions import finite_identities, polygon_cases


GRIDS = {"primary16": np.arange(64, 80),
         **{f"offset{i}": np.arange(i, 64, 4) for i in range(4)}}
ANCHORS = ("A4", "A8", "A16", "A32")
QUANTIZERS = tuple(f"Q{b}" for b in range(8, 15))
FORMATS = ANCHORS + QUANTIZERS
DECISION = 0.01
PREDICTION = 0.05
MENUS = {
    "fixed12": (("Q12",), 1, False),
    "binary": (("Q12", "A16"), 1, False),
    "binary_five": (("Q12", "A16"), 5, False),
    "expanded": (ANCHORS + ("Q12",), 1, False),
    "expanded_five": (ANCHORS + ("Q12",), 5, False),
    "combined": (ANCHORS + ("Q10", "Q11", "Q12"), 1, False),
    "combined_five": (ANCHORS + ("Q10", "Q11", "Q12"), 5, False),
    "quantized": (("Q10", "Q11", "Q12"), 1, False),
    "quantized_five": (("Q10", "Q11", "Q12"), 5, False),
    "quant11_12": (("Q11", "Q12"), 1, False),
    "quant8_12": (QUANTIZERS[:5], 1, False),
    "anchors4_16": (ANCHORS[:3] + ("Q12",), 1, False),
    "anchors4_16_quant8_12": (ANCHORS[:3] + QUANTIZERS[:5], 1, False),
    "joint_quant": (QUANTIZERS[-3:], 1, True),
    "joint": (("Q12", "Q14", "A16", "A32"), 1, True),
}


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def write(path, rows):
    with path.open("x", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)


def evaluate(size, lo, hi, truth):
    """Select separately for each exponent, then report the worse result."""
    assert np.all((lo <= truth) & (truth <= hi) & (truth > 0))
    result = {"bytes": size, "cost_bound": ((hi-lo)/(hi+lo))[:, :64].max()}
    for name, idx in GRIDS.items():
        upper = hi[:, idx]
        rivals = np.repeat(upper.max(axis=1)[:, None], len(idx), axis=1)
        m = np.arange(2)
        rivals[m, upper.argmax(axis=1)] = np.sort(upper, axis=1)[:, -2]
        bounds = np.maximum(0., 1.-lo[:, idx]/rivals)
        j = bounds.argmin(axis=1)
        loss = 1.-truth[m, idx[j]]/truth[:, idx].max(axis=1)
        assert np.all(loss <= bounds[m, j]+1e-11)
        result[name+"_bound"] = bounds[m, j].max()
        result[name+"_actual"] = loss.max()
    return result


def select(menu, scores):
    formats, count, joint = MENUS[menu]
    required = list(GRIDS)[:count]
    feasible = [fmt for fmt in formats
                if all(scores[fmt][key+"_bound"] <= DECISION for key in required)
                and (not joint or scores[fmt]["cost_bound"] <= PREDICTION)]
    return min(feasible, key=lambda fmt: (scores[fmt]["bytes"], fmt.startswith("A")))


def record_results(task):
    formal, theta, ref, dataset = task
    record = ref["record"]
    folder = formal / "records" / record
    x, meta = read_record(folder / "raw.bin")
    data = read(folder / "query_metrics.csv")
    identity = dict(record=record, dataset=dataset, samples=len(x))
    scores = {}
    truth = None
    for fmt in ANCHORS:
        subset = [v for v in data if v["Method"] == "anchor_residual"
                  and v["WindowSamples"] == "512" and v["K"] == fmt[1:]]

        def values(field):
            return np.array([[float(r[field]) for r in subset if r["Exponent"] == power]
                             for power in ("3", "5")])

        np.testing.assert_allclose(values("Theta"), [theta, theta], atol=1e-13, rtol=0.)
        if truth is None:
            truth = values("TruthJ")
        else:
            np.testing.assert_array_equal(values("TruthJ"), truth)
        size = (folder / f"anchor_W512_K{fmt[1:]}.bin").stat().st_size
        scores[fmt] = evaluate(size, values("LowerJ"), values("UpperJ"), truth)
    for fmt in QUANTIZERS:
        y, size, eps, variation = quantize(x, int(fmt[1:]), meta)
        low, high = intervals(y, theta, eps, variation)
        scores[fmt] = evaluate(size, low, high, truth)
    for fmt in ("A16", "A32", "Q12", "Q14"):
        assert int(ref[fmt+"_bytes"]) == scores[fmt]["bytes"]
        assert abs(float(ref[fmt+"_regret_bound"])-scores[fmt]["primary16_bound"]) < 1e-9
        assert abs(float(ref[fmt+"_cost_bound"])-scores[fmt]["cost_bound"]) < 1e-9
    files = [dict(**identity, format=fmt, **stats) for fmt, stats in scores.items()]
    selected = []
    for menu in MENUS:
        choice = select(menu, scores)
        if menu in ("binary", "joint"):
            key = "decision_vs12_choice" if menu == "binary" else "joint_choice"
            assert ref[key] == choice
        selected.append(dict(**identity, menu=menu, choice=choice,
                             reference_bytes=scores["Q12"]["bytes"], **scores[choice]))

    angles = theta[64:]
    encoded = encode_scalar(x, angles, meta)
    decoded = decode_scalar(encoded, angles)
    direct = truth[:, 64:]
    ordinary = encode_scalar(x, np.arange(16)*np.pi/16, meta)
    scalar = dict(**identity, aligned_bytes=len(encoded), Q12_bytes=scores["Q12"]["bytes"],
                  aligned_or_Q12=min(len(encoded), scores["Q12"]["bytes"]),
                  aligned_max_relative=np.max(abs(decoded/direct-1)),
                  different_choice=int(np.any(decoded.argmax(axis=1) != direct.argmax(axis=1))),
                  unrotated_byte_difference=len(ordinary)-scores["A16"]["bytes"])
    return files, selected, scalar


def summaries(selected):
    result = []
    datasets = ["all"] + sorted({r["dataset"] for r in selected})
    for menu, (formats, count, joint) in MENUS.items():
        for ds in datasets:
            rows = [r for r in selected if r["menu"] == menu and ds in ("all", r["dataset"])]
            size = sum(r["bytes"] for r in rows)
            ref = sum(r["reference_bytes"] for r in rows)
            row = dict(menu=menu, dataset=ds, formats=" ".join(formats), grids_required=count,
                       require_cost=int(joint), records=len(rows), bytes=size,
                       Q12_bytes=ref, saving_vs_Q12_pct=100*(1-size/ref))
            for fmt in FORMATS:
                row[fmt] = sum(r["choice"] == fmt for r in rows)
            for key, label in (("bound", "certified"), ("actual", "attained")):
                a = np.array([[r[g+"_"+key] for g in GRIDS] for r in rows])
                for j, grid in enumerate(GRIDS):
                    row[grid+"_"+label] = np.count_nonzero(a[:, j] <= DECISION)
                row["all_five_"+label] = np.count_nonzero(a.max(axis=1) <= DECISION)
                row["max_"+key] = a.max()
            result.append(row)
    return result


def matched(summary):
    """Compare nested format sets under identical grid requirements."""
    rows = []
    by_key = {(r["menu"], r["dataset"]): r for r in summary}
    for r in summary:
        if r["menu"] not in ("combined", "combined_five"):
            continue
        baseline = "quantized" if r["grids_required"] == 1 else "quantized_five"
        q = by_key[baseline, r["dataset"]]
        saving = q["bytes"] - r["bytes"]
        rows.append(dict(dataset=r["dataset"], grids_required=r["grids_required"],
                         records=r["records"], quantized_bytes=q["bytes"],
                         combined_bytes=r["bytes"], saved_bytes=saving,
                         saving_vs_quantized_pct=100*saving/q["bytes"],
                         quantized_all_five_certified=q["all_five_certified"],
                         combined_all_five_certified=r["all_five_certified"],
                         quantized_all_five_attained=q["all_five_attained"],
                         combined_all_five_attained=r["all_five_attained"],
                         quantized_max_actual=q["max_actual"],
                         combined_max_actual=r["max_actual"]))
    return rows


def by_format(files):
    result = []
    for fmt in FORMATS:
        rows = [r for r in files if r["format"] == fmt]
        result.append(dict(
            format=fmt, records=len(rows), bytes=sum(r["bytes"] for r in rows),
            primary_certified=sum(r["primary16_bound"] <= DECISION for r in rows),
            primary_max_bound=max(r["primary16_bound"] for r in rows),
            joint_certified=sum(r["primary16_bound"] <= DECISION and r["cost_bound"] <= PREDICTION
                                for r in rows),
            all_five_certified=sum(all(r[g+"_bound"] <= DECISION for g in GRIDS) for r in rows)))
    return result


def mixed_rules(path):
    rows = []
    rules = ("mixed", "quad", "cert", "linear", "harmonic")
    for r in read(path):
        if r["grid"] != "common64" or r["K"] != "16":
            continue
        switch = float(r["quad_bound"]) > DECISION >= float(r["cert_bound"])
        row = dict(record=r["record"], dataset=r["dataset"], switch=int(switch))
        for name in rules:
            source = ("cert" if switch else "quad") if name == "mixed" else name
            for metric in ("actual", "bound"):
                row[name+"_"+metric] = float(r[source+"_"+metric])
        rows.append(row)
    summary = []
    for name in rules:
        actual = np.array([r[name+"_actual"] for r in rows])
        bound = np.array([r[name+"_bound"] for r in rows])
        summary.append(dict(rule=name, records=len(rows), optimal=np.count_nonzero(actual <= 1e-12),
                            certified=np.count_nonzero(bound <= DECISION),
                            attained=np.count_nonzero(actual <= DECISION), max_actual=actual.max()))
    return rows, summary


def run(root, out, workers):
    formal = root / "analysis/04_results/formal"
    rules = root / "extensions/results/direction_rules"
    config = json.loads((formal / "CONFIG_EXECUTED.json").read_text(encoding="utf-8-sig"))
    theta = np.asarray(config["QueryAngles"])
    assert theta.shape == (80,)
    refs = read(rules / "file_choices.csv")
    mixed, comparison = mixed_rules(rules / "choices.csv")
    groups = {r["record"]: r["dataset"] for r in mixed}
    assert len(refs) == len(mixed) == len(groups) == 417
    assert set(groups) == {r["record"] for r in refs}
    if out.exists() and (not out.is_dir() or any(out.iterdir())):
        raise FileExistsError("Choose a new or empty output directory.")
    out.mkdir(parents=True, exist_ok=True)
    tasks = [(formal, theta, r, groups[r["record"]]) for r in refs]
    files, selected, scalar = [], [], []
    with ProcessPoolExecutor(max_workers=workers) as pool:
        for formats, choices, aligned in pool.map(record_results, tasks):
            files.extend(formats)
            selected.extend(choices)
            scalar.append(aligned)
    write(out / "formats.csv", files)
    write(out / "format_summary.csv", by_format(files))
    write(out / "selections.csv", selected)
    summary = summaries(selected)
    write(out / "selection_summary.csv", summary)
    write(out / "matched.csv", matched(summary))
    write(out / "aligned_scalar.csv", scalar)
    write(out / "mixed.csv", mixed)
    write(out / "mixed_summary.csv", comparison)
    write(out / "finite_joins.csv", finite_identities())
    write(out / "polygon.csv", polygon_cases())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Merged Code_and_Data directory")
    parser.add_argument("output", type=Path, help="New or empty output directory")
    parser.add_argument("--workers", type=int, default=4, help="Number of record workers")
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run without Python optimization to retain numerical assertions.")
    run(args.root, args.output, args.workers)
