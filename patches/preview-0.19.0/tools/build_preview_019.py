#!/usr/bin/env python3
"""Offline packager for the SYNC ELEVEN SOCCER 0.19.0 Preview project.

Based on the project's tools/build_preview_apk.py. Unlike that historical
script, this takes the signed 0.18.0 Preview APK as its runtime, preserves
its public certificate and modifies only the two manifest version fields.
Never creates a key. The passphrase is read from a file, not command line.

  python3 build_preview_019.py check OLD.apk
  python3 build_preview_019.py unsigned OLD.apk GODOT_ANDROID_EXPORT.zip UNSIGNED.apk
  python3 build_preview_019.py sign OLD.apk UNSIGNED.apk NEW.apk ENCRYPTED_KEY.pem PASSWORD_FILE
  python3 build_preview_019.py build OLD.apk GODOT_ANDROID_EXPORT.zip NEW.apk ENCRYPTED_KEY.pem PASSWORD_FILE
  python3 build_preview_019.py check NEW.apk [GODOT_ANDROID_EXPORT.zip]
"""
import argparse, hashlib, io, mmap, os, shutil, struct, tempfile, zipfile
from pathlib import Path
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding

PACKAGE = 'com.sync30.syncelevensoccer.preview'
CERT_SHA = '25978d875fd104ace5c0af7a3846848f40b81a1c52bf02629de962211fda5399'
BASE = (PACKAGE, '0.18.0', 20)
TARGET = (PACKAGE, '0.19.0', 21)
LIMIT = 600 * 1024 * 1024
MAGIC = b'APK Sig Block 42'
def require(s, reason):
    if not s:
        raise ValueError(reason)
def u32(n): return struct.pack('<I', n)
def u64(n): return struct.pack('<Q', n)
def lp(b): return u32(len(b)) + b
def read_lp(b, pos=0):
    length = struct.unpack_from('<I', b, pos)[0]
    end = pos+4+length
    require(end <= len(b), 'Invalid APK signature record length')
    return b[pos+4:end], end

def parse_manifest(b, *, upgrade=False):
    """Read actual manifest attributes, preserving pool indices, namespace and provider metadata."""
    header = struct.unpack_from('<HHI', b)
    require(header == (3,8,len(b)), 'Unexpected Android manifest')
    typ, hs, size, n, sty, flags, st, _ = struct.unpack_from('<HHI5I', b, 8)
    require(typ == 1 and not sty and flags == 0, 'Expected unstyled UTF16 Android string pool')
    strings = []
    for i in range(n):
        pos = 8+st+struct.unpack_from('<I', b, 8+hs+4*i)[0]
        length = struct.unpack_from('<H', b, pos)[0]
        require(length < 0x8000, 'Unusual UTF16 length in manifest')
        strings.append((b[pos+2:pos+2+length*2].decode('utf-16le'), pos+2))
    p = 8+size
    while p < len(b):
        t, h, s = struct.unpack_from('<HHI', b, p)
        require(8 <= h <= s <= len(b)-p, 'Invalid Android XML chunk')
        if t == 0x102:
            _, nm, start, step, count = struct.unpack_from('<II3H', b, p+16)
            if strings[nm][0] == 'manifest':
                values = {}
                for i in range(count):
                    off = p+16+start+i*step
                    _, name, raw, _, _, vtype, val = struct.unpack_from('<IIIHBBI', b, off)
                    k = strings[name][0]
                    if k in ('package', 'versionName'):
                        require(vtype == 3 and raw in (0xffffffff,val), 'Unexpected string attribute')
                        values[k] = strings[val]
                    elif k == 'versionCode':
                        require(vtype in (16,17) and raw == 0xffffffff, 'Unexpected code attribute')
                        values[k] = (val, off+16)
                ident = tuple(values[k][0] for k in ('package','versionName','versionCode'))
                if not upgrade: return ident
                require(ident == BASE, 'Use the 0.18.0 Preview Android runtime')
                require(len(TARGET[1]) == len(BASE[1]), 'Version must fit existing string')
                result = bytearray(b)
                k = values['versionName'][1]
                result[k:k+len(BASE[1])*2] = TARGET[1].encode('utf-16le')
                struct.pack_into('<I',result,values['versionCode'][1],TARGET[2])
                require(parse_manifest(result) == TARGET, 'Manifest upgrade failed')
                return bytes(result)
        p += s
    raise ValueError('Missing manifest element')

def zip_index(b):
    end = b.rfind(b'PK\x05\x06', max(0,len(b)-65557))
    require(end >= 0 and end+22+struct.unpack_from('<H',b,end+20)[0] == len(b), 'Missing EOCD')
    cdlen, cd = struct.unpack_from('<II',b,end+12)
    require(cd+cdlen == end and b[cd:cd+4] == b'PK\x01\x02', 'Invalid ZIP index')
    return cd, end

