import os
for name in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS",
             "BLIS_NUM_THREADS", "VECLIB_MAXIMUM_THREADS", "NUMEXPR_NUM_THREADS"):
    os.environ[name] = "1"

import argparse
import csv
import io
import itertools
import json
import math
from pathlib import Path
import platform
import statistics
import struct
import sys
import time
from zipfile import ZipFile
import numpy as np

BASE = "analysis/04_results/"
FORMAL = BASE + "formal/"
W = 512
K = 32
BITS = 14
LEVELS = (1 << BITS) - 1
POWERS = np.array([[3.0], [5.0]])
ANG = np.arange(K) * np.pi / K
NORMAL = np.column_stack([np.cos(ANG), np.sin(ANG)])
NEXT = np.vstack([NORMAL[1:], -NORMAL[:1]])
INVERSE = np.linalg.inv(np.stack([NORMAL, NEXT], axis=1))
METHODS = ("anchor", "quant14", "raw")
ORDERS = list(itertools.permutations(METHODS))


def rows(data):
    return csv.DictReader(io.StringIO(data.decode("utf-8-sig")))


def output(file, records):
    with file.open("x", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(records[0]))
        writer.writeheader()
        writer.writerows(records)


def four_point(x):

    x = x[np.r_[True, x[1:] != x[:-1]]]
    if len(x) < 2:
        return 0.0, 0.0
    up = x[1:] > x[:-1]
    a = x[np.r_[True, up[1:] != up[:-1], True]].tolist()
    stack = []
    c3 = c5 = 0.0
    for v in a:
        stack.append(v)
        while len(stack) >= 4:
            b, c = stack[-3], stack[-2]
            r = abs(b - c)
            if r > abs(stack[-4] - b) or r > abs(c - v):
                break
            rr = r * r
            c3 += rr*r
            c5 += rr*rr*r
            del stack[-3:-1]
    for a, b in zip(stack, stack[1:]):
        r = abs(a - b)
        rr = r * r
        c3 += rr*r*.5
        c5 += rr*rr*r*.5
    return c3, c5


def project(x, theta):
    return np.array([four_point(x[:, 0]*math.cos(t) + x[:, 1]*math.sin(t))
                     for t in theta]).T


def read_anchors(data):

    f = io.BytesIO(data)
    assert f.read(8) == b"DTANC001"
    version, samples, blocks, components = struct.unpack("<4I", f.read(16))
    assert version == 1 and components == 2 and blocks == math.ceil(samples/W)
    f.read(40)
    costs = np.empty((blocks, K, 2))
    residuals = [[] for _ in range(K)]
    seen = 0
    for block in range(blocks):
        length = struct.unpack("<I", f.read(4))[0]
        pos = f.tell()
        assert f.read(8) == b"DTAN0001"
        n, count, k, m1, m2 = struct.unpack("<5I", f.read(20))
        assert (count, k, m1, m2) == (2, K, 3, 5)
        assert n == min(W, samples-seen)
        seen += n
        theta = np.frombuffer(f.read(8*K), dtype="<f8")
        assert np.max(abs(theta - ANG)) <= 1e-14
        costs[block] = np.frombuffer(f.read(16*K), dtype="<f8").reshape(K, 2)
        for i in range(K):
            size = struct.unpack("<I", f.read(4))[0]
            residuals[i].append(np.frombuffer(f.read(8 * size), dtype="<f8"))
        assert f.tell() == pos + length
    assert not f.read() and seen == samples
    return costs, residuals


def nbytes(n):
    return (n*2*BITS + 7)//8


def encode_quant(x, origin, scale, step):

    data = bytearray(struct.pack("<8sQddddI12x", b"RFQ14BIT", len(x), *origin,
                                 scale, step, W))
    for i in range(0, len(x), W):
        a = x[i:i+W]
        mn = a.min(0)
        h = (a.max(0) - mn)/LEVELS
        q = np.rint((a-mn)/np.where(h == 0., 1., h)).clip(0, LEVELS).astype("<u2")
        e = a - (mn + q*h)
        eps = np.linalg.norm(e, axis=1).max()
        variation = (np.linalg.norm(np.diff(e, axis=0), axis=1).sum()
                     + np.linalg.norm(e[0]) + np.linalg.norm(e[-1]))
        data.extend(struct.pack("<II6d", 52+nbytes(len(a)), len(a), *mn, *h, eps, variation))
        bits = np.unpackbits(q.view("u1"), axis=1, bitorder="little").reshape(-1, 16)
        data.extend(np.packbits(bits[:, :BITS], bitorder="little").tobytes())
    assert len(data) == 64 + nbytes(len(x)) + 56*math.ceil(len(x)/W)
    return bytes(data)


