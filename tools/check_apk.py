"""Check the actual zip, including Godot .remap/.import pointers and payloads."""
from pathlib import Path
import json
import sys
import re
import zipfile

with zipfile.ZipFile(sys.argv[1]) as z:
    names=set(z.namelist())
    assert not any(n.startswith('assets/tests/') or n.endswith(('.keystore','.p12','.jks','.blend')) for n in names)
    audio=json.loads(z.read("assets/audio/bank.json"))
    assert len(audio)>=35
    region_ids=json.loads(z.read("assets/campaign/index.json"))
    levels=[m["id"] for r in region_ids for m in json.loads(z.read("assets/campaign/"+r+".json"))["missions"]]
    assert len(levels)>=12
    files=["art/map_"+level+".png" for level in levels]+["art/title.png","art/blackout.png"]
    files.extend("art/cutter%d.png"%i for i in range(1,7))
    files.extend("audio/"+a["file"] for a in audio.values())
    for asset in files:
        metadata=z.read("assets/"+asset+".import").decode()
        paths=re.findall(r'^path(?:\.\w+)?="res://([^"]+)"',metadata,re.M)
        assert paths,asset
        for path in paths:
            assert z.getinfo("assets/"+path).file_size>100,asset
    print("APK payload verified:",len(levels),"missions,",len(audio),"audio files, map art and Cutter animation")
