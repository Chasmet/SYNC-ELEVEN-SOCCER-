"""Prepare and test an isolated next-version staging project.
Optionally build the Android test APK with the original 0.5.0 test identity.
This never deploys or publishes. Read docs/REPRISE.md before running."""
import argparse, json, os, re, shutil, subprocess, sys
from pathlib import Path
from urllib.parse import urlparse
import hashlib

ROOT=Path(__file__).resolve().parents[1]
def safe_https(value:str)->str:
    if not value:return ""
    u=urlparse(value)
    if u.scheme!="https" or not u.netloc or u.username or u.password or u.fragment or u.query:
        raise ValueError("Provide a stable HTTPS URL without embedded credentials or query tokens")
    return value
def replace_once(path,pattern,repl):
    txt=path.read_text()
    txt,n=re.subn(pattern,repl,txt,count=1,flags=re.M)
    if n!=1: raise RuntimeError(f"Missing expected version field: {path.name} {pattern}")
    path.write_text(txt)
def run(*args):
    print("+"," ".join(str(a) for a in args),flush=True)
    subprocess.run([str(a) for a in args],check=True)
p=argparse.ArgumentParser()
p.add_argument("--version-name",required=True)
p.add_argument("--version-code",required=True,type=int)
p.add_argument("--stage",required=True,type=Path)
p.add_argument("--channel-url",default="")
p.add_argument("--apk-url",default="")
p.add_argument("--prepare-only",action="store_true")
p.add_argument("--runtime-apk",type=Path)
p.add_argument("--key-pem",type=Path)
p.add_argument("--out",type=Path)
p.add_argument("--godot",default="godot")
a=p.parse_args()
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+",a.version_name):p.error("Use x.y.z")
prev=int(re.search(r'^version/code=(\d+)',(ROOT/'export_presets.cfg').read_text(),re.M)[1])
if a.version_code<=max(6,prev):p.error("versionCode must exceed source preset and all installed revisions")
channel=safe_https(a.channel_url); apk_url=safe_https(a.apk_url)
stage=a.stage.resolve()
if stage.exists() or stage==ROOT or ROOT in stage.parents:p.error("stage must be a new directory outside the source repository")
if not a.prepare_only:
    if not all([a.runtime_apk,a.key_pem,a.out]):p.error("APK build requires runtime APK, original signing key and output directory")
    if not a.runtime_apk.is_file() or not a.key_pem.is_file() or not a.key_pem.with_suffix(".cert.der").is_file():p.error("Original runtime APK or original signing key/certificate missing")
    if a.out.resolve()==ROOT or ROOT in a.out.resolve().parents:p.error("Output must be outside source repository")
shutil.copytree(ROOT,stage,ignore=shutil.ignore_patterns(".git",".godot","builds","*.apk","*.aab","*.pck","*.bundle","*.pem","*.key","*.jks","*.keystore","*.p12",".training_signing","__pycache__"))
replace_once(stage/'project.godot',r'^config/version=.*$',f'config/version="{a.version_name}"')
replace_once(stage/'export_presets.cfg',r'^version/name=.*$',f'version/name="{a.version_name}"')
replace_once(stage/'export_presets.cfg',r'^version/code=.*$',f'version/code={a.version_code}')
u=stage/'scripts/updater.gd'
replace_once(u,r'^const VERSION_CODE := .*$', f'const VERSION_CODE := {a.version_code}')
replace_once(u,r'^const VERSION_NAME := .*$', f'const VERSION_NAME := "{a.version_name}"')
replace_once(u,r'^const PACKAGE := .*$', 'const PACKAGE := "com.sync30.footballlab.training"')
# Configure a default HTTPS channel only when the owner supplied an actual URL.
if channel:
    txt=u.read_text()
    old='''\tvar cfg := ConfigFile.new()
\tif cfg.load(CONFIG) == OK:
\t\tchannel.text = cfg.get_value("update","url","")
\t\tif not channel.text.is_empty():
\t\t\tcall_deferred("check_updates")'''
    new=f'''\tchannel.text = "{channel}"
\tvar cfg := ConfigFile.new()
\tif cfg.load(CONFIG) == OK:
\t\tchannel.text = cfg.get_value("update","url",channel.text)
\tif not channel.text.is_empty():
\t\tcall_deferred("check_updates")'''
    if old not in txt: raise RuntimeError("Updater block changed: review integration before building")
    u.write_text(txt.replace(old,new,1))
print("STAGED",stage,"version",a.version_name,"versionCode",a.version_code,"package com.sync30.footballlab.training")
if a.prepare_only:sys.exit(0)
out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
run(a.godot,"--headless","--path",stage,"--editor","--import","--quit")
run(a.godot,"--headless","--path",stage,"--script","res://tests/test_team.gd","--fixed-fps","60")
run(a.godot,"--headless","--path",stage,"--script","res://tests/test_dribble.gd","--fixed-fps","60")
export=out/f"training-{a.version_name}-export.zip"
run(a.godot,"--headless","--path",stage,"--export-pack","Android",export)
apk=out/f"CHK-Football-Lab-Training-{a.version_name}-arm64.apk"
run(sys.executable,stage/"tools/build_update_apk.py",a.runtime_apk.resolve(),export,apk,a.key_pem.resolve(),a.version_name,a.version_code)
digest=hashlib.sha256(apk.read_bytes()).hexdigest()
print("APK SHA-256:",digest)
if apk_url:
    data={"package":"com.sync30.footballlab.training","version_code":a.version_code,"version_name":a.version_name,"apk_url":apk_url,"sha256":digest}
    (out/"update.json").write_text(json.dumps(data,indent=2)+"\n")
    print("Manifest staged; publish APK and metadata only after Android installation is verified.")

