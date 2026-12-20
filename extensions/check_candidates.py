import argparse
import csv
import io
import math
from pathlib import Path
from study_data import Study

pi = math.pi
H = pi / 32
OFFSET = math.sqrt(2) / 20 * H
SCENARIOS = ('primary16', 'common64', 'offset0', 'offset1', 'offset2', 'offset3', 'gain_cos_1pct')
POWERS = (3, 5)


def decide(triples):

    rivals = sorted(((x[2], i) for i, x in enumerate(triples)), reverse=True)
    candidates = []
    for i, (_, lower, _) in enumerate(triples):
        upper = rivals[int(rivals[0][1] == i)][0]
        bound = max(0., 1 - lower / upper) if upper > 0 else 0.
        candidates.append((bound, i, lower, upper))
    bound, idx, lower, other_upper = min(candidates)
    best = max(x[0] for x in triples)
    regret = max(0., 1 - triples[idx][0] / best) if best > 0 else 0.
    return bound, idx, regret, lower, other_upper


def observed(source):
    cases = []
    with Study(source) as files:
        paths = sorted(p for p in files.namelist() if '/analysis/04_results/formal/records/' in p
                       and p.endswith('/query_metrics.csv'))
        assert len(paths) == 417
        for p in paths:
            ident = p.split('/')[-2]
            tables = {m: [] for m in POWERS}
            reader = csv.reader(io.StringIO(files.read(p).decode('utf-8-sig')))
            labels = next(reader)
            assert labels[:9] == ['RecordID', 'Method', 'K', 'WindowSamples', 'Exponent',
                                  'Theta', 'TruthJ', 'LowerJ', 'UpperJ']
            for row in reader:
                if row[1:4] == ['anchor_residual', '32', '512']:
                    assert ident == row[0]
                    tables[int(row[4])].append(tuple(map(float, row[5:9])))
            for m, table in tables.items():
                assert len(table) == 80
                expected = [(i + math.sqrt(2)/10)*pi/64 for i in range(64)]
                expected += [(j + math.sqrt(3)/10)*pi/16 for j in range(16)]
                assert all(abs(r[0]-a) < 1e-12 for r, a in zip(table, expected))
                values = [row[1:] for row in table]
                gain = []
                for angle, *v in table[64:]:
                    factor = (1 + .01 * math.cos(2*angle))**m
                    gain.append(tuple(x*factor for x in v))
                groups = [values[64:], values[:64]] + [values[r:64:4] for r in range(4)] + [gain]
                for key, group in zip(SCENARIOS, groups):
                    b, idx, regret, lower, competitor = decide(group)
                    assert regret <= b + 1e-12
                    cases.append(dict(scenario=key, record=ident, power=m, bound=b,
                                      choice_zero_based=idx, realized_regret=regret,
                                      lower_selected=lower, upper_best_other=competitor))
    return cases


def summarize(cases):
    results = []
    for k in SCENARIOS:
        subset = [r for r in cases if r['scenario'] == k]
        n = len({r['record'] for r in subset})
        assert n == 417 and len(subset) == 2*n
        failures = {r['record'] for r in subset if r['bound'] > .01}
        worst = max(subset, key=lambda r: r['bound'])
        results.append(dict(scenario=k, records=n, pass_both_powers=n-len(failures),
                            max_bound_pct=100*worst['bound'], worst_id=worst['record'],
                            worst_power=worst['power'], realized_pct_at_worst=100*worst['realized_regret'],
                            max_realized_pct=100*max(r['realized_regret'] for r in subset)))
    return results


def four_point(x, m):
    extrema = []
    for a in x:
        if extrema and a == extrema[-1]:
            continue
        if len(extrema) >= 2 and (a - extrema[-1]) * (extrema[-1]-extrema[-2]) > 0:
            extrema.pop()
        extrema.append(a)
    stack, cost = [], 0.
    for d in extrema:
        stack.append(d)
        while len(stack) >= 4:
            a, b, c, d = stack[-4:]
            w = abs(b-c)
            if w > abs(a-b) or w > abs(c-d):
                break
            del stack[-3:-1]
            cost += w**m
    return cost + .5 * sum(abs(a-b)**m for a, b in zip(stack, stack[1:]))


def circle_check(m):

    def direct(angle):
        return four_point([math.cos(i*H)*math.cos(angle) + math.sin(i*H)*math.sin(angle)
                           for i in range(257)], m)
    radii = []
    for k in range(64):
        x = math.cos(k*H)
        j = 3.5*(2**m) + .5*((1-x)**m + (1+x)**m)
        assert abs(direct(k*H)-j) < 1e-10
        radii.append(j**(1/m))
    vertices = []
    for k in range(64):
        a, b = k*H, (k+1)*H
        r, s = radii[k], radii[(k+1) % 64]
        x = (r*math.sin(b)-s*math.sin(a))/math.sin(H)
        y = (s*math.cos(a)-r*math.cos(b))/math.sin(H)
        assert max(x*math.cos(i*H)+y*math.sin(i*H)-v for i,v in enumerate(radii)) < 1e-11
        vertices.append((x,y))
    triples = []
    for j in range(16):
        a = (j+math.sqrt(3)/10)*pi/16
        pr = [x*math.cos(a)+y*math.sin(a) for x,y in vertices]
        lower = max(0. if u*v <= 0 else min(abs(u),abs(v)) for u,v in zip(pr,pr[1:]+pr[:1]))
        triples.append((direct(a), lower**m, max(pr)**m))
    print('circle', m, 'bound, index, regret, lower selected, upper competitor', decide(triples))
    return decide(triples)[0]


def write_csv(path, data):
    with path.open('x', encoding='utf-8-sig', newline='') as out:
        w = csv.DictWriter(out, fieldnames=list(data[0].keys()))
        w.writeheader()
        w.writerows(data)


def main():
    parser = argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    parser.add_argument('source', type=Path)
    parser.add_argument('--out', type=Path)
    args = parser.parse_args()
    cases = observed(args.source)
    result = summarize(cases)
    for row in result:
        print(row)
    for m in POWERS:
        bound = 1-(math.cos(OFFSET + H/2)/math.cos(OFFSET))**m
        print('common64 geometry bound as a fraction',m,bound)
        assert all(r['bound'] <= bound+1e-10 for r in cases if r['scenario']=='common64' and r['power']==m)
        circ = circle_check(m)
        if m == 5:
            assert circ > .01
    if args.out:
        args.out.mkdir(exist_ok=True, parents=True)
        write_csv(args.out/'candidate_summary.csv',result)
        write_csv(args.out/'candidate_details.csv',cases)


if __name__ == '__main__':
    main()
