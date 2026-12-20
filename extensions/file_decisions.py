from pathlib import Path
import argparse
import json
import platform
import statistics
import struct
import tempfile
from time import perf_counter_ns

import warm_queries as w
import numpy as np


def select(path, method, angles):
    data = path.read_bytes()
    if method == "anchor":
        low, high = w.anchor_query(w.read_anchors(data), angles)
    else:
        low, high = w.quant_query(w.read_quant(data), angles)
    competitors = np.array([np.delete(high, j, axis=1).max(axis=1)
                            for j in range(len(angles))]).T
    assert (competitors > 0).all()
    bound = np.maximum(0., 1 - low / competitors)
    choice = bound.argmin(axis=1)
    return choice, bound[np.arange(2), choice]


def run(source, output):
    output.mkdir(parents=True, exist_ok=False)
    formal = source / w.FORMAL
    cfg = json.loads((formal / "CONFIG_EXECUTED.json").read_text(encoding="utf-8-sig"))
    theta = np.array(cfg["QueryAngles"])[64:]
    assert len(theta) == 16
    selected = list(w.rows((source / "extensions/results/warm/warm_outcomes.csv").read_bytes()))
    assert len(selected) == 30 and len({x["RecordID"] for x in selected}) == 30
    measured, paired, summary = [], [], []
    methods = ("anchor", "quant14")
    with tempfile.TemporaryDirectory(dir=output) as folder:
        paths = {k: Path(folder) / (k + ".bin") for k in methods}
        for j, item in enumerate(selected):
            rid = item["RecordID"]
            record = formal / "records" / rid
            data = (record / "raw.bin").read_bytes()
            tag, ver, n, count, c, ox, oy, scale, t0, step = struct.unpack_from("<8s4I5d", data)
            assert (tag, ver, count, c) == (b"DTRAW001", 1, 1, 2) and len(data) == 64+16*n
            x = np.frombuffer(data, offset=64, dtype="<f8").reshape(n, 2)
            truth = w.project(x, theta)
            assert (truth > 0).all()
            lengths = (128, 512, 2048)
            for width in lengths[j % 3:] + lengths[:j % 3]:
                w.W = width
                paths["anchor"].write_bytes((record / f"anchor_W{width}_K32.bin").read_bytes())
                paths["quant14"].write_bytes(w.encode_quant(x, (ox, oy), scale, step))
                row = dict(RecordID=rid, W=width, Samples=n)
                reference = {}
                for k in methods:
                    choice, bounds = select(paths[k], k, theta)
                    reference[k] = (choice, bounds)
                    realized = 1-truth[np.arange(2), choice]/truth.max(axis=1)
                    assert np.all(realized <= bounds + 1.e-10)
                    row[k+"_bound"] = max(bounds)
                    row[k+"_regret"] = max(realized)
                    row[k+"_bytes"] = paths[k].stat().st_size
                elapsed = {k: [] for k in methods}
                for rep in range(6):
                    order = methods if (rep+j)%2 == 0 else methods[::-1]
                    for position, k in enumerate(order):
                        path = paths[k]
                        t = perf_counter_ns()
                        value = select(path, k, theta)
                        ns = perf_counter_ns()-t
                        assert all(np.array_equal(a,b) for a,b in zip(value, reference[k]))
                        elapsed[k].append(ns/1.e6)
                        measured.append(dict(RecordID=rid, W=width, Rep=rep+1, Position=position+1,
                                             Method=k, Nanoseconds=ns))
                for k in methods:
                    row[k+"_ms"] = statistics.median(elapsed[k])
                row["AnchorOverQuant"] = row["anchor_ms"]/row["quant14_ms"]
                paired.append(row)
    for width in (128,512,2048):
        a = [x for x in paired if x["W"] == width]
        assert len(a) == 30
        ratios = [x["AnchorOverQuant"] for x in a]
        q1, _, q3 = statistics.quantiles(ratios, n=4, method="inclusive")
        summary.append(dict(W=width, Records=len(a),
                            BothWithinOnePercent=sum(max(x["anchor_bound"], x["quant14_bound"]) <= .01 for x in a),
                            Anchor_ms=statistics.median(x["anchor_ms"] for x in a),
                            Quant14_ms=statistics.median(x["quant14_ms"] for x in a),
                            AnchorOverQuant=statistics.median(ratios), Ratio25=q1, Ratio75=q3,
                            AnchorFaster=sum(v < 1 for v in ratios)))
    for name, rows in (("times", measured), ("paired", paired), ("summary", summary)):
        w.output(output / (name+".csv"), rows)
    info = dict(Python=platform.python_version(), NumPy=np.__version__,
                System=platform.platform(), Processor=platform.processor(), Clock="perf_counter_ns")
    (output / "environment.json").write_text(json.dumps(info, indent=2), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    run(args.source.resolve(), args.output.resolve())
