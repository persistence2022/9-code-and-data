import argparse
import csv
import math
import struct
import sys
from pathlib import Path
from statistics import median

import numpy as np

POWERS = (3, 5)
BLOCKS = (128, 512, 2048)
THETA = np.array([(i + math.sqrt(2) / 10) * math.pi / 64 for i in range(64)]
                 + [(i + math.sqrt(3) / 10) * math.pi / 16 for i in range(16)])
COST = 0.05
REGRET = 0.01


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream)


def write(path, data):
    with path.open("x", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(data[0]))
        writer.writeheader()
        writer.writerows(data)


def index(records, field):
    result = {}
    for row in records:
        key = row[field]
        assert key not in result
        result[key] = row
    return result


def anchor(row):
    return row["Method"] == "anchor_residual" and row["K"] == "32"


def projected(path):
    rows = [row for row in read(path) if anchor(row) and row["WindowSamples"] == "512"]
    groups = [[row for row in rows if int(row["Exponent"]) == m] for m in POWERS]
    for group in groups:
        assert len(group) == len(THETA)
        theta = np.array([float(row["Theta"]) for row in group])
        assert np.allclose(theta, THETA, rtol=0, atol=1e-12)

    def values(field):
        return np.array([[float(row[field]) for row in group] for group in groups])

    truth, lower, upper = map(values, ("TruthJ", "LowerJ", "UpperJ"))
    assert np.all(truth > 0) and np.all(lower <= truth) and np.all(truth <= upper)
    return truth, lower, upper


def bounds(lower, upper):
    lo, hi = lower[:, 64:], upper[:, 64:]
    best_other = np.array([np.delete(hi, j, axis=1).max(axis=1) for j in range(16)]).T
    return np.maximum(0, 1 - lo / best_other)


def fixed(row, truth, lower, upper):
    costs = truth[:, 64:]
    regret = 1 - costs / costs.max(axis=1, keepdims=True)
    worst = regret.max(axis=0)
    b = bounds(lower, upper)
    shared = b.max(axis=0)
    choice = int(shared.argmin())
    separate = np.arange(2), b.argmin(axis=1)
    data = dict(id=row["id"], dataset=row["dataset"], group=row["group"],
                first_regret3=regret[0, 0], first_regret5=regret[1, 0],
                shared_candidate=choice + 1, shared_bound=shared[choice],
                shared_regret=worst[choice], shared_oracle=worst.min(),
                separate_bound=b[separate].max(), separate_regret=regret[separate].max())
    for key, ref in [("shared_bound", "best_shared_b"), ("shared_oracle", "oracle_shared_r"),
                     ("separate_bound", "max_separate_b"), ("separate_regret", "max_actual_r")]:
        assert abs(data[key] - float(row["cand16_" + ref])) < 1e-12
    assert data["shared_regret"] <= data["shared_bound"] + 1e-12
    data.update({f"R{j + 1}": value for j, value in enumerate(worst)})
    return data


def fixed_summary(records):
    output = []
    for source in ["all"] + sorted({r["dataset"] for r in records}):
        group = [r for r in records if source == "all" or r["dataset"] == source]
        counts = dict(dataset=source, records=len(group),
                      first_max_both=sum(r["R1"] == 0 for r in group))
        fields = ["first_regret3", "first_regret5", "shared_bound", "shared_regret",
                  "shared_oracle", "separate_bound", "separate_regret"]
        fields.extend(f"R{j + 1}" for j in range(16))
        for field in fields:
            counts[field + "_pass"] = sum(r[field] <= REGRET for r in group)
        output.append(counts)
    return output


def quantize(x, origin, scale, dt, block_length, qb):
    head = struct.Struct("<8sQddddI12x")
    block = struct.Struct("<II6d")
    data = bytearray(head.pack(qb.MAGIC, len(x), *origin, scale, dt, block_length))
    for start in range(0, len(x), block_length):
        pair = x[start:start + block_length]
        minimum = pair.min(axis=0)
        step = (pair.max(axis=0) - minimum) / qb.levels
        codes = np.rint((pair - minimum) / np.where(step == 0, 1, step))
        codes = np.clip(codes, 0, qb.levels).astype("<u2")
        error = pair - (minimum + codes * step)
        amplitude = np.linalg.norm(error, axis=1).max()
        variation = np.linalg.norm(np.diff(error, axis=0), axis=1).sum()
        variation += np.linalg.norm(error[0])
        variation += np.linalg.norm(error[-1])
        size = block.size - 4 + qb.nbytes(len(pair))
        data.extend(block.pack(size, len(pair), *minimum, *step, amplitude, variation))
        data.extend(qb.pack(codes))
        assert np.array_equal(codes, qb.unpack(data, len(data) - qb.nbytes(len(pair)), len(pair)))

    magic, n, _, _, _, _, length = head.unpack_from(data)
    assert magic == qb.MAGIC and length == block_length and n == len(x)
    offset, eps, total = head.size, 0.0, 0.0
    decoded = []
    while offset < len(data):
        count, size, a, b, dx, dy, amplitude, variation = block.unpack_from(data, offset)
        codes = qb.unpack(data, offset + block.size, size)
        decoded.append(codes * [dx, dy] + [a, b])
        eps = max(eps, amplitude)
        total += variation
        offset += 4 + count
    assert offset == len(data) == 64 + 56 * math.ceil(n / block_length) + qb.nbytes(n)
    return np.vstack(decoded), eps, total, len(data)