def read_quant(data):
    tag, total, _, _, _, _, width = struct.unpack_from("<8sQddddI12x", data)
    assert tag == b"RFQ14BIT" and width == W
    offset = 64
    blocks, errors = [], []
    while offset < len(data):
        size, n, ax, ay, hx, hy, eps, variation = struct.unpack_from("<II6d", data, offset)
        assert size == 52+nbytes(n)
        buf = np.frombuffer(data, dtype="u1", count=nbytes(n), offset=offset+56)
        bits = np.unpackbits(buf, bitorder="little", count=2*n*BITS).reshape(-1, BITS)
        padded = np.pad(bits, ((0, 0), (0, 16-BITS)))
        q = np.packbits(padded, axis=1, bitorder="little").view("<u2").reshape(n, 2)
        blocks.append(q*[hx, hy]+[ax, ay])
        errors.append([eps, variation])
        offset += 4+size
    assert offset == len(data) and sum(map(len, blocks)) == total
    return blocks, np.array(errors)


def anchor_query(state, theta):

    costs, residuals = state
    total = costs.sum(axis=0) + np.array([four_point(np.concatenate(parts))
                                        for parts in residuals])
    roots = total.T**(1/POWERS)


    rhs = np.stack([roots, np.roll(roots, -1, axis=1)], axis=-1)
    vertices = np.einsum("ijk,mik->mij", INVERSE, rhs)
    scale = roots.max(axis=1, keepdims=True)
    assert np.all(abs(vertices @ NORMAL.T) <= roots[:, None, :] + 1e-10*scale[:, None, :])
    p = vertices @ np.array([np.cos(theta), np.sin(theta)])
    q = np.concatenate([-p[:, -1:], p[:, :-1]], axis=1)
    upper = abs(p).max(axis=1)
    lower = np.maximum(0, np.maximum(np.minimum(p, q), -np.maximum(p, q)).max(axis=1))
    guard = 256*np.spacing(np.maximum(1, upper.max(axis=1, keepdims=True)/scale))*scale
    return np.maximum(lower-guard, 0)**POWERS, (upper+guard)**POWERS


def quant_query(state, theta):
    blocks, errors = state
    paired = np.concatenate(blocks, axis=0)
    eps = errors[:, 0].max()
    variation = errors[:, 1].sum()
    radius = ((2*eps)**(POWERS-1)*variation/2)**(1/POWERS)
    rho = project(paired, theta)**(1/POWERS)
    return np.maximum(rho-radius, 0)**POWERS, (rho+radius)**POWERS


def raw_query(state, theta):
    j = project(state, theta)
    return j, j


def assess(bounds):
    lo, hi = bounds
    cert = ((hi-lo)/(hi+lo))[:, :64].max(axis=1)
    competitors = np.array([np.delete(hi[:, 64:], i, axis=1).max(axis=1)
                            for i in range(16)]).T
    rb = np.maximum(0, 1 - lo[:, 64:] / competitors)
    return cert, rb.min(axis=1), rb.argmin(axis=1)


def validate(rid, reference, full, quant):
    truth = full["raw"][0]
    ref = {}
    for k in ("TruthJ", "LowerJ", "UpperJ"):
        ref[k] = np.array([[float(r[k]) for r in reference if r["Exponent"] == m]
                           for m in ("3", "5")])
        assert ref[k].shape == (2, 80)
    recalc = np.max(abs(truth/ref["TruthJ"]-1))
    assert recalc < 1e-7 and (truth > 0).all()
    lo, hi = full["anchor"]
    difference = max(np.max(abs(lo-ref["LowerJ"])/ref["TruthJ"]),
                     np.max(abs(hi-ref["UpperJ"])/ref["TruthJ"]))
    assert difference < 1e-8
    report = dict(RecordID=rid, MaxRawRelDiff=recalc, MaxAnchorEndpointDiffOverTruth=difference)
    for method in ("anchor", "quant14"):
        lo, hi = full[method]
        assert np.all((lo <= truth) & (truth <= hi))
        assert np.all((lo <= ref["TruthJ"]) & (ref["TruthJ"] <= hi))
        cert, rb, choice = assess((lo, hi))
        regret = 1-truth[np.arange(2), 64+choice]/truth[:, 64:].max(axis=1)
        assert np.all(regret <= rb+1e-12)
        report[method+"Joint"] = int(np.all((cert <= .05) & (rb <= .01)))
        report[method+"WorstCostBound"] = max(cert)
        report[method+"WorstRegretBound"] = max(rb)
        if method == "quant14" and quant:
            for key, value in (("cert_error", cert), ("regret_bound", rb)):
                baseline = np.array([float(quant[rid][key+m]) for m in ("3", "5")])
                assert np.max(abs(value-baseline)) < 1e-8
            assert int(quant[rid]["joint"]) == report[method+"Joint"]
    return report


