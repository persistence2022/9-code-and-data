"""Compare archive choices for orthogonal tower bending and wind tunnel loads."""

import argparse
import csv
import hashlib
import io
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import h5py
import numpy as np

GRIDS = {"primary16": np.arange(64, 80),
         **{f"offset{j}": np.arange(j, 64, 4) for j in range(4)}}
POWERS = np.array([[3.0], [5.0]])
POWER_ROWS = np.arange(2)
ANCHORS = ("A4", "A8", "A16", "A32")
QUANTIZERS = tuple(f"Q{b}" for b in range(8, 15))
TASKS = {
    "direction": (QUANTIZERS[2:5], None),
    "winner": (QUANTIZERS[2:5], "selected_bound"),
    "direction_extended": (QUANTIZERS, None),
    "winner_extended": (QUANTIZERS, "selected_bound"),
    "all64": (QUANTIZERS, "all64_bound"),
}


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def write(path, rows):
    with path.open("x", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def configure(root):
    global archives, external, theta
    ext = root / "extensions"
    sys.path[:0] = [str(ext / "archive_design"), str(ext / "external_validation")]
    import archives
    import external_check as external
    config = root / "analysis/04_results/formal/CONFIG_EXECUTED.json"
    theta = np.array(json.loads(config.read_text(encoding="utf-8-sig"))["QueryAngles"])
    np.testing.assert_allclose(theta, external.THETA, rtol=0, atol=1e-13)


def jobs(root):
    """Match the channel definitions, screening and normalization of both controls."""
    ext = root / "extensions"
    wind = {(v["series"], v["turbine"]): v
            for v in read(ext / "external_validation/summary.csv")}
    for run in ("unsteady", "steady"):
        path = ext / "wind_data" / (run + "_1.nc")
        with path.open("rb") as f:
            assert hashlib.file_digest(f, "sha256").hexdigest() == external.EXPECTED_SHA256[run]
        with h5py.File(path) as source:
            t = source["Time"][::10]
            for turbine in ("WT1", "WT2", "WT3"):
                v = wind[run, turbine]
                y = external.screen(source["WTsData/" + turbine + "/Tower"], t, {})
                assert y is not None and len(y) == int(v["n"])
                baseline = (v["anchor_bytes"], v["anchor_cost_bound"], v["anchor_regret_bound"],
                            v["quant14_bytes"], v["quant14_cost_bound"], v["quant14_regret_bound"])
                yield ("tunnel", run, run + "_" + turbine, y, baseline)
    paired = {v["id"]: v for v in read(ext / "results/xy_blocks.csv")}
    for v in read(root / "SOURCE_DATA_MAP.csv"):
        if v["Dataset"] == "historical":
            ref = paired[v["RecordID"]]
            baseline = (ref["anchor_bytes"], ref["anc_e"], ref["anc_b"],
                        ref["quant_bytes"], ref["q14_e"], ref["q14_b"])
            data = (root / v["NumericFile"], v["NumericSHA256"], int(v["Samples"]))
            yield ("bending", v["Group"], v["RecordID"], data, baseline)


def load_pair(data):
    path, digest, n = data
    blob = path.read_bytes()
    assert hashlib.sha256(blob).hexdigest() == digest
    f = io.BytesIO(blob)
    header = [f.readline() for _ in range(4)][2].decode("ascii").split("\t")
    assert all("Tower M" + axis in header[i + 49] for i, axis in enumerate("xy"))
    values = np.loadtxt(f, usecols=(0, 49, 50))
    assert len(values) == n and np.isfinite(values).all()
    return values


def support(x, meta, k):
    """Compose anchor costs from the serialized blocks and enclose all queries."""
    angles = np.arange(k) * np.pi / k
    payload = archives.encode_scalar(x, angles, meta)
    values = archives.decode_scalar(payload, angles)
    direct = external.direct(x, angles)
    np.testing.assert_allclose(values, direct, rtol=1e-9, atol=0)
    normals = np.column_stack([np.cos(angles), np.sin(angles)])
    adjacent = np.vstack([normals[1:], -normals[:1]])
    inverse = np.linalg.inv(np.stack([normals, adjacent], axis=1))
    roots = values ** (1 / POWERS)
    scale = roots.max(axis=1, keepdims=True)
    roots = roots / scale
    rhs = np.stack([roots, np.roll(roots, -1, axis=1)], axis=-1)
    vertices = np.einsum("ijk,mik->mij", inverse, rhs)
    assert np.all(abs(vertices @ normals.T) <= roots[:, None, :] + 1e-10)
    p = vertices @ np.array([np.cos(theta), np.sin(theta)])
    q = np.concatenate([-p[:, -1:], p[:, :-1]], axis=1)
    upper = abs(p).max(axis=1)
    lower = np.maximum(0, np.maximum(np.minimum(p, q), -np.maximum(p, q)).max(axis=1))
    guard = 256 * np.spacing(np.maximum(1, upper.max(axis=1, keepdims=True)))
    lo = (np.maximum(0, lower - guard) * scale) ** POWERS
    hi = ((upper + guard) * scale) ** POWERS
    return len(payload), lo, hi


def metrics(lo, hi, truth):
    """Select from intervals alone and compare with direct whole-record counts."""
    assert np.all((lo <= truth) & (truth <= hi) & (truth > 0))
    cost_bound = (hi - lo) / (hi + lo)
    cost_error = abs((2 * lo / (1 + lo / hi)) / truth - 1)
    assert np.all(cost_error <= cost_bound + 1e-11)
    d = dict(all64_bound=cost_bound[:, :64].max(), all64_error=cost_error[:, :64].max())
    for name, idx in GRIDS.items():
        u = hi[:, idx]
        top = np.partition(u, -2, axis=1)
        rival = np.where(u == top[:, -1:], top[:, -2:-1], top[:, -1:])
        bounds = np.maximum(0, 1 - lo[:, idx] / rival)
        local = bounds.argmin(axis=1)
        j = idx[local]
        bound = bounds[POWER_ROWS, local]
        regret = 1 - truth[POWER_ROWS, j] / truth[:, idx].max(axis=1)
        assert np.all(regret <= bound + 1e-11)
        d[name + "_bound"] = bound.max()
        d[name + "_regret"] = regret.max()
        d[name + "_selected_bound"] = cost_bound[POWER_ROWS, j].max()
        d[name + "_selected_error"] = cost_error[POWER_ROWS, j].max()
        d[name + "_m3"] = local[0] + 1
        d[name + "_m5"] = local[1] + 1
    for key in ("bound", "regret", "selected_bound", "selected_error"):
        d[key] = max(d[name + "_" + key] for name in GRIDS)
    return d


def evaluate(job):
    dataset, group, record, data, ref = job
    y = load_pair(data) if dataset == "bending" else data
    origin = y[0, 1:]
    scale = max(1.0, abs(origin).max())
    x = (y[:, 1:] - origin) / scale
    meta = (*origin, scale, y[0, 0], np.median(np.diff(y[:, 0])))
    truth = external.direct(x, theta)
    by_format = {}
    identity = dict(dataset=dataset, group=group, record=record, samples=len(x))
    for fmt in ANCHORS + QUANTIZERS:
        if fmt.startswith("A"):
            size, lo, hi = support(x, meta, int(fmt[1:]))
        else:
            decoded, size, eps, tv = archives.quantize(x, int(fmt[1:]), meta)
            lo, hi = archives.intervals(decoded, theta, eps, tv)
        result = metrics(lo, hi, truth)
        by_format[fmt] = dict(**identity, format=fmt, bytes=size, **result)
    for i, fmt in ((0, "A32"), (3, "Q14")):
        entry = by_format[fmt]
        assert entry["bytes"] == int(ref[i])
        np.testing.assert_allclose([entry["all64_bound"], entry["primary16_bound"]],
                                   np.array(ref[i + 1:i + 3], float), rtol=0, atol=1e-9)
    selected = []
    for service, (quantizers, extra) in TASKS.items():
        for menu in ("quantized", "combined"):
            options = quantizers + (ANCHORS if menu == "combined" else ())
            eligible = [r for f, r in by_format.items() if f in options
                        and r["bound"] <= 0.01
                        and (extra is None or r[extra] <= 0.05)]
            best = min(eligible, key=lambda r: (r["bytes"], r["format"].startswith("A")),
                       default={})
            keys = ("format", "bytes", "bound", "regret", "selected_bound",
                    "selected_error", "all64_bound", "all64_error")
            selected.append(dict(**identity, service=service, menu=menu,
                                 **{key: best.get(key) for key in keys}))
    return list(by_format.values()), selected


def totals(choices):
    result = []
    for dataset in ("bending", "tunnel", "steady", "unsteady"):
        data = [r for r in choices if dataset in (r["dataset"], r["group"])]
        for task in TASKS:
            selected = [r for r in data if r["service"] == task]
            quant, mixed = [{r["record"]: r for r in selected
                             if r["menu"] == menu and r["format"]}
                            for menu in ("quantized", "combined")]
            paired = sorted(quant.keys() & mixed.keys())
            q, m = [sum(table[k]["bytes"] for k in paired) for table in (quant, mixed)]
            result.append(dict(dataset=dataset, service=task, records=len(selected) // 2,
                               quantized_feasible=len(quant), combined_feasible=len(mixed),
                               quantized_total=sum(r["bytes"] for r in quant.values()),
                               combined_total=sum(r["bytes"] for r in mixed.values()),
                               matched=len(paired), quantized_bytes=q, combined_bytes=m,
                               saving_pct=100 * (q - m) / q if q else None,
                               smaller=sum(mixed[k]["bytes"] < quant[k]["bytes"] for k in paired)))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--workers", type=int, default=4)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    configure(args.root)
    formats, choices = [], []
    with ProcessPoolExecutor(args.workers, initializer=configure, initargs=(args.root,)) as pool:
        for batch, subset in pool.map(evaluate, jobs(args.root)):
            formats.extend(batch)
            choices.extend(subset)
    assert len(formats) == 348 * 11 and len(choices) == 348 * 2 * len(TASKS)
    write(args.output / "formats.csv", formats)
    write(args.output / "choices.csv", choices)
    write(args.output / "summary.csv", totals(choices))


if __name__ == "__main__":
    main()
