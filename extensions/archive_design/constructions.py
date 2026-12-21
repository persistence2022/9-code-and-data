"""Finite sequences and polygonal paths used in the directional analysis."""

from itertools import product
import math

import numpy as np


def turning_points(sequence):
    points = []
    for v in sequence:
        if points and v == points[-1]:
            continue
        if len(points) >= 2 and (v-points[-1])*(points[-1]-points[-2]) > 0:
            points.pop()
        points.append(v)
    return points


def cycles(sequence):
    stack, closed = [], []
    for v in turning_points(sequence):
        stack.append(v)
        while len(stack) >= 4:
            a, b, c, d = stack[-4:]
            r = abs(b-c)
            if r > min(abs(a-b), abs(c-d)):
                break
            del stack[-3:-1]
            closed.extend([r, r])
    return closed, tuple(stack)


def half_ranges(sequence):
    closed, residual = cycles(sequence)
    return closed+[abs(a-b) for a, b in zip(residual, residual[1:]) if a != b]


def finite_identities():
    """Enumerate ternary middle sequences in every pair of short contexts."""
    short = [x for n in range(3) for x in product((-1, 0, 1), repeat=n)]
    rows = []
    for n in range(1, 8):
        equal = pairs = 0
        for x in product((-1, 0, 1), repeat=n):
            closed, residual = cycles(x)
            for left, right in product(short, repeat=2):
                direct = half_ranges(left+x+right)
                joined = closed + half_ranges(left+residual+right)
                equal += sorted(direct) == sorted(joined)
                pairs += 1
        assert pairs == equal
        rows.append(dict(middle_length=n, middle_sequences=3**n, context_pairs=len(short)**2,
                         sequences_with_context=pairs, equal_multisets=equal))
    return rows


def polygon_case(K, m, phase, odd):
    """Set the nonterminal radii by bisection and count each projected path."""
    h = math.pi/K
    c = math.cos(h/2)
    z = np.array([1., -math.tan(h/2)])
    psi = phase*h
    d = h/2-psi if odd else psi
    n = math.floor(1/(2*(1-c**m)))+1
    vertices = [z]
    for j in range(1, K-1):
        a = np.array([math.cos(j*h), math.sin(j*h)])
        s = a @ z
        lo, hi = 1., (n/(n-.5))**(1/m)
        assert hi < 1/c
        for _ in range(62):
            r = (lo+hi)/2
            cost = (n-.5)*(2*r)**m + .5*((r-s)**m+(r+s)**m)
            if cost > n*2**m:
                hi = r
            else:
                lo = r
        vertices.append(a*(lo+hi)/2)
    poly = np.array(vertices)
    cycle = np.vstack((poly, -poly))
    path = np.vstack((np.tile(cycle, (n, 1)), z))/(2*n**(1/m))

    def rainflow(t):
        v = path[:, 0]*math.cos(t) + path[:, 1]*math.sin(t)
        return math.fsum(a**m for a in half_ranges(v.tolist()))*.5

    err = max(abs(rainflow(j*h)-1) for j in range(K))
    costs = [rainflow(j*h/2+d) for j in range(2*K)]
    rival = costs[-2 if odd else -1]
    loss = 1-costs[0]/max(costs)
    target = 1-(math.cos(h/2+psi)/math.cos(psi))**m
    assert abs(rival-(math.cos(psi)/c)**m) < 5e-11 and abs(rival-max(costs)) < 5e-11
    assert err < 5e-11 and loss >= target-5e-11 and (odd or abs(loss-target) < 5e-11)
    return dict(K=K, m=m, psi_over_h=phase, reflected_odd=int(odd), turns=n, samples=len(path),
                anchor_cost_error=err, regret=loss, lower_target=target)


def polygon_cases():
    params = product([2, 3, 4, 8, 16, 36], [1, 1.5, 3, 5], [0, 1/6, 1/4], [False, True])
    return [polygon_case(*args) for args in params
            if args[0] != 36 or (args[1] == 5 and args[2] == .25)]
