"""Finite-record directional costs and little-endian archive formats."""

import io
import math
import struct

import numpy as np


WINDOW = 512
POWERS = np.array([[3.0], [5.0]])
HEADER = struct.Struct("<8s4I5d")
ANCHOR = struct.Struct("<8s5I")
QUANT = struct.Struct("<8sQddddI12x")
BLOCK = struct.Struct("<II6d")


def read_record(path):
    blob = path.read_bytes()
    magic, version, n, blocks, dim, *meta = HEADER.unpack_from(blob)
    assert (magic, version, blocks, dim) == (b"DTRAW001", 1, 1, 2)
    x = np.frombuffer(blob, "<f8", offset=HEADER.size).reshape(n, 2)
    assert n > 0 and np.isfinite(x).all()
    return x, meta


def reversals(x):
    distinct = x[np.r_[True, np.diff(x) != 0]]
    if len(distinct) < 2:
        return distinct
    up = np.diff(distinct) > 0
    return distinct[np.r_[True, up[:-1] != up[1:], True]]


def costs(x):
    """Three-point count with half-weight ranges on the open boundary."""
    s = []
    c3 = c5 = 0.0
    for v in reversals(x).tolist():
        s.append(v)
        while len(s) > 2:
            r = abs(s[-2] - s[-3])
            if r > abs(s[-1] - s[-2]):
                break
            if len(s) == 3:
                del s[0]
                weight = 0.5
            else:
                del s[-3:-1]
                weight = 1.0
            q = r*r
            c3 += weight*q*r
            c5 += weight*q*q*r
    for a, b in zip(s, s[1:]):
        r = abs(b-a)
        q = r*r
        c3 += 0.5*q*r
        c5 += 0.5*q*q*r
    return c3, c5


def projection(x, theta):
    return x[:, 0]*math.cos(theta) + x[:, 1]*math.sin(theta)


def reduce_block(y):
    """Close only internal cycles. Keep end points for subsequent joins."""
    stack = []
    c3 = c5 = 0.0
    for v in reversals(y).tolist():
        stack.append(v)
        while len(stack) >= 4:
            r = abs(stack[-2]-stack[-3])
            if r > min(abs(stack[-4]-stack[-3]), abs(stack[-1]-stack[-2])):
                break
            c3 += r**3
            c5 += r**5
            del stack[-3:-1]
    return (c3, c5), np.asarray(stack, dtype="<f8")


def encode_scalar(x, angles, meta):
    """Serialize closed costs and residual streams at the supplied angles."""
    out = bytearray(HEADER.pack(b"DTANC001", 1, len(x), math.ceil(len(x)/WINDOW), 2, *meta))
    for start in range(0, len(x), WINDOW):
        a = x[start:start+WINDOW]
        block = bytearray(ANCHOR.pack(b"DTAN0001", len(a), 2, len(angles), 3, 5))
        closed, streams = zip(*(reduce_block(projection(a, t)) for t in angles))
        block.extend(np.asarray(angles, "<f8").tobytes())
        block.extend(np.asarray(closed, "<f8").tobytes())
        for stream in streams:
            block.extend(struct.pack("<I", len(stream)))
            block.extend(stream.tobytes())
        out.extend(struct.pack("<I", len(block)))
        out.extend(block)
    return bytes(out)


def decode_scalar(blob, angles):
    f = io.BytesIO(blob)
    tag, version, n, blocks, dim, *_ = HEADER.unpack(f.read(HEADER.size))
    assert (tag, version, blocks, dim) == (b"DTANC001", 1, math.ceil(n/WINDOW), 2)
    streams = [[] for _ in angles]
    total = np.zeros((len(angles), 2))
    for j in range(blocks):
        size, = struct.unpack("<I", f.read(4))
        end = f.tell() + size
        header = ANCHOR.unpack(f.read(ANCHOR.size))
        k = len(angles)
        assert header == (b"DTAN0001", min(n-WINDOW*j, WINDOW), 2, k, 3, 5)
        assert np.array_equal(angles, np.frombuffer(f.read(8*k), "<f8"))
        total += np.frombuffer(f.read(16*k), "<f8").reshape(k, 2)
        for stream in streams:
            m, = struct.unpack("<I", f.read(4))
            stream.append(np.frombuffer(f.read(8*m), "<f8"))
        assert f.tell() == end
    assert not f.read()
    for i, stream in enumerate(streams):
        total[i] += costs(np.concatenate(stream))
    return total.T


def unpack_codes(payload, n, bits):
    data = np.frombuffer(payload, dtype="u1")
    codes = np.unpackbits(data, bitorder="little", count=2*bits*n).reshape(-1, bits)
    padded = np.pad(codes, ((0, 0), (0, 16-bits)))
    return np.packbits(padded, bitorder="little").view("<u2").reshape(n, 2)


def quantize(x, bits, meta):
    """Serialize and read the two-channel block quantizer at one bit depth."""
    full = (1 << bits) - 1
    magic = f"RFQ{bits}BIT".encode("ascii").ljust(8, b"\0")
    ox, oy, scale, _, dt = meta
    blob = bytearray(QUANT.pack(magic, len(x), ox, oy, scale, dt, WINDOW))
    for start in range(0, len(x), WINDOW):
        a = x[start:start+WINDOW]
        low = a.min(axis=0)
        step = (a.max(axis=0)-low)/full
        index = np.rint((a-low)/np.where(step > 0, step, 1.0))
        code = np.clip(index, 0, full).astype("<u2")
        values = np.unpackbits(code.view("u1"), bitorder="little").reshape(-1, 16)
        payload = np.packbits(values[:, :bits], bitorder="little").tobytes()
        assert np.array_equal(unpack_codes(payload, len(a), bits), code)
        e = a - (low+step*code)
        eps = np.linalg.norm(e, axis=1).max()
        variation = (np.linalg.norm(np.diff(e, axis=0), axis=1).sum()
                     + np.linalg.norm(e[0]) + np.linalg.norm(e[-1]))
        blob.extend(BLOCK.pack(BLOCK.size-4+len(payload), len(a),
                               *low, *step, eps, variation))
        blob.extend(payload)
    assert len(blob) == 64 + 56*math.ceil(len(x)/WINDOW) + math.ceil(2*bits*len(x)/8)
    f = io.BytesIO(blob)
    tag, n, *_, window = QUANT.unpack(f.read(QUANT.size))
    assert (tag, n, window) == (magic, len(x), WINDOW)
    decoded = []
    eps = variation = 0.0
    while f.tell() < len(blob):
        size, count, ax, ay, hx, hy, err, tv = BLOCK.unpack(f.read(BLOCK.size))
        data = f.read(size+4-BLOCK.size)
        assert len(data) == math.ceil(2*bits*count/8)
        decoded.append(unpack_codes(data, count, bits)*[hx, hy]+[ax, ay])
        eps = max(eps, err)
        variation += tv
    y = np.vstack(decoded)
    assert y.shape == x.shape and f.tell() == len(blob)
    return y, len(blob), eps, variation


def intervals(y, theta, eps, variation):
    values = np.array([costs(projection(y, t)) for t in theta]).T
    rho = values**(1/POWERS)
    radius = ((2*eps)**(POWERS-1)*variation/2)**(1/POWERS)
    return np.maximum(0, rho-radius)**POWERS, (rho+radius)**POWERS
