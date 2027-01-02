#!/usr/bin/env python3
"""Host-only structural check of the denniz r25 CPUFreq inputs."""

import argparse
import gzip
from pathlib import Path
import struct
import tarfile


COMPAT = b"mediatek,mt6893-mcupm-cpufreq"
# Expected windows from mt6893-oneplus-denniz.dts at denniz-display-rc1.
WINDOWS = {
    b"csram": (0x0011BC00, 0x1400),
    b"mcupm-cfg": (0x10300000, 0x200),
    b"mcupm-mbox": (0x1031FC00, 0x400),
    b"eem": (0x11278000, 0x1000),
}
SUPPLIES = ("vproc1", "vproc2", "vsram1", "vsram2")


def need(condition, reason):
    if not condition:
        raise ValueError(reason)


def cells(data):
    need(len(data) % 4 == 0, "invalid DT cell length")
    return struct.unpack(f">{len(data) // 4}I", data)


def strings(data):
    return data.rstrip(b"\0").split(b"\0") if data else []


def parse_dtb(data):
    magic, total, start, names, _, _, _, _, names_len, length = struct.unpack_from(">10I", data)
    need(magic == 0xD00DFEED and total <= len(data), "invalid DTB header")
    need(start + length <= total and names + names_len <= total, "invalid DTB section bounds")
    words, keys = data[start:start + length], data[names:names + names_len]
    nodes, stack, pos = {}, [], 0
    while pos < len(words):
        token, = struct.unpack_from(">I", words, pos)
        pos += 4
        if token == 1:
            end = words.index(0, pos)
            stack.append(words[pos:end].decode())
            nodes["/".join(stack) or "/"] = {}
            pos = (end + 4) & ~3
        elif token == 2:
            stack.pop()
        elif token == 3:
            size, key = struct.unpack_from(">II", words, pos)
            pos += 8
            need(pos + size <= len(words), "truncated DT property")
            name = keys[key:keys.index(0, key)].decode()
            nodes["/".join(stack) or "/"][name] = words[pos:pos + size]
            pos = (pos + size + 3) & ~3
        elif token == 9:
            need(not stack, "unclosed DT node")
            return nodes
        else:
            need(token == 4, "invalid DT token")
    raise ValueError("missing DT end token")


def enabled(props):
    return props.get("status", b"okay\0").rstrip(b"\0") in (b"okay", b"ok")


def inspect_nodes(nodes):
    candidates = [(p, n) for p, n in nodes.items() if COMPAT in strings(n.get("compatible", b"")) and enabled(n)]
    need(len(candidates) == 1, "expected one enabled MCUPM CPUFreq node")
    path, node = candidates[0]
    parent = nodes[path.rsplit("/", 1)[0] or "/"]
    ac, = cells(parent.get("#address-cells", b"\0\0\0\2"))
    sc, = cells(parent.get("#size-cells", b"\0\0\0\1"))
    need(ac in (1, 2) and sc in (1, 2), "unsupported register cell layout")
    names = strings(node.get("reg-names", b""))
    need(len(names) == len(set(names)), "duplicate resource name")
    for key in WINDOWS.keys() - {b"eem"}:
        need(key in names, f"missing mandatory window: {key.decode()}")
    regs = cells(node.get("reg", b""))
    width = ac + sc
    need(len(regs) == width * len(names), "reg and reg-names count mismatch")
    for i, key in enumerate(names):
        need(key in WINDOWS, f"unexpected register name: {key.decode()}")
        offset = i * width * 4
        reg = node["reg"][offset:offset + width * 4]
        pair = int.from_bytes(reg[:ac * 4], "big"), int.from_bytes(reg[ac * 4:], "big")
        need(pair == WINDOWS[key], f"window differs from tagged DTS: {key.decode()}")
    for name in SUPPLIES:
        handle = cells(node.get(f"{name}-supply", b""))
        raw = struct.pack(">I", handle[0]) if len(handle) == 1 and handle[0] else None
        targets = [n for n in nodes.values() if raw is not None and raw == n.get("phandle", n.get("linux,phandle"))]
        need(len(targets) == 1 and enabled(targets[0]) and targets[0].get("regulator-name"),
             f"invalid regulator reference: {name}")
    return path, names


def test_fixtures(nodes, path, names):
    node = nodes[path]
    reg_width = len(node["reg"]) // len(names)
    for key, error in ((b"csram", "missing mandatory window: csram"), (b"eem", None)):
        if key == b"eem" and key not in names:
            continue
        i = names.index(key)
        replacement = dict(node, **{
            "reg-names": b"\0".join(names[:i] + names[i + 1:]) + b"\0",
            "reg": node["reg"][:i * reg_width] + node["reg"][(i + 1) * reg_width:],
        })
        check_fixture(nodes, path, replacement, error)
    check_fixture(nodes, path, dict(node, **{"vproc1-supply": b"\0" * 4}), "invalid regulator reference: vproc1")
    check_fixture(nodes, path, dict(node, **{"reg-names": b"\0".join(names[:1] + names[:-1]) + b"\0"}),
                  "duplicate resource name")


def check_fixture(nodes, path, replacement, error):
    try:
        inspect_nodes({**nodes, path: replacement})
    except ValueError as exc:
        need(str(exc) == error, f"unexpected fixture result: {exc}")
    else:
        need(error is None, f"fixture was accepted: {error}")


def inspect_config(image):
    data = gzip.decompress(image.read_bytes())
    start = data.index(b"IKCFG_ST") + 8
    cfg = set(gzip.decompress(data[start:data.index(b"IKCFG_ED", start)]).splitlines())
    for key in (b"CONFIG_ARCH_MEDIATEK=y", b"CONFIG_REGULATOR=y", b"# CONFIG_ARM_MT6893_MCUPM_CPUFREQ is not set"):
        need(key in cfg, f"unexpected config: {key.decode()}")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("kernel_apk", type=Path)
    p.add_argument("vmlinuz", type=Path, help="saved r25 Image.gz")
    args = p.parse_args()
    with tarfile.open(args.kernel_apk, "r:gz", ignore_zeros=True) as apk:
        dtb, = [m for m in apk if m.isfile() and m.name.endswith("/mt6893-oneplus-denniz.dtb")]
        nodes = parse_dtb(apk.extractfile(dtb).read())
    path, names = inspect_nodes(nodes)
    test_fixtures(nodes, path, names)
    inspect_config(args.vmlinuz)
    print("PASS: MCUPM register windows, four regulator references, and baseline config")
    print("PASS: missing mandatory window, bad reference, duplicate name rejected; optional window accepted")
    print("CPU bin, live regulator state, and firmware readiness: unknown. No phone access.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, IndexError, OSError, struct.error, tarfile.TarError) as error:
        raise SystemExit(f"FAIL: {error}") from None