def digest(b, start, cd, end):
    """APK Signature Scheme v2 SHA-256 digest, streaming 1 MiB chunks."""
    hashes_ = []
    def add(chunk):
        hashes_.append(hashlib.sha256(b'\xa5'+u32(len(chunk))+chunk).digest())
    for lo,hi in [(0,start), (cd,end)]:
        for i in range(lo,hi,1048576):
            add(b[i:min(i+1048576,hi)])
    eo = bytearray(b[end:])
    struct.pack_into('<I',eo,16,start)
    add(eo)
    return hashlib.sha256(b'\x5a'+u32(len(hashes_))+b''.join(hashes_)).digest()

def verify_signature(path):
    with path.open('rb') as f, mmap.mmap(f.fileno(),0, access=mmap.ACCESS_READ) as b:
        cd, end = zip_index(b)
        require(b[cd-16:cd] == MAGIC, 'APK signing block absent')
        size = struct.unpack_from('<Q',b,cd-24)[0]
        start = cd-size-8
        require(0 < start < cd-24 and struct.unpack_from('<Q',b,start)[0] == size, 'Invalid signing block')
        k = start+8
        value = None
        while k < cd-24:
            length, tag = struct.unpack_from('<QI',b,k)
            require(4 <= length <= cd-24-k-8, 'Invalid APK signer block length')
            if tag == 0x7109871a:
                require(value is None, 'Duplicate APK v2 signature')
                value = b[k+12:k+8+length]
            k += 8+length
        require(k == cd-24 and value, 'Expected v2 signer')
        signers, total = read_lp(value)
        signer, off = read_lp(signers)
        require(total == len(value) and off == len(signers), 'Expected one signer')
        signed, off = read_lp(signer)
        siglist, off = read_lp(signer,off)
        pub, off = read_lp(signer,off)
        require(off == len(signer), 'Malformed APK signer')
        sigrec, _ = read_lp(siglist)
        sig, _ = read_lp(sigrec,4)
        digests, off = read_lp(signed)
        certs, off = read_lp(signed,off)
        cert_der, _ = read_lp(certs)
        cert = x509.load_der_x509_certificate(cert_der)
        require(cert.fingerprint(hashes.SHA256()).hex() == CERT_SHA, 'Unexpected Preview signing identity')
        require(cert.public_key().public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo) == pub, 'Signer key mismatch')
        drec, _ = read_lp(digests)
        require(drec[:4] == sigrec[:4] == u32(0x103), 'Expected RSA PKCS1 SHA-256')
        cert.public_key().verify(sig,signed,padding.PKCS1v15(),hashes.SHA256())
        claimed, _ = read_lp(drec,4)
        require(claimed == digest(b,start,cd,end), 'APK digest mismatch')
        return cert_der, pub

def check_base(path):
    with zipfile.ZipFile(path) as z:
        require(parse_manifest(z.read('AndroidManifest.xml')) == BASE, 'Unexpected source APK')
        require('lib/arm64-v8a/libgodot_android.so' in z.namelist(), 'Missing Godot ARM64')
    return verify_signature(path)

def sparse(records):
    head = b'GDPC'+struct.pack('<5I',4,4,8,0,6)+u64(0)+u64(104)+bytes(64)
    return head+u32(len(records))+b''.join(records)

def sparse_record(name,data):
    name = name.encode('utf8')
    path = name+bytes(-len(name)%4)
    return lp(path)+u64(0)+u64(len(data))+hashlib.md5(data).digest()+u32(0)

def add_file(z, name, data, store=False):
    info = zipfile.ZipInfo(name,date_time=(2026,12,30,12,0,0))
    info.compress_type = zipfile.ZIP_STORED if store else zipfile.ZIP_DEFLATED
    if store:
        alignment = 16384 if name.endswith('.so') else 4
        pad = (-(z.fp.tell()+30+len(name.encode())+6)) % alignment
        info.extra = struct.pack('<HHH',0xd935,pad+2,alignment)+bytes(pad)
    z.writestr(info, data, compresslevel=6)

def build_unsigned(base, pack, dest):
    check_base(base)
    with zipfile.ZipFile(base) as old, zipfile.ZipFile(pack) as source, zipfile.ZipFile(dest,'x',allowZip64=False) as z:
        names = [f.filename for f in source.infolist() if not f.is_dir()]
        require(len(names) > 30 and len(names) == len(set(names)) and 'project.binary' in names, 'Expected a full Android export ZIP')
        for f in old.infolist():
            n = f.filename
            if n.startswith('META-INF/') and n.upper().endswith(('.RSA','.DSA','.SF','MANIFEST.MF','.EC')): continue
            if n.startswith('assets/') and not (n=='assets/_cl_' or n.startswith('assets/dexopt/')): continue
            data = old.read(f)
            if n == 'AndroidManifest.xml': data = parse_manifest(data,upgrade=True)
            add_file(z,n,data,f.compress_type==zipfile.ZIP_STORED)
        records = []
        for n in names:
            require(not (n.startswith(('/', 'dexopt/')) or '..' in n.split('/') or n in ('_cl_', 'assets.sparsepck') or n.lower().endswith(('.pem','.key','.jks','.p12','.keystore','.apk'))), 'Forbidden path in Android export')
            data = source.read(n)
            records.append(sparse_record(n,data))
            add_file(z,'assets/'+n,data,n.endswith(('.scn','.res','.stex','.pck','.glb','.ogg','.mp3','.oggvorbisstr','.mp3str')))
        add_file(z,'assets/assets.sparsepck',sparse(records),True)
    require(dest.stat().st_size < LIMIT, 'APK exceeds updater limit')
    print('Unsigned staging APK', len(records), 'Godot resources', dest.stat().st_size, 'bytes', flush=True)

