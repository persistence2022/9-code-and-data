"""Archive decisions at fixed directions and after a measured continuation."""

import argparse
import csv
import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np


POWER = np.array([[3.0], [5.0]])
ROW = np.arange(2)
GRIDS = {"primary16": np.arange(64, 80),
         **{f"offset{j}": np.arange(j, 64, 4) for j in range(4)}}
ANCHORS = ("A4", "A8", "A16", "A32")
QUANT = ("Q10", "Q11", "Q12")
WIDE = tuple(f"Q{i}" for i in range(8, 15))
DECISION = 0.01
COST = 0.05
BLOCK = 512
MENUS = ("quant", "mixed")
FRACTIONS = (0.25, 0.5, 0.75)


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def write(path, rows):
    with path.open("x", encoding="utf-8", newline="") as f:
        table = csv.DictWriter(f, fieldnames=rows[0])
        table.writeheader()
        table.writerows(rows)


def load_metrics(folder, theta):
    """Read the full-record direct costs and intervals in dictionary order."""
    tables = defaultdict(list)
    for row in read(folder / "query_metrics.csv"):
        if row["WindowSamples"] == "512" and row["Method"] == "anchor_residual":
            tables["A"+row["K"], row["Exponent"]].append(row)
    result = {}
    for name in ANCHORS:
        def matrix(field):
            return np.array([[float(r[field]) for r in tables[name, m]] for m in ("3", "5")])

        np.testing.assert_allclose(matrix("Theta"), [theta, theta], rtol=0, atol=1e-13)
        lo, hi = matrix("LowerJ"), matrix("UpperJ")
        if not result:
            truth = matrix("TruthJ")
        np.testing.assert_array_equal(matrix("TruthJ"), truth)
        assert np.all((lo <= truth) & (truth <= hi) & (truth > 0))
        result[name] = lo, hi
    return truth, result


def four_point(x):
    closed, residual = archives.reduce_block(x)
    return np.asarray(closed) + 0.5*(abs(np.diff(residual))**POWER).sum(axis=1)


def project(x, theta):
    return np.asarray([four_point(archives.projection(x, a)) for a in theta]).T


def anchor_state(folder, k, n):
    """Read the first n samples, ending on a block boundary or at the record end."""
    with (folder / f"anchor_W512_K{k}.bin").open("rb") as f:
        tag, layout, total, blocks, dim, *_ = archives.HEADER.unpack(f.read(64))
        assert (tag, layout, blocks, dim) == (b"DTANC001", 1, math.ceil(total/BLOCK), 2)
        assert n == total or (0 < n < total and n % BLOCK == 0)
        cost = np.zeros((k, 2))
        streams = [[] for _ in range(k)]
        for start in range(0, n, BLOCK):
            length, = struct.unpack("<I", f.read(4))
            end = f.tell() + length
            header = archives.ANCHOR.unpack(f.read(archives.ANCHOR.size))
            assert header == (b"DTAN0001", min(BLOCK, n-start), 2, k, 3, 5)
            angle = np.frombuffer(f.read(8*k), "<f8")
            assert np.max(abs(angle - np.arange(k)*np.pi/k)) < 1e-14
            cost += np.frombuffer(f.read(16*k), "<f8").reshape(k, 2)
            for seq in streams:
                count, = struct.unpack("<I", f.read(4))
                seq.append(np.frombuffer(f.read(8*count), "<f8"))
            assert f.tell() == end
        size = f.tell()
        if n == total:
            assert f.read(1) == b""
    residual = [np.concatenate(seq) for seq in streams]
    assert size == 64 + math.ceil(n/BLOCK)*(32+28*k) + 8*sum(map(len, residual))
    return size, (cost.T, residual, angle)


def roots(state, suffix):
    closed, residual, angles = state
    rest = [four_point(np.concatenate((s, archives.projection(suffix, a))))
            for s, a in zip(residual, angles)]
    return (closed + np.asarray(rest).T)**(1/POWER)


