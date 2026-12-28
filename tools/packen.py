"""Baut build/KartVR.apk ohne Gradle: Hülle (Programm, Bibliotheken) aus fertig/KartVR.apk, Inhalt frisch aus Godot.
Reicht, solange sich nur Skripte, Modelle, Shader und Klänge ändern. Für Rechte, Symbol oder eine neue Godot-Version Bauen.cmd nehmen.
Aufruf: python tools/packen.py <godot.exe> <android-sdk/build-tools/version> <java.exe> <debug.keystore>"""
import hashlib, os, re, struct, subprocess, sys, zipfile

godot, tools, java, key = sys.argv[1:5]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
build = os.path.join(root, "build")
os.makedirs(build, exist_ok=True)
content, raw, app = (os.path.join(build, n) for n in ("inhalt.zip", "roh.tmp", "KartVR.apk"))
preset = open(os.path.join(root, "export_presets.cfg"), encoding="utf8").read()
code = int(re.search(r"version/code=(\d+)", preset)[1])
name = re.search(r'version/name="([^"]+)"', preset)[1]

if os.path.exists(content):
    os.remove(content)
subprocess.run([godot, "--headless", "--path", root, "--xr-mode", "off", "--export-pack", "Quest 3", content],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def manifest(data):
    """Setzt Versionsnummer und Versionsname im binären AndroidManifest."""
    data = bytearray(data)
    pool = 8
    count, _, flags, strings = struct.unpack_from("<4I", data, pool + 8)
    assert not flags & 0x100, "Zeichenketten in UTF-8 nicht vorgesehen"
    where = [pool + strings + o for o in struct.unpack_from("<%dI" % count, data, pool + 28)]
    def text(i):
        size = struct.unpack_from("<H", data, where[i])[0]
        return data[where[i] + 2:where[i] + 2 + size * 2].decode("utf-16le")
    at = pool + struct.unpack_from("<I", data, pool + 4)[0]
    while at < len(data):
        kind, _, size = struct.unpack_from("<HHI", data, at)
        if kind == 0x0102 and text(struct.unpack_from("<I", data, at + 20)[0]) == "manifest":
            for i in range(struct.unpack_from("<H", data, at + 28)[0]):
                a = at + 36 + i * 20
                _, label, _, _, value = struct.unpack_from("<IIIII", data, a)
                if text(label) == "versionCode":
                    struct.pack_into("<I", data, a + 16, code)
                elif text(label) == "versionName":
                    assert len(text(value)) == len(name), "Versionsname muss gleich lang bleiben"
                    data[where[value] + 2:where[value] + 2 + len(name) * 2] = name.encode("utf-16le")
            return bytes(data)
        at += size
    raise SystemExit("Manifest nicht verstanden")


def index(files):
    """Das Inhaltsverzeichnis, das Godot auf Android erwartet (PCK 4, Dateien liegen einzeln daneben)."""
    out = struct.pack("<4s5I2Q", b"GDPC", 4, 4, 7, 2, 6, 0, 104) + bytes(64) + struct.pack("<I", len(files))
    for path, data in files:
        p = path.encode() + b"\0"
        p += bytes(-len(p) % 4)
        out += struct.pack("<I", len(p)) + p + struct.pack("<2Q", 0, len(data)) + hashlib.md5(data).digest() + bytes(4)
    return out


shell = zipfile.ZipFile(os.path.join(root, "fertig", "KartVR.apk"))
fresh = zipfile.ZipFile(content)
keep = ("assets/_cl_", "assets/dexopt/", "assets/addons/")
with zipfile.ZipFile(raw, "w") as out:
    for info in shell.infolist():
        if info.filename.startswith("assets/") and not info.filename.startswith(keep):
            continue
        data = shell.read(info)
        if info.filename == "AndroidManifest.xml":
            data = manifest(data)
        out.writestr(info.filename, data, info.compress_type)
    files = [(i.filename, fresh.read(i)) for i in fresh.infolist() if not i.is_dir()]
    for path, data in files:
        out.writestr("assets/" + path, data, zipfile.ZIP_STORED if path.endswith(".png") else zipfile.ZIP_DEFLATED)
    out.writestr("assets/assets.sparsepck", index(files), zipfile.ZIP_DEFLATED)
if os.path.exists(app):
    os.remove(app)
subprocess.run([os.path.join(tools, "zipalign.exe"), "-P", "16", "4", raw, app], check=True)
os.remove(raw)
subprocess.run([java, "-jar", os.path.join(tools, "lib", "apksigner.jar"), "sign", "--ks", key, "--ks-pass", "pass:android",
                "--v4-signing-enabled", "false", app], check=True)
print("Fertig: %s, Version %s (%d), %.0f MB, %d Dateien" % (app, name, code, os.path.getsize(app) / 1e6, len(files)))
