"""Repack the user's existing Godot 4.8 Android runtime with a new Godot Android export ZIP.
Produces a separately named test application, Android APK Signature Scheme v2 (RSA SHA-256).
Requires Python cryptography. No old private signing key is needed or included.
Usage: python build_update_apk.py OLD_APK GODOT_EXPORT_ZIP OUT_APK PRIVATE_TEST_KEY VERSION_NAME VERSION_CODE
Requires the original 0.5.0 test key and certificate. Never generates a new key.
"""
import sys, re, struct as S, zipfile as Z, hashlib as H, pathlib, datetime, os
from cryptography import x509
from cryptography.x509.oid import NameOID
from cryptography.hazmat.primitives import hashes,serialization
from cryptography.hazmat.primitives.asymmetric import padding,rsa
from cryptography.hazmat.primitives.serialization import Encoding,PublicFormat
if len(sys.argv)!=7:
    raise SystemExit("Usage: build_update_apk.py OLD_APK GODOT_EXPORT_ZIP OUT_APK KEY_PEM VERSION_NAME VERSION_CODE")
old,pack,out,keyfile=map(pathlib.Path,sys.argv[1:5])
version_name=sys.argv[5]
version_code=int(sys.argv[6])
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+",version_name) or version_code<=6 or version_code>2100000000:
    raise SystemExit("Invalid version; choose a versionCode higher than every previously published test")
BASE_APK_SHA="e794287445760996f18f250819e4439667af80fcccc182bff8895edee55b4be6"
CERT_SHA="f9aacdcdf637d9e4571beaafee1fcc4a11c4ccece65d151918950eef433a09e6"
if H.sha256(old.read_bytes()).hexdigest()!=BASE_APK_SHA:
    raise SystemExit("Wrong Android runtime source; use the verified original 0.4.0 APK")
certpath=keyfile.with_suffix(".cert.der")
if not keyfile.is_file() or not certpath.is_file():
    raise SystemExit("Signing key/cert missing; recover the existing encrypted backup. Do not generate a key.")
key=serialization.load_pem_private_key(keyfile.read_bytes(),password=None)
cert=x509.load_der_x509_certificate(certpath.read_bytes())
if cert.fingerprint(hashes.SHA256()).hex()!=CERT_SHA or cert.public_key().public_bytes(Encoding.DER,PublicFormat.SubjectPublicKeyInfo)!=key.public_key().public_bytes(Encoding.DER,PublicFormat.SubjectPublicKeyInfo):
    raise SystemExit("Signing identity mismatch. Stop; recover original key and certificate.")
u32=lambda x:S.pack('<I',x)
u64=lambda x:S.pack('<Q',x)
lp=lambda x:u32(len(x))+x