def support(state, suffix, theta):
    """Evaluate support extrema on a regular projective grid in scaled coordinates."""
    radius = roots(state, suffix)
    scale = radius.max(axis=1, keepdims=True)
    assert np.all(scale > 0)
    radius = radius/scale
    angle = state[2]
    h = np.pi/len(angle)
    axes = np.column_stack((np.cos(angle), np.sin(angle)))
    tangent = np.column_stack((-np.sin(angle), np.cos(angle)))
    distance = (np.roll(radius, -1, axis=1)-radius*math.cos(h))/math.sin(h)
    vertices = radius[:, :, None]*axes + distance[:, :, None]*tangent
    assert np.all(abs(vertices @ axes.T) <= radius[:, None, :] + 1e-10)
    p = vertices @ np.array([np.cos(theta), np.sin(theta)])
    q = np.concatenate((-p[:, -1:], p[:, :-1]), axis=1)
    lo = np.where(p*q <= 0, 0., np.minimum(abs(p), abs(q))).max(axis=1)
    hi = abs(p).max(axis=1)
    guard = 256*np.spacing(np.maximum(1., hi.max(axis=1, keepdims=True)))
    return (np.maximum(lo-guard, 0)*scale)**POWER, ((hi+guard)*scale)**POWER


def quantized(state, suffix, theta):
    decoded, _, eps, variation = state
    center = project(np.vstack((decoded, suffix)), theta)**(1/POWER)
    radius = ((2*eps)**(POWER-1)*variation/2)**(1/POWER)
    return np.maximum(0., center-radius)**POWER, (center+radius)**POWER


def bounds(lo, hi):
    """One rival maximum per candidate, excluding the candidate itself."""
    order = np.sort(hi, axis=1)
    rival = np.where(hi == order[:, -1:], order[:, -2:-1], order[:, -1:])
    return np.maximum(0., 1 - np.divide(lo, rival, out=np.ones_like(lo), where=rival > 0))


def decide(interval):
    lower, upper = interval
    assert np.all((0 <= lower) & (lower <= upper))
    decisions = {}
    for name, idx in GRIDS.items():
        b = bounds(lower[:, idx], upper[:, idx])
        j = b.argmin(axis=1)
        decisions[name] = (idx[j], b[ROW, j])
    return decisions


def evaluate(interval, truth):
    """Use full counts only after the interval rule has chosen both directions."""
    decisions = decide(interval)
    lo, hi = interval
    assert np.all((lo <= truth*(1+1e-10)) & (truth <= hi*(1+1e-10)) & (truth > 0))
    rows = []
    for grid, (j, bound) in decisions.items():
        l, u, target = lo[ROW, j], hi[ROW, j], truth[ROW, j]
        peak = truth[:, GRIDS[grid]].max(axis=1)
        regret = 1-target/peak
        ratio = l/u
        cost_bound = (1-ratio)/(1+ratio)
        estimate = 2*l/(1+ratio)
        error = abs(estimate/target-1)
        envelope = hi[:, GRIDS[grid]].max(axis=1)
        assert np.all((l <= target*(1+1e-10)) & (target <= peak) & (peak <= envelope*(1+1e-10)))
        dual_estimate = 2*l/(1+l/envelope)
        dual_bound = (1-l/envelope)/(1+l/envelope)
        dual_actual = np.maximum(abs(dual_estimate/target-1), abs(dual_estimate/peak-1))
        assert np.allclose(dual_bound, np.maximum(cost_bound, bound/(2-bound)), rtol=0, atol=1e-14)
        assert np.all(dual_actual <= dual_bound+1e-10)
        assert np.all(regret <= bound+1e-10) and np.all(error <= cost_bound+1e-10)
        for r, m in enumerate((3, 5)):
            rows.append(dict(grid=grid, power=m, angle_index=j[r]+1, regret_bound=bound[r],
                             regret=regret[r], cost_bound=cost_bound[r], cost_error=error[r],
                             selected_cost=target[r], peak_cost=peak[r], lower=l[r], upper=u[r],
                             grid_upper=envelope[r], dual_estimate=dual_estimate[r],
                             dual_bound=dual_bound[r], dual_actual=dual_actual[r]))
    return rows


