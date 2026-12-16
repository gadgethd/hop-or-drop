"""Complete the Android resource table before alignment and signing."""

import sys
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

directory = "res/mipmap-anydpi-v26/"
with ZipFile(sys.argv[1], "a") as apk:
    target = directory + "themed_icon.xml"
    if target not in apk.namelist():
        apk.writestr(ZipInfo(target), apk.read(directory + "icon.xml"), ZIP_DEFLATED)
