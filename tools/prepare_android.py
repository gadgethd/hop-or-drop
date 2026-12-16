"""Finish the unsigned, version-pinned Android template before alignment.

Use the equivalent of android:configChanges="…|assetsPaths" on the one game
activity. The renderer owns the whole UI. Recreating Godot when Android applies
a runtime overlay can terminate its process while the next activity is starting.
The standard Godot export is compiled AXML, so read its Android resource map
and change only the existing configChanges field. Reject unexpected templates.
"""

import copy
import struct
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

CONFIG_CHANGES = 0x0101001F
GODOT_48_MASK = 0x50003FF4
ASSETS_PATHS = 0x80000000


def manifest(source):
    data = bytearray(source)
    xml, offset, length = struct.unpack_from("<HHI", data)
    if xml != 3 or offset != 8 or length != len(data):
        raise ValueError("Unexpected Android binary XML")
    names = ()
    positions = []
    while offset < length:
        kind, header, size = struct.unpack_from("<HHI", data, offset)
        if header < 8 or size < header or offset + size > length:
            raise ValueError("Invalid manifest chunk")
        block = offset + header
        if kind == 0x0180:  # RES_XML_RESOURCE_MAP_TYPE
            names = struct.unpack_from(f"<{(size - header) // 4}I", data, block)
        elif kind == 0x0102:  # RES_XML_START_ELEMENT_TYPE
            first, stride, count = struct.unpack_from("<HHH", data, block + 8)
            if stride != 20 or block + first + count * stride > offset + size:
                raise ValueError("Unexpected attribute layout")
            for index in range(count):
                pos = block + first + stride * index
                label = struct.unpack_from("<I", data, pos + 4)[0]
                if label < len(names) and names[label] == CONFIG_CHANGES:
                    form, value = struct.unpack_from("<BI", data, pos + 15)
                    if form != 0x11 or value != GODOT_48_MASK:
                        raise ValueError("Recheck configChanges in the export template")
                    positions.append(pos + 16)
        offset += size
    if len(positions) != 1:
        raise ValueError(f"Expected one game configChanges field, got {len(positions)}")
    struct.pack_into("<I", data, positions[0], GODOT_48_MASK | ASSETS_PATHS)
    return bytes(data)


def prepare(source, dest):
    if source.resolve() == dest.resolve():
        raise ValueError("Use a separate output path")
    with ZipFile(source) as original, ZipFile(dest, "w") as target:
        for item in original.infolist():
            payload = original.read(item)
            if item.filename == "AndroidManifest.xml":
                payload = manifest(payload)
            target.writestr(copy.copy(item), payload)
        # The 4.8 template maps both resource names to the themed icon but
        # leaves an absent archive entry. Supply the same compiled XML.
        directory = "res/mipmap-anydpi-v26/"
        alias = directory + "themed_icon.xml"
        if alias not in original.namelist():
            target.writestr(ZipInfo(alias), original.read(directory + "icon.xml"), ZIP_DEFLATED)


if __name__ == "__main__":
    prepare(Path(sys.argv[1]), Path(sys.argv[2]))
