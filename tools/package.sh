#!/bin/bash
# Zip dist/NightOwl the way the launcher expects. Usage: tools/package.sh 2.0.0 (must match VERSION in net.gd)
cd "$(dirname "$0")/.."; [ -f tools/local.env ] && . tools/local.env; PY=${PY:-python}
grep -q "const VERSION := \"$1\"" net.gd || { echo "net.gd has another version"; exit 1; }
[ -f dist/NightOwlLauncher.exe ] || { echo "run launcher/build_launcher.cmd first"; exit 1; }
"$PY" - "$1" <<'P'
import sys,zipfile,hashlib,json,os,shutil
v=sys.argv[1]; o="dist/release"; os.makedirs(o,exist_ok=True); z=o+"/NightOwl-win64.zip"
with zipfile.ZipFile(z,"w",zipfile.ZIP_DEFLATED,compresslevel=9) as f:
    for n in ["NightOwl.exe","NightOwl.pck","steam_api64.dll","steam_appid.txt"]: f.write("dist/NightOwl/"+n,n)
shutil.copy("dist/NightOwlLauncher.exe",o)
h=lambda p:hashlib.sha256(open(p,"rb").read()).hexdigest()
a,b=h(z),h(o+"/NightOwlLauncher.exe")
json.dump({"game":"Night Owl","version":v,"tag":"v"+v,"asset":"NightOwl-win64.zip","size":os.path.getsize(z),"sha256":a,"launcher_sha256":b,"steam_appid":480},open(o+"/manifest.json","w"),indent=2)
open(o+"/SHA256SUMS.txt","w",newline="\n").write(f"{a}  NightOwl-win64.zip\n{b}  NightOwlLauncher.exe\n")
P
cat dist/release/SHA256SUMS.txt; ls -l dist/release
