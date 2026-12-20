import argparse
import hashlib
import json
import platform
from pathlib import Path
from statistics import median
from struct import pack
from time import perf_counter_ns

import warm_queries as w
import h5py
import numpy as np
from external_validation import external_check as wind

OPERATIONS = dict(anchor=w.anchor_query, quant14=w.quant_query, raw=w.raw_query)
BATCHES = (wind.THETA[:1], wind.THETA[64:], wind.THETA)


def encode_anchor(x, origin, scale, dt):
    W, K = w.W, w.K
    nb = (len(x) + W - 1) // W
    data = bytearray(pack("<8s4I4d8x", b"DTANC001", 1, len(x), nb, 2, *origin, scale, dt))
    for start in range(0, len(x), W):
        part = x[start:start+W]
        states = [wind.reduce_open(wind.project(part, t), False) for t in w.ANG]
        body = bytearray(pack("<8s5I", b"DTAN0001", len(part), 2, K, 3, 5))
        body.extend(w.ANG.astype("<f8").tobytes())
        body.extend(np.array([cost for cost, _ in states], dtype="<f8").tobytes())
        for _, trace in states:
            body.extend(pack("<I", len(trace)))
            body.extend(trace.tobytes())
        data.extend(pack("<I", len(body)))
        data.extend(body)
    return bytes(data)


def prepare(y, record):
    origin = y[0, 1:]
    scale = max(1., abs(origin).max())
    step = np.median(np.diff(y[:, 0]))
    x = (y[:, 1:] - origin) / scale
    a = encode_anchor(x, origin, scale, step)
    q = w.encode_quant(x, origin, scale, step)
    assert len(a) == int(record["anchor_bytes"])
    assert len(q) == int(record["quant14_bytes"])
    return dict(anchor=w.read_anchors(a), quant14=w.read_quant(q), raw=x)


def validate(state, full, reference):
    truth = full["raw"][0]
    assert (truth > 0).all()
    assert np.max(abs(truth / wind.direct(state["raw"], wind.THETA) - 1)) < 1e-8
    for method in ("anchor", "quant14"):
        lo, hi = full[method]
        assert ((lo <= truth) & (truth <= hi)).all()
        cost, bound, choice = w.assess((lo, hi))
        regret = 1 - truth[np.arange(2), 64+choice] / truth[:, 64:].max(axis=1)
        assert (regret <= bound + 1e-12).all()
        for i, m in enumerate((3, 5)):
            row = reference[method, m]
            assert int(row["choice_zero_based"]) == choice[i]
            for key, values in (("cost_bound", cost), ("regret_bound", bound),
                                ("observed_regret", regret)):
                assert abs(float(row[key]) - values[i]) < 1e-8


def benchmark(case, idx, state, batch, reference, times):
    desc = dict(**case, Q=len(batch))
    warm = {name: op(state[name], batch) for name, op in OPERATIONS.items()}
    if len(batch) == 80:
        validate(state, warm, reference)
    elapsed = {name: [] for name in w.METHODS}
    for r in range(6):
        for p, name in enumerate(w.ORDERS[(idx+r) % 6]):
            operation, data = OPERATIONS[name], state[name]
            start = perf_counter_ns()
            result = operation(data, batch)
            dt = perf_counter_ns() - start
            elapsed[name].append(dt / 1e6)
            times.append(dict(**desc, Rep=r+1, Position=p+1, Method=name, Nanoseconds=dt))
            assert all(np.array_equal(a, b) for a, b in zip(result, warm[name]))
            del result
    a, q, raw = [median(elapsed[name]) for name in w.METHODS]
    return dict(**desc, Anchor_ms=a, Quant14_ms=q, Raw_ms=raw,
                AnchorOverQuant=a/q, AnchorOverRaw=a/raw)


def run(cache, out):
    tables = Path(__file__).resolve().parent / "external_validation"
    records = list(w.rows((tables/"summary.csv").read_bytes()))
    reference = list(w.rows((tables/"by_power.csv").read_bytes()))
    assert len(records) == 6 and len(reference) == 24
    times, pairs, medians = [], [], []
    for idx, rec in enumerate(records):
        series, turbine = rec["series"], rec["turbine"]
        source = cache / (series + "_1.nc")
        if idx % 3 == 0:
            with source.open("rb") as f:
                assert hashlib.file_digest(f, "sha256").hexdigest() == wind.EXPECTED_SHA256[series]
        with h5py.File(source) as f:
            y = wind.screen(f["WTsData/"+turbine+"/Tower"], f["Time"][::10], {})
        assert len(y) == int(rec["n"])
        case = dict(Series=series, Turbine=turbine, Samples=len(y))
        state = prepare(y, rec)
        ref = {(r["method"], int(r["power"])): r for r in reference
               if (r["series"], r["turbine"]) == (series, turbine)}
        for batch in BATCHES:
            pairs.append(benchmark(case, idx, state, batch, ref, times))
    for series in ("steady", "unsteady", "all"):
        for q in (1, 16, 80):
            subset = [r for r in pairs if r["Q"] == q and series in ("all", r["Series"])]
            ratios = [r["AnchorOverQuant"] for r in subset]
            row = dict(Series=series, Q=q, Histories=len(subset))
            for k in ("Anchor_ms", "Quant14_ms", "Raw_ms", "AnchorOverQuant", "AnchorOverRaw"):
                row[k] = median(r[k] for r in subset)
            row.update(MinRatio=min(ratios), MaxRatio=max(ratios),
                       AnchorFasterQuant=sum(v < 1 for v in ratios))
            medians.append(row)
    out.mkdir(parents=True, exist_ok=False)
    for name, table in (("times", times), ("paired", pairs), ("summary", medians)):
        w.output(out/(name+".csv"), table)
    environment = dict(Python=platform.python_version(), NumPy=np.__version__, h5py=h5py.__version__,
                       System=platform.platform(), Processor=platform.processor())
    (out/"environment.json").write_text(json.dumps(environment, indent=2), encoding="utf-8")


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Use Python with assertions enabled.")
    p = argparse.ArgumentParser(description="Time warm queries on six wind-tunnel histories.")
    p.add_argument("cache", type=Path)
    p.add_argument("out", type=Path)
    args = p.parse_args()
    run(args.cache, args.out)