def run(read, output_dir, quant):
    cfg = json.loads(read(FORMAL+"CONFIG_EXECUTED.json"))
    theta = np.array(cfg["QueryAngles"])
    metadata = {r["RecordID"]: r for r in rows(read(FORMAL+"all_metrics.csv"))
                if (r["Method"], r["WindowSamples"], r["K"], r["Exponent"])
                == ("anchor_residual", "512", "32", "3")}
    ids = [rid for rid in cfg["SensitivityRecordIDs"] if rid in metadata]
    assert len(ids) == 30 and len(set(ids)) == 30
    control = {r["RecordID"] for r in rows(read(BASE+"shared_endpoint_control/record_metrics.csv"))}
    assert set(ids) == control
    assert len({metadata[r]["Group"] for r in ids if metadata[r]["Dataset"] == "historical"}) == 23
    timings, paired, checks = [], [], []
    funcs = {"anchor": anchor_query, "quant14": quant_query, "raw": raw_query}
    batches = [theta[:1], theta[64:], theta]
    for idx, rid in enumerate(ids):
        path = FORMAL+"records/"+rid+"/"
        raw = read(path+"raw.bin")
        tag, ver, n, count, c, ox, oy, scale, t0, step = struct.unpack_from("<8s4I5d", raw)
        assert (tag, ver, count, c) == (b"DTRAW001", 1, 1, 2) and len(raw) == 64+16*n
        x = np.frombuffer(raw, offset=64, dtype="<f8").reshape(n, 2)
        anchor = read(path+"anchor_W512_K32.bin")
        packed = encode_quant(x, (ox, oy), scale, step)
        states = {"anchor": read_anchors(anchor), "quant14": read_quant(packed), "raw": x}
        if quant:
            assert len(packed) == int(quant[rid]["quant_bytes"])
        source = [r for r in rows(read(path+"query_metrics.csv"))
                  if (r["Method"], r["WindowSamples"], r["K"]) == ("anchor_residual", "512", "32")]
        for batch in batches:

            warm = {name: funcs[name](states[name], batch) for name in METHODS}
            if len(batch) == 80:
                checks.append(validate(rid, source, warm, quant))
            desc = dict(RecordID=rid, Dataset=metadata[rid]["Dataset"], Samples=n, Q=len(batch))
            elapsed = {name: [] for name in METHODS}
            for r in range(6):
                order = ORDERS[(idx+r) % 6]
                for position, name in enumerate(order):
                    operation, state = funcs[name], states[name]
                    start = time.perf_counter_ns()
                    bounds = operation(state, batch)
                    dt = time.perf_counter_ns()-start
                    elapsed[name].append(dt/1e6)
                    timings.append(dict(**desc, Rep=r+1, Position=position+1, Method=name, Nanoseconds=dt))
                    assert all(np.array_equal(a, b) for a, b in zip(bounds, warm[name]))
                    del bounds
            med = {name: statistics.median(v) for name, v in elapsed.items()}
            paired.append(dict(**desc, Anchor_ms=med["anchor"], Quant14_ms=med["quant14"],
                               Raw_ms=med["raw"], AnchorOverQuant=med["anchor"]/med["quant14"],
                               AnchorOverRaw=med["anchor"]/med["raw"]))
        print(idx+1, rid, flush=True)
    compact = []
    for q in (1, 16, 80):
        for label in ("all", "historical", "external", "simulation", "external_new_dtu"):
            data = [r for r in paired if r["Q"] == q and (label == "all" or r["Dataset"] == label)]
            row = dict(Dataset=label, Q=q, Histories=len(data))
            for key in ("Anchor_ms", "Quant14_ms", "Raw_ms", "AnchorOverQuant", "AnchorOverRaw"):
                row[key] = statistics.median(r[key] for r in data)
            ratios = [r["AnchorOverQuant"] for r in data]
            row["Ratio25"], row["Ratio75"] = np.quantile(ratios, [.25, .75])
            row["AnchorFasterQuant"] = sum(u < 1 for u in ratios)
            compact.append(row)
            if label == "all":
                print(row)
    for file, table in (("warm_times.csv", timings), ("warm_paired.csv", paired),
                        ("warm_outcomes.csv", checks), ("warm_summary.csv", compact)):
        output(output_dir/file, table)
    environment = dict(Python=sys.version, NumPy=np.__version__, System=platform.platform(),
                       Processor=platform.processor(), Clock=str(time.get_clock_info("perf_counter")),
                       Orders=ORDERS, QuantCrossCheck=bool(quant))
    (output_dir/"warm_environment.json").write_text(json.dumps(environment, indent=2), encoding="utf8")
    print("Max raw relative difference", max(r["MaxRawRelDiff"] for r in checks))
    print("Max anchor endpoint difference scaled by truth", max(r["MaxAnchorEndpointDiffOverTruth"] for r in checks))
    for method in ("anchor", "quant14"):
        print(method, "joint passes", sum(r[method+"Joint"] for r in checks))


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Use Python with assertions enabled.")
    parser = argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    parser.add_argument("source", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--quant-check", type=Path)
    a = parser.parse_args()
    quant = {r["id"]: r for r in rows(a.quant_check.read_bytes())} if a.quant_check else None
    a.out.mkdir(parents=True, exist_ok=False)
    if a.source.is_dir():
        run(lambda key: (a.source / key).read_bytes(), a.out, quant)
    else:
        with ZipFile(a.source) as archive:
            run(lambda key: archive.read("Code_and_Data/"+key), a.out, quant)
