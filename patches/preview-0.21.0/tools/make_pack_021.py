#!/usr/bin/env python3
"""Stage a complete Godot 4.8 resource ZIP from verified Preview 0.20.0 and three modified scripts.
The original exported assets remain identical. No key is created or copied."""
import argparse, struct, zipfile
from pathlib import Path
from build_preview_021 import check_base
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("base",type=Path)
parser.add_argument("source",type=Path,help="patch root containing scripts and team")
parser.add_argument("output",type=Path)
a=parser.parse_args()
check_base(a.base)
patch=['team/training.gd','team/training_player.gd','team/keeper_pose.gd','team/restarts.gd']
def binary(old):
 b=bytearray(old);assert b[:4]==b'ECFG';n=struct.unpack_from('<I',b,4)[0]; i=8; changed=0
 for _ in range(n):
  l=struct.unpack_from('<I',b,i)[0];i+=4;name=b[i:i+l].decode();i+=l;l=struct.unpack_from('<I',b,i)[0];i+=4
  if name=='application/config/version':assert b[i+8:i+14]==b'0.20.0';b[i+8:i+14]=b'0.21.0';changed+=1
  elif name=='application/config/android_version_code':assert struct.unpack_from('<I',b,i+4)[0]==22;struct.pack_into('<I',b,i+4,23);changed+=1
  i+=l
 assert changed==2 and i==len(b)
 return bytes(b)
with zipfile.ZipFile(a.base) as z, zipfile.ZipFile(a.output,'x',compression=zipfile.ZIP_STORED) as target:
 for x in z.infolist():
  if not x.filename.startswith('assets/'):continue
  name=x.filename[7:]
  if name in ('_cl_','assets.sparsepck') or name.startswith('dexopt/') or x.is_dir():continue
  if name in [p+'.remap' for p in patch] or name in [p+'c' for p in patch] or name in patch:continue
  d=z.read(x)
  if name=='project.binary':d=binary(d)
  target.writestr(name,d)
 for p in patch:target.write(a.source/p,p)
print("Godot pack ready:",a.output)