def directions(folder, theta, truth, interval, ref, identity):
    """Compare five rules for 32 anchors and 64 candidates."""
    _, state = anchor_state(folder, 32, identity["samples"])
    strongest = roots(state, np.empty((0, 2))).argmax(axis=1)
    anchor = state[2][strongest]
    nearest = abs(np.sin(theta[None, :64]-anchor[:, None])).argmin(axis=1)
    assert np.array_equal(nearest, 2*strongest)
    lower, upper = interval
    b = bounds(lower[:, :64], upper[:, :64])
    choices = {"nearest": nearest}
    for rule in ("cert", "quad", "harmonic", "linear"):
        choices[rule] = np.asarray([int(ref[f"{rule}_m{m}"])-1 for m in (3, 5)])
    assert np.array_equal(choices["cert"], b.argmin(axis=1))
    for rule, j in choices.items():
        regret = 1-truth[ROW, j]/truth[:, :64].max(axis=1)
        bound = b[ROW, j]
        assert np.all(regret <= bound+1e-10)
        if rule != "nearest":
            assert abs(regret.max()-float(ref[rule+"_actual"])) < 1e-12
            assert abs(bound.max()-float(ref[rule+"_bound"])) < 1e-12
        yield dict(**identity, rule=rule, i3=j[0]+1, i5=j[1]+1, regret=regret.max(),
                   bound=bound.max())


def choose(sizes, menu):
    """Minimize bytes among eligible formats with quantization first on ties."""
    candidates = [f for f in sizes if menu == "mixed" or f.startswith("Q")]
    return min(candidates, key=lambda f: (sizes[f], f.startswith("A")))


def complete(formats, x, meta, theta, truth, intervals, identity):
    """Select files for the five decisions, then add a 64-direction cost constraint."""
    sizes = {f: int(r["bytes"]) for f, r in formats.items()
             if all(float(r[g+"_bound"]) <= DECISION for g in GRIDS)}
    decision = {f: sizes[f] for f in QUANT + ANCHORS if f in sizes}
    joint = {f: sizes[f] for f in WIDE + ANCHORS
             if f in sizes and float(formats[f]["cost_bound"]) <= COST}
    for menu in MENUS:
        fmt, combined = choose(decision, menu), choose(joint, menu)
        r = formats[fmt]
        if fmt not in intervals:
            state = archives.quantize(x, int(fmt[1:]), meta)
            assert state[1] == sizes[fmt]
            intervals[fmt] = quantized(state, x[:0], theta)
        lo, hi = intervals[fmt]
        cost64 = ((hi-lo)/(hi+lo))[:, :64].max()
        assert abs(cost64-float(r["cost_bound"])) < 1e-9
        selected = evaluate(intervals[fmt], truth)
        for g in GRIDS:
            rows = [row for row in selected if row["grid"] == g]
            assert abs(max(v["regret_bound"] for v in rows)-float(r[g+"_bound"])) < 1e-9
            assert abs(max(v["regret"] for v in rows)-float(r[g+"_actual"])) < 1e-9
        info = dict(**identity, menu=menu, fmt=fmt)
        storage = dict(**info, bytes=decision[fmt], bound64=cost64,
                       joint_fmt=combined, joint_bytes=joint[combined])
        yield storage, [dict(**info, **row) for row in selected]


