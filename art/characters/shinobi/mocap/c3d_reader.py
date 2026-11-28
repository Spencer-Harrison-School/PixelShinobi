"""Minimal C3D marker reader (T-041). Standard library only, so it runs in Blender's Python.

Reads 3D marker trajectories and labels from Intel or DEC (VAX) C3D files, which covers the
ACCAD captures. Analog channels are skipped.

    from c3d_reader import read_c3d
    clip = read_c3d(path)  # {"rate": 120.0, "labels": [...], "frames": [[(x, y, z) or None, ...], ...]}
"""
import struct
from pathlib import Path

INTEL, DEC, MIPS = 84, 85, 86


class _Reader:
    def __init__(self, data, processor):
        self.data = data
        self.processor = processor
        self.endian = ">" if processor == MIPS else "<"

    def i8(self, at):
        return struct.unpack_from("b", self.data, at)[0]

    def u8(self, at):
        return self.data[at]

    def i16(self, at):
        return struct.unpack_from(self.endian + "h", self.data, at)[0]

    def u16(self, at):
        return struct.unpack_from(self.endian + "H", self.data, at)[0]

    def f32(self, at):
        raw = self.data[at:at + 4]
        if self.processor == DEC:
            # VAX F-float: swap the 16-bit words, read as IEEE, then divide by 4.
            value = struct.unpack("<f", bytes((raw[2], raw[3], raw[0], raw[1])))[0]
            return value / 4.0
        return struct.unpack(self.endian + "f", raw)[0]


def _parameters(reader, start):
    """{"GROUP:NAME": value} for the parameter section starting at byte `start`."""
    groups, params = {}, {}
    at = start + 4
    while True:
        name_len = reader.i8(at)
        group_id = reader.i8(at + 1)
        if name_len == 0:
            break
        name_len = abs(name_len)
        name = reader.data[at + 2:at + 2 + name_len].decode("ascii", "replace").strip().upper()
        offset_at = at + 2 + name_len
        offset = reader.i16(offset_at)
        body = offset_at + 2
        if group_id < 0:
            groups[-group_id] = name
        else:
            kind = reader.i8(body)
            ndims = reader.u8(body + 1)
            dims = [reader.u8(body + 2 + i) for i in range(ndims)]
            value_at = body + 2 + ndims
            count = 1
            for d in dims:
                count *= d
            if kind == -1:
                text = reader.data[value_at:value_at + count].decode("ascii", "replace")
                if ndims == 2:
                    width = dims[0]
                    value = [text[i * width:(i + 1) * width].strip() for i in range(dims[1])]
                else:
                    value = text.strip()
            else:
                size = abs(kind)
                read = {1: reader.u8, 2: reader.i16, 4: reader.f32}[size]
                value = [read(value_at + i * size) for i in range(count)]
                if ndims == 0:
                    value = value[0]
            params[(group_id, name)] = value
        if offset == 0:
            break
        at = offset_at + offset
    return {f"{groups.get(g, g)}:{n}": v for (g, n), v in params.items()}


def read_c3d(path):
    data = Path(path).read_bytes()
    param_block = data[0]
    processor = data[(param_block - 1) * 512 + 3]
    reader = _Reader(data, processor)
    points = reader.u16(2)
    analog_per_frame = reader.u16(4)
    first, last = reader.u16(6), reader.u16(8)
    scale = reader.f32(12)
    data_block = reader.u16(16)
    rate = reader.f32(20)
    params = _parameters(reader, (param_block - 1) * 512)
    labels = params.get("POINT:LABELS", [f"M{i}" for i in range(points)])
    labels = (labels if isinstance(labels, list) else [labels])[:points]
    is_float = scale < 0
    step = 4 if is_float else 2
    point_bytes = points * 4 * step
    analog_bytes = analog_per_frame * step
    frames = []
    at = (data_block - 1) * 512
    for _ in range(last - first + 1):
        frame = []
        for p in range(points):
            base = at + p * 4 * step
            if is_float:
                x, y, z, residual = (reader.f32(base + i * 4) for i in range(4))
            else:
                x, y, z = (reader.i16(base + i * 2) * scale for i in range(3))
                residual = reader.i16(base + 6)
            frame.append(None if residual < 0 else (x, y, z))
        frames.append(frame)
        at += point_bytes + analog_bytes
    units = params.get("POINT:UNITS", "mm")
    return {"rate": rate, "labels": labels, "frames": frames, "units": units, "first_frame": first}


if __name__ == "__main__":
    import sys
    clip = read_c3d(sys.argv[1])
    print(clip["rate"], clip["units"], len(clip["frames"]), "frames")
    print(clip["labels"])
    print(clip["frames"][0][:3])