def manifest(b):
    # Rebuild the UTF-16 Android binary XML string pool without shifting existing indices.
    off=8
    typ,hs,sz=S.unpack_from('<HHI',b,off)
    assert typ==1
    n,sty,flags,start,sty_start=S.unpack_from('<5I',b,off+8)
    assert not sty and flags==0
    strs=[]
    for i in range(n):
        pos=off+start+S.unpack_from('<I',b,off+hs+4*i)[0]
        length=S.unpack_from('<H',b,pos)[0]
        strs.append(b[pos+2:pos+2+length*2].decode('utf-16le'))
    original=strs[:]
    for i,v in enumerate(strs):
        if v=='0.4.0': strs[i]=version_name
        elif v=='com.sync30.footballlab': strs[i]='com.sync30.footballlab.training'
        elif v=='com.sync30.footballlab.fileprovider': strs[i]='com.sync30.footballlab.training.fileprovider'
    start_auth=len(strs); strs.append('com.sync30.footballlab.training.androidx-startup')
    label_index=len(strs); strs.append('CHK Football Training')
    rest=bytearray(b[off+sz:]); chunks=[]; p=0; dropping=False
    while p<len(rest):
        t,h,s=S.unpack_from('<HHI',rest,p)
        c=bytearray(rest[p:p+s]); p+=s
        if t==0x102:
            ns,nm,astart,asize,acount,_,_,_=S.unpack_from('<II6H',c,16)
            name=original[nm]; provider_init=False
            attrs=[]
            for j in range(acount):
                a=16+astart+j*asize
                ns,nam,raw,vsz,res,vtyp,val=S.unpack_from('<IIIHBBI',c,a)
                key=original[nam]; attrs.append((a,key,vtyp,val))
                if key=='name' and vtyp==3 and original[val]=='androidx.startup.InitializationProvider': provider_init=True
                if name=='uses-permission' and key=='name' and vtyp==3 and original[val]=='android.permission.REQUEST_INSTALL_PACKAGES': dropping=True
            if dropping: continue
            for a,k,vtyp,val in attrs:
                if name=='manifest' and k=='versionCode': S.pack_into('<I',c,a+16,version_code)
                if name=='provider' and provider_init and k=='authorities':
                    S.pack_into('<I',c,a+8,start_auth);S.pack_into('<I',c,a+16,start_auth)
                if name=='application' and k=='label':
                    S.pack_into('<I',c,a+8,label_index);c[a+15]=3;S.pack_into('<I',c,a+16,label_index)
        elif t==0x103 and dropping:
            dropping=False
            continue
        chunks.append(c)
    data=b''; offsets=[]
    for s in strs:
        offsets.append(len(data));raw=s.encode('utf-16le')
        data+=S.pack('<H',len(raw)//2)+raw+b'\0\0'
    data+=b'\0'*((-len(data))%4)
    header_size=28; st=header_size+4*len(strs)
    pool=S.pack('<HHI5I',1,header_size,st+len(data),len(strs),0,0,st,0)+b''.join(map(u32,offsets))+data
    content=pool+b''.join(chunks)
    return S.pack('<HHI',3,8,8+len(content))+content

def sparse(entries):
    # Godot pack version 4, directory format and sparse flags match 4.8 runtime in source APK.
    head=b'GDPC'+S.pack('<5I',4,4,8,0,6)+u64(0)+u64(104)+bytes(64)
    assert len(head)==104
    records=[]
    for name,data in entries:
        path=name.encode();path+=b'\0'*((-len(path))%4)
        records.append(lp(path)+u64(0)+u64(len(data))+H.md5(data).digest()+u32(0))
    return head+u32(len(records))+b''.join(records)

def write_entry(z,name,data,store=False):
    info=Z.ZipInfo(name,date_time=(2026,12,28,12,0,0))
    info.compress_type=Z.ZIP_STORED if store else Z.ZIP_DEFLATED
    if store:
        # Keep APK file assets and resources aligned for mmap / AssetManager.
        pad=(-((z.fp.tell()+30+len(name.encode())+4)))%4
        info.extra=S.pack('<HH',0xd935,pad)+bytes(pad)
    z.writestr(info,data)

with Z.ZipFile(old) as base,Z.ZipFile(pack) as resources:
    entries=[(f.filename,resources.read(f)) for f in resources.infolist() if not f.is_dir()]
    assert len(entries)>30 and any(n=='project.binary' for n,_ in entries)
    out.parent.mkdir(parents=True,exist_ok=True)
    unsigned=out.with_suffix('.unsigned.apk')
    with Z.ZipFile(unsigned,'w',allowZip64=False,compresslevel=6) as z:
        for i in base.infolist():
            n=i.filename
            if n.startswith('META-INF/') and n.upper().endswith(('.RSA','.DSA','.SF','MANIFEST.MF','.EC')):continue
            if n.startswith('assets/') and not (n=='assets/_cl_' or n.startswith('assets/dexopt/')):continue
            data=base.read(i)
            if n=='AndroidManifest.xml':data=manifest(data)
            write_entry(z,n,data,i.compress_type==Z.ZIP_STORED)
        for n,b in entries: write_entry(z,'assets/'+n,b,n.endswith(('.scn','.ctex','.res','.stex','.pck','.glb')))
        write_entry(z,'assets/assets.sparsepck',sparse(entries),True)

# APK Signing Scheme v2: each section is independently chunked in one-megabyte pieces.
def split_zip(b):
    e=b.rfind(b'PK\x05\x06')
    assert e>=0 and e+22+S.unpack_from('<H',b,e+20)[0]==len(b)
    cd=S.unpack_from('<I',b,e+16)[0]
    return cd,e
def digest(sections):
    chunks=[]
    for sec in sections:
        for pos in range(0,len(sec),1024*1024):
            chunk=sec[pos:pos+1024*1024]
            chunks.append(H.sha256(b'\xa5'+u32(len(chunk))+chunk).digest())
    return H.sha256(b'\x5a'+u32(len(chunks))+b''.join(chunks)).digest()
b=unsigned.read_bytes(); cd,e=split_zip(b)
d=digest([b[:cd],b[cd:e],b[e:]])
alg=u32(0x0103)
signed=lp(lp(alg+lp(d)))+lp(lp(cert.public_bytes(Encoding.DER)))+lp(b'')
sig=key.sign(signed,padding.PKCS1v15(),hashes.SHA256())
signer=lp(signed)+lp(lp(alg+lp(sig)))+lp(key.public_key().public_bytes(Encoding.DER,PublicFormat.SubjectPublicKeyInfo))
value=lp(lp(signer))
pair=u64(len(value)+4)+u32(0x7109871a)+value
size=len(pair)+24
block=u64(size)+pair+u64(size)+b'APK Sig Block 42'
eocd=bytearray(b[e:]);S.pack_into('<I',eocd,16,cd+len(block))
out.write_bytes(b[:cd]+block+b[cd:e]+eocd)
unsigned.unlink()
# Verify signing block, signature and recomputed digest from resulting artifact.
a=out.read_bytes(); cd2,e2=split_zip(a)
assert a[cd2-16:cd2]==b'APK Sig Block 42'
s2=S.unpack_from('<Q',a,cd2-24)[0]; start=cd2-s2-8
assert start==cd and S.unpack_from('<Q',a,start)[0]==s2
pair_len=S.unpack_from('<Q',a,start+8)[0]; assert S.unpack_from('<I',a,start+16)[0]==0x7109871a
def read_lp(x,pos=0):
    l=S.unpack_from('<I',x,pos)[0];return x[pos+4:pos+4+l],pos+4+l
value2=a[start+20:start+16+pair_len]
signers,_=read_lp(value2); signer2,_=read_lp(signers); signed2,p=read_lp(signer2); siglist,p=read_lp(signer2,p); pub,p=read_lp(signer2,p)
rec,_=read_lp(siglist); assert S.unpack_from('<I',rec)[0]==0x103
sbytes,_=read_lp(rec,4)
serialization.load_der_public_key(pub).verify(sbytes,signed2,padding.PKCS1v15(),hashes.SHA256())
digseq,p=read_lp(signed2); drec,_=read_lp(digseq); actual_digest,_=read_lp(drec,4)
eo=bytearray(a[e2:]);S.pack_into('<I',eo,16,start)
assert actual_digest==digest([a[:start],a[cd2:e2],eo])
with Z.ZipFile(out) as z:
    assert z.testzip() is None
    assert z.read('assets/assets.sparsepck')==sparse(entries)
    for n,d in entries:
        assert H.md5(z.read('assets/'+n)).digest()==H.md5(d).digest()
print('APK verified: v2 RSA signature, chunk digests, ZIP CRC, sparse asset directory,',len(entries),'resources')
print('Certificate SHA256:',cert.fingerprint(hashes.SHA256()).hex())
print('APK SHA256:',H.sha256(a).hexdigest())
print('Output:',out,'bytes:',len(a))