def encode_prefix(folder, left, meta, theta):
    """Screen all prefix archives using only their five sets of interval bounds."""
    states, sizes, prior = {}, {}, {}
    for fmt in QUANT + ANCHORS:
        k = int(fmt[1:])
        if fmt.startswith("A"):
            size, state = anchor_state(folder, k, len(left))
            interval = support(state, left[:0], theta)
        else:
            state = archives.quantize(left, k, meta)
            size = state[1]
            interval = quantized(state, left[:0], theta)
        choices = decide(interval)
        b = max(pair[1].max() for pair in choices.values())
        if b <= DECISION:
            states[fmt], sizes[fmt], prior[fmt] = state, size, b
    selected = {}
    for menu in MENUS:
        fmt = choose(sizes, menu)
        selected[menu] = fmt, sizes[fmt], prior[fmt], states[fmt]
    return selected


def continue_record(folder, x, meta, theta, truth, intervals, identity):
    for fraction in FRACTIONS:
        n = BLOCK*max(1, math.floor(fraction*len(x)/BLOCK))
        assert n < len(x)
        selected = encode_prefix(folder, x[:n], meta, theta)
        prefix_truth = project(x[:n], theta)
        right = x[n:]
        cache = {}
        for menu, (fmt, size, prior, state) in selected.items():
            if fmt not in cache:
                if fmt.startswith("A"):
                    before = support(state, right[:0], theta)
                    interval = support(state, right, theta)
                    np.testing.assert_allclose(interval, intervals[fmt], rtol=1e-7, atol=1e-11)
                else:
                    before = quantized(state, right[:0], theta)
                    interval = quantized(state, right, theta)
                initial = evaluate(before, prefix_truth)
                assert max(v["regret_bound"] for v in initial) == prior
                cache[fmt] = max(v["regret"] for v in initial), evaluate(interval, truth)
            initial_regret, rows = cache[fmt]
            worst = max(rows, key=lambda r: r["regret"])
            yield dict(**identity, fraction=fraction, prefix_samples=n, menu=menu, fmt=fmt,
                       prefix_bytes=size, prefix_bound=prior, prefix_regret=initial_regret,
                       post_bound=max(v["regret_bound"] for v in rows),
                       post_regret=worst["regret"], worst_grid=worst["grid"],
                       worst_power=worst["power"],
                       post_cost_bound=max(v["cost_bound"] for v in rows),
                       post_cost_error=max(v["cost_error"] for v in rows))


def summaries(out, rules, storage, choices, prefixes):
    by_rule, by_menu, by_cut = [], [], []
    for name in sorted({r["rule"] for r in rules}):
        s = [r for r in rules if r["rule"] == name]
        by_rule.append(dict(rule=name, records=len(s),
                            optimal=sum(r["regret"] <= 1e-12 for r in s),
                            certified=sum(r["bound"] <= DECISION for r in s),
                            worst_regret=max(r["regret"] for r in s),
                            worst_bound=max(r["bound"] for r in s)))
    for menu in MENUS:
        records = [r for r in storage if r["menu"] == menu]
        w = [r for r in choices if r["menu"] == menu]
        by_menu.append(dict(menu=menu, records=len(records),
                            bytes=sum(r["bytes"] for r in records), choices=len(w),
                            winner_pass=sum(r["cost_bound"] <= COST and
                                            r["regret_bound"] <= DECISION for r in w),
                            worst_winner_bound=max(r["cost_bound"] for r in w),
                            worst_winner_error=max(r["cost_error"] for r in w),
                            worst_dual_bound=max(r["dual_bound"] for r in w),
                            worst_dual_actual=max(r["dual_actual"] for r in w),
                            pass64=sum(r["bound64"] <= COST for r in records),
                            joint_anchors=sum(r["joint_fmt"].startswith("A") for r in records),
                            joint_bytes=sum(r["joint_bytes"] for r in records)))
        for f in FRACTIONS:
            s = [r for r in prefixes if r["menu"] == menu and r["fraction"] == f]
            by_cut.append(dict(menu=menu, fraction=f, records=len(s),
                               prefix_bytes=sum(r["prefix_bytes"] for r in s),
                               prefix_anchors=sum(r["fmt"].startswith("A") for r in s),
                               prefix_pass=sum(r["prefix_bound"] <= DECISION for r in s),
                               certified=sum(r["post_bound"] <= DECISION for r in s),
                               attained=sum(r["post_regret"] <= DECISION for r in s),
                               worst_bound=max(r["post_bound"] for r in s),
                               worst_regret=max(r["post_regret"] for r in s)))
    write(out/"direction_summary.csv", by_rule)
    write(out/"storage_summary.csv", by_menu)
    write(out/"prefix_summary.csv", by_cut)