def residual_counts(path, n, width, anchor_bytes, quant_bytes):
    """Count stored scalar residuals directly from the K = 32 anchor stream."""
    stream = path.read_bytes()
    assert len(stream) == anchor_bytes
    tag, version, samples, blocks, dim = struct.unpack_from("<8s4I", stream)
    assert (tag, version, samples, blocks, dim) == (b"DTANC001", 1, n, math.ceil(n / width), 2)
    pos, total, packed, smaller = 64, 0, 0, 0
    for k in range(blocks):
        length, kind, count, dim, anchors, m, p = struct.unpack_from("<I8s5I", stream, pos)
        assert (kind, dim, anchors, m, p) == (b"DTAN0001", 2, 32, 3, 5)
        assert count == min(width, n - k * width)
        end = pos + length + 4
        pos += 32 + anchors * (8 + 16)
        for _ in range(anchors):
            size, = struct.unpack_from("<I", stream, pos)
            total += size
            pos += 4 + size * 8
        assert pos == end
        code_bytes = (28 * count + 7) // 8
        packed += code_bytes
        smaller += int(length + 4 < 56 + code_bytes)
    assert pos == anchor_bytes == 64 + 928 * blocks + 8 * total
    assert quant_bytes == 64 + 56 * blocks + packed
    assert (anchor_bytes < quant_bytes) == (872 * blocks + 8 * total < packed)
    return dict(blocks=blocks, residuals=total, packed_code_bytes=packed, smaller_blocks=smaller)


def blocks(meta, truth, metrics, study, qb, formal):
    rid = meta["RecordID"]
    samples = qb.read(meta, study)
    dt = np.median(np.diff(samples[:, 0]))
    origin = samples[0, 1:]
    scale = max(1.0, abs(origin).max())
    x = (samples[:, 1:] - origin) / scale
    direct = qb.costs(x, THETA)
    assert np.allclose(direct, truth, atol=0, rtol=1e-8)
    results = []
    for length in BLOCKS:
        rows = [metrics[rid, length, m] for m in POWERS]
        anchor_bytes = int(rows[0]["Bytes"])
        raw = 64 + 16 * len(x)
        assert all(int(r["Bytes"]) == anchor_bytes and int(r["RawBytes"]) == raw for r in rows)
        anchor_cost = max(float(r["WorstCertifiedError"]) for r in rows)
        anchor_regret = max(float(r["RegretBound"]) for r in rows)
        decoded, eps, total, q_bytes = quantize(x, origin, scale, dt, length, qb)
        path = formal / "records" / rid / f"anchor_W{length}_K32.bin"
        counts = residual_counts(path, len(x), length, anchor_bytes, q_bytes)
        counted = qb.costs(decoded, THETA)
        lower, upper = np.empty_like(counted), np.empty_like(counted)
        for j, m in enumerate(POWERS):
            delta = ((2 * eps) ** (m - 1) * total / 2) ** (1 / m)
            root = counted[j] ** (1 / m)
            lower[j] = np.maximum(0, root - delta) ** m
            upper[j] = (root + delta) ** m
        for exact in (truth, direct):
            assert np.all(lower <= exact) and np.all(exact <= upper)
        cost = ((upper - lower) / (upper + lower))[:, :64].max(axis=1)
        regret = bounds(lower, upper).min(axis=1)
        results.append(dict(
            id=rid, dataset=meta["Dataset"], W=length, samples=len(x), raw_bytes=raw,
            anchor_bytes=anchor_bytes, quant_bytes=q_bytes, anchor_ratio=anchor_bytes / raw,
            quant_ratio=q_bytes / raw, relative_size=anchor_bytes / q_bytes,
            anchor_cost=anchor_cost, anchor_regret=anchor_regret,
            anchor_joint=int(anchor_cost <= COST and anchor_regret <= REGRET),
            quant_cost3=cost[0], quant_cost5=cost[1],
            quant_regret3=regret[0], quant_regret5=regret[1],
            quant_joint=int(cost.max() <= COST and regret.max() <= REGRET), **counts))
    return results