def sign(base, unsigned, output, key_path, pass_path):
    cert_der, pub = check_base(base)
    with zipfile.ZipFile(unsigned) as z:
        require(parse_manifest(z.read('AndroidManifest.xml')) == TARGET,'Version mismatch')
    key = serialization.load_pem_private_key(key_path.read_bytes(),password=pass_path.read_bytes().strip())
    require(key.public_key().public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo) == pub, 'Wrong Preview private key')
    with unsigned.open('rb') as f, mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as b:
        cd,end = zip_index(b)
        require(b[cd-16:cd] != MAGIC, 'Expected unsigned APK')
        d = digest(b,cd,cd,end)
        alg = u32(0x0103)
        signed = lp(lp(alg+lp(d)))+lp(lp(cert_der))+lp(b'')
        sig = key.sign(signed,padding.PKCS1v15(),hashes.SHA256())
        value = lp(lp(lp(signed)+lp(lp(alg+lp(sig)))+lp(pub)))
        pair = u64(len(value)+4)+u32(0x7109871a)+value
        size = len(pair)+24
        block = u64(size)+pair+u64(size)+MAGIC
        eocd = bytearray(b[end:])
        struct.pack_into('<I',eocd,16,cd+len(block))
        with output.open('xb') as out:
            for i in range(0,cd,1048576):
                out.write(b[i:min(cd,i+1048576)])
            out.write(block)
            out.write(b[cd:end])
            out.write(eocd)

def check(path, pack=None):
    verify_signature(path)
    with zipfile.ZipFile(path) as z:
        ident = parse_manifest(z.read('AndroidManifest.xml'))
        require(ident in (BASE,TARGET),'Wrong Android manifest')
        require('lib/arm64-v8a/libgodot_android.so' in z.namelist(), 'Missing Godot ARM64')
        require(len(z.namelist()) == len(set(z.namelist())), 'Duplicate APK entry')
        require(path.stat().st_size <= LIMIT, 'APK exceeds 600 MiB updater limit')
        records = []
        for f in z.infolist():
            data = z.read(f)
            n = f.filename
            if n.startswith('assets/') and n not in ('assets/_cl_','assets/assets.sparsepck') and not n.startswith('assets/dexopt/'):
                records.append(sparse_record(n[7:],data))
        require(z.read('assets/assets.sparsepck') == sparse(records), 'Godot sparse index mismatch')
        if pack:
            with zipfile.ZipFile(pack) as src:
                original = [sparse_record(f.filename,src.read(f)) for f in src.infolist() if not f.is_dir()]
            require(original == records, 'Export pack mismatch')
    with path.open('rb') as f: sha = hashlib.file_digest(f,'sha256').hexdigest()
    print('Signature v2 and ZIP CRC valid. Package, version, code:',*ident)
    print('Certificate SHA256:',CERT_SHA)
    print('Verified Godot sparse entries:',len(records))
    print('APK SHA256:',sha)
    print('Bytes:',path.stat().st_size)

def main():
    parser = argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest='op',required=True)
    for op,names in [('build','base pack output key password'),('unsigned','base pack output'),('sign','base unsigned output key password'),('check','apk')]:
        p = sub.add_parser(op)
        for k in names.split(): p.add_argument(k,type=Path)
        if op=='check':p.add_argument('pack',type=Path,nargs='?')
    a = parser.parse_args()
    if a.op == 'check':
        check(a.apk,a.pack)
        return
    a.output.parent.mkdir(exist_ok=True,parents=True)
    require(not a.output.exists(), 'Refusing to overwrite an existing destination')
    with tempfile.TemporaryDirectory(dir=a.output.parent,prefix='.apk-stage-') as tmp:
        tmp = Path(tmp)
        if a.op in ('unsigned','build'):
            stage = tmp/'unsigned.apk'
            build_unsigned(a.base,a.pack,stage)
        else:
            stage = a.unsigned
        if a.op != 'unsigned':
            signed = tmp/'signed.apk'
            sign(a.base,stage,signed,a.key,a.password)
            check(signed,getattr(a,'pack',None))
            stage = signed
        os.link(stage,a.output)

if __name__ == '__main__':
    main()