def depth_comparison(formats, out):
    """Separate the bit-depth effect from the all-direction cost requirement."""
    summary = []
    for depths in (QUANT, WIDE):
        for require_all in (False, True):
            paired = []
            for record in formats.values():
                feasible = {f: int(record[f]["bytes"]) for f in depths + ANCHORS
                            if all(float(record[f][g+"_bound"]) <= DECISION for g in GRIDS)
                            and (not require_all or float(record[f]["cost_bound"]) <= COST)}
                if any(f in feasible for f in depths):
                    paired.append([feasible[choose(feasible, menu)] for menu in MENUS])
                else:
                    assert not feasible
            q, mixed = map(sum, zip(*paired))
            summary.append(dict(bits=depths[0]+"-"+depths[-1], require_all64=int(require_all),
                                paired=len(paired), quantized_bytes=q, mixed_bytes=mixed,
                                saving_pct=100*(q-mixed)/q))
    write(out/"depths.csv", summary)


def run(root, out):
    formal = root/"analysis/04_results/formal"
    extra = root/"extensions"
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise ValueError("Supply an empty output directory.")
    config = json.loads((formal/"CONFIG_EXECUTED.json").read_text(encoding="utf-8-sig"))
    theta = np.asarray(config["QueryAngles"])
    assert theta.shape == (80,)
    ref = {r["record"]: r for r in read(extra/"results/direction_rules/choices.csv")
           if r["grid"] == "common64" and r["K"] == "32"}
    formats = defaultdict(dict)
    for row in read(extra/"archive_design/results/formats.csv"):
        formats[row["record"]][row["format"]] = row
    assert len(formats) == 417 and formats.keys() == ref.keys()
    depth_comparison(formats, out)
    rules, storage, choices, prefixes = [], [], [], []
    for rid, rows in sorted(formats.items()):
        assert set(rows) == set(ANCHORS + WIDE)
        folder = formal/"records"/rid
        x, meta = archives.read_record(folder/"raw.bin")
        dataset = ref[rid]["dataset"]
        assert all(r["dataset"] == dataset and int(r["samples"]) == len(x) for r in rows.values())
        identity = dict(record=rid, dataset=dataset, samples=len(x))
        truth, intervals = load_metrics(folder, theta)
        rules.extend(directions(folder, theta, truth, intervals["A32"], ref[rid], identity))
        for metadata, selected in complete(rows, x, meta, theta, truth, intervals, identity):
            storage.append(metadata)
            choices.extend(selected)
        if dataset == "external":
            prefixes.extend(continue_record(folder, x, meta, theta, truth, intervals, identity))
    assert (len(rules), len(storage), len(choices), len(prefixes)) == (2085, 834, 8340, 432)
    write(out/"directions.csv", rules)
    write(out/"storage.csv", storage)
    write(out/"choices.csv", choices)
    write(out/"prefixes.csv", prefixes)
    summaries(out, rules, storage, choices, prefixes)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Directory containing analysis and extensions")
    parser.add_argument("output", type=Path, help="New or empty result directory")
    args = parser.parse_args()
    sys.path.insert(0, str(args.root.resolve()/"extensions/archive_design"))
    import archives

    run(args.root, args.output)