def block_summary(records):
    result = []
    for w in BLOCKS:
        group = [r for r in records if r["W"] == w]
        result.append(dict(
            W=w, records=len(group),
            anchor_ratio_median=median(r["anchor_ratio"] for r in group),
            quant_ratio_median=median(r["quant_ratio"] for r in group),
            paired_ratio_median=median(r["relative_size"] for r in group),
            anchor_smaller=sum(r["relative_size"] < 1 for r in group),
            anchor_decision=sum(r["anchor_regret"] <= REGRET for r in group),
            quant_decision=sum(max(r["quant_regret3"], r["quant_regret5"]) <= REGRET for r in group),
            anchor_joint=sum(r["anchor_joint"] for r in group),
            quant_joint=sum(r["quant_joint"] for r in group),
            both_joint=sum(r["anchor_joint"] * r["quant_joint"] for r in group),
            max_quant_cost=max(max(r["quant_cost3"], r["quant_cost5"]) for r in group),
            max_quant_regret=max(max(r["quant_regret3"], r["quant_regret5"]) for r in group)))
    return result


def timings(path, records, outcomes):
    fixed_rows = index([r for r in records if r["W"] == 512], "id")
    assert fixed_rows.keys() == outcomes.keys()
    pairs = []
    for row in read(path / "warm_paired.csv"):
        rid = row["RecordID"]
        result = fixed_rows[rid]
        for tag in ("anchor", "quant14"):
            method = "anchor" if tag == "anchor" else "quant"
            assert result[method + "_joint"] == int(outcomes[rid][tag + "Joint"])
        assert result["dataset"] == row["Dataset"] and result["samples"] == int(row["Samples"])
        a, b = float(row["Anchor_ms"]), float(row["Quant14_ms"])
        assert min(a, b) > 0 and math.isclose(a / b, float(row["AnchorOverQuant"]))
        decision = max(result[k] for k in ("anchor_regret", "quant_regret3", "quant_regret5"))
        pairs.append(dict(id=rid, dataset=result["dataset"], Q=int(row["Q"]),
                          anchor_ms=a, quant_ms=b, paired_ratio=a / b,
                          both_decision=int(decision <= REGRET),
                          both_joint=result["anchor_joint"] * result["quant_joint"]))
    keys = {(rid, q) for rid in outcomes for q in (1, 16, 80)}
    assert len(pairs) == len(keys) and {(p["id"], p["Q"]) for p in pairs} == keys
    summary = []
    for q in (1, 16, 80):
        for tag in ("all", "both_decision", "both_joint"):
            ratios = [p["paired_ratio"] for p in pairs if p["Q"] == q and (tag == "all" or p[tag])]
            summary.append(dict(Q=q, subset=tag, records=len(ratios),
                                anchor_faster=sum(v < 1 for v in ratios),
                                minimum=min(ratios), median=median(ratios), maximum=max(ratios)))
    return pairs, summary


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    root, output = args.source.resolve(), args.output.resolve()
    sys.path.insert(0, str(root / "extensions"))
    import quantize_benchmark as qb
    from study_data import Study

    data = root / "extensions" / "results"
    formal = root / "analysis" / "04_results" / "formal"
    decisions = index(read(data / "decision_analysis.csv"), "id")
    outcomes = index(read(data / "warm" / "warm_outcomes.csv"), "RecordID")
    meta = index(read(root / "SOURCE_DATA_MAP.csv"), "RecordID")
    assert len(decisions) == 417 and len(outcomes) == 30
    assert outcomes.keys() <= decisions.keys() <= meta.keys()
    metrics = {}
    for row in read(formal / "all_metrics.csv"):
        if anchor(row) and row["RecordID"] in outcomes:
            key = row["RecordID"], int(row["WindowSamples"]), int(row["Exponent"])
            assert key not in metrics
            metrics[key] = row
    assert set(metrics) == {(rid, w, m) for rid in outcomes for w in BLOCKS for m in POWERS}

    directions, lengths = [], []
    with Study(root) as study:
        for rid, row in decisions.items():
            truth, lo, hi = projected(formal / "records" / rid / "query_metrics.csv")
            directions.append(fixed(row, truth, lo, hi))
            if rid in outcomes:
                lengths.extend(blocks(meta[rid], truth, metrics, study, qb, formal))
    times, summary = timings(data / "warm", lengths, outcomes)
    output.mkdir(exist_ok=True, parents=True)
    for name, rows in [("directions", directions), ("direction_summary", fixed_summary(directions)),
                       ("blocks", lengths), ("block_summary", block_summary(lengths)),
                       ("timings", times), ("timing_summary", summary)]:
        write(output / (name + ".csv"), rows)


if __name__ == "__main__":
    main()
