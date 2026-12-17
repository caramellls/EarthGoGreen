"""Audit keamanan statis APK rilis EarthGoGreen.

    python scripts/audit_apk.py dist/EarthGoGreen-1.6.2.apk
    python scripts/audit_apk.py app/build/app/outputs/flutter-apk/app-release.apk

Memeriksa manifest hasil kompilasi (izin, komponen exported, backup, cleartext),
signature rilis v2, SDK, serta memastikan tidak ada rahasia atau akun demo di
dalam paket. Exit code 0 = semua pemeriksaan lulus.
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import zipfile
from pathlib import Path

EXPECTED_PACKAGE = "com.earthgogreen.earthgogreen"
EXPECTED_RELEASE_CERT_SHA256 = (
    "1076f29840576c5ed2a6d4806e1ff51252a34435b4b81beba65427b1d78cd7a5"
)
MIN_TARGET_SDK = 35
MIN_SDK = 24

# Izin yang benar-benar dibutuhkan fitur + ACCESS_NETWORK_STATE dari ML Kit
# (pemindaian barcode offline). Tidak ada izin lain yang boleh masuk.
REQUIRED_PERMISSIONS = {
    "android.permission.INTERNET",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.CAMERA",
}
ALLOWED_PERMISSIONS = REQUIRED_PERMISSIONS | {
    "android.permission.ACCESS_NETWORK_STATE",
    # Izin dinamis milik AndroidX Core untuk receiver internal (signature-level).
    f"{EXPECTED_PACKAGE}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION",
}

# Izin sistem yang boleh melindungi komponen exported dari SDK pihak ketiga.
PROTECTED_EXPORTED_PERMISSIONS = {
    "android.permission.DUMP",
    "android.permission.BIND_JOB_SERVICE",
    "com.google.android.gms.auth.api.signin.permission.REVOCATION_NOTIFICATION",
}

FORBIDDEN_ENTRY_PATTERNS = (
    r"(^|/)\.env",
    r"key\.properties$",
    r"\.(jks|keystore|p12|pfx|pem|key)$",
    r"google-services\.json$",
)

SECRET_PATTERNS = {
    "Gemini/Google API key": re.compile(rb"AIza[0-9A-Za-z_-]{30,}"),
    "OAuth client secret": re.compile(rb"GOCSPX-[0-9A-Za-z_-]+"),
    "private key": re.compile(rb"-----BEGIN (?:RSA |EC )?PRIVATE KEY-----"),
    "demo account": re.compile(rb"demo@earthgogreen\.app|demo12345"),
}

BASE_DIR = Path(__file__).resolve().parent.parent
failures: list[str] = []
passes: list[str] = []


def ok(label: str) -> None:
    passes.append(label)
    print(f"[LULUS] {label}")


def fail(label: str) -> None:
    failures.append(label)
    print(f"[GAGAL] {label}")


def find_build_tool(name: str) -> Path | None:
    sdk_roots = []
    for env in ("ANDROID_HOME", "ANDROID_SDK_ROOT"):
        if os.environ.get(env):
            sdk_roots.append(Path(os.environ[env]))
    local = os.environ.get("LOCALAPPDATA")
    if local:
        sdk_roots.append(Path(local) / "Android" / "Sdk")
    for root in sdk_roots:
        tools_dir = root / "build-tools"
        if not tools_dir.is_dir():
            continue
        versions = sorted(
            (p for p in tools_dir.iterdir() if p.is_dir()),
            key=lambda p: [int(x) if x.isdigit() else x for x in re.split(r"[.-]", p.name)],
            reverse=True,
        )
        for version_dir in versions:
            candidate = version_dir / name
            if candidate.exists():
                return candidate
    return None


def run_tool(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    if os.name == "nt" and cmd[0].lower().endswith((".bat", ".cmd")):
        cmd = ["cmd", "/c", *cmd]
    return subprocess.run(
        cmd,
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )


def parse_manifest_xmltree(text: str) -> dict:
    """Ubah keluaran `aapt2 dump xmltree` menjadi pohon elemen sederhana."""
    root: dict = {"tag": "document", "attrs": {}, "children": []}
    stack: list[tuple[int, dict]] = [(0, root)]

    attr_re = re.compile(
        r"^A:\s+(?:http://schemas\.android\.com/apk/res/android:)?"
        r"([A-Za-z0-9_-]+)(?:\(0x[0-9a-f]+\))?=(.*)$"
    )

    for raw_line in text.splitlines():
        line = raw_line.rstrip()
        stripped = line.lstrip()
        indent = len(line) - len(stripped)
        if stripped.startswith("E: "):
            tag = stripped[3:].split(" (", 1)[0].split()[0]
            node = {"tag": tag, "attrs": {}, "children": []}
            while len(stack) > 1 and stack[-1][0] >= indent:
                stack.pop()
            stack[-1][1]["children"].append(node)
            stack.append((indent, node))
        elif stripped.startswith("A: "):
            match = attr_re.match(stripped)
            if not match or len(stack) == 1:
                continue
            name, raw_value = match.group(1), match.group(2).strip()
            if raw_value.endswith(")") and "(Raw: " in raw_value:
                value = raw_value.split('(Raw: "', 1)[1].rsplit('")', 1)[0]
            elif raw_value.startswith('"') and raw_value.endswith('"'):
                value = raw_value[1:-1]
            elif raw_value.startswith("(type "):
                continue
            else:
                value = raw_value
            stack[-1][1]["attrs"][name] = value
    return root


def walk(node: dict):
    yield node
    for child in node["children"]:
        yield from walk(child)


def find_children(node: dict, tag: str) -> list[dict]:
    return [c for c in node["children"] if c["tag"] == tag]


def is_launcher_activity(node: dict) -> bool:
    for intent_filter in find_children(node, "intent-filter"):
        actions = {a["attrs"].get("name") for a in find_children(intent_filter, "action")}
        categories = {c["attrs"].get("name") for c in find_children(intent_filter, "category")}
        if "android.intent.action.MAIN" in actions and "android.intent.category.LAUNCHER" in categories:
            return True
    return False


def check_manifest(apk: Path, aapt2: Path) -> None:
    result = run_tool([str(aapt2), "dump", "xmltree", str(apk), "--file", "AndroidManifest.xml"])
    if result.returncode != 0 or not result.stdout.strip():
        fail(f"Manifest tidak dapat dibaca aapt2: {result.stderr.strip()[:200]}")
        return
    tree = parse_manifest_xmltree(result.stdout)
    manifest = next((n for n in tree["children"] if n["tag"] == "manifest"), None)
    if manifest is None:
        fail("Elemen <manifest> tidak ditemukan")
        return

    resources: dict[str, tuple[str, str]] = {}
    res_dump = run_tool([str(aapt2), "dump", "resources", str(apk)])
    if res_dump.returncode == 0:
        lines = res_dump.stdout.splitlines()
        for index, raw_line in enumerate(lines):
            res_match = re.match(r"\s*resource (0x[0-9a-fA-F]+) xml/(\S+)\s*$", raw_line)
            if not res_match or index + 1 >= len(lines):
                continue
            path_match = re.search(r"\(file\)\s+(\S+)", lines[index + 1])
            if path_match:
                resources[res_match.group(1).lower()] = (res_match.group(2), path_match.group(1))

    def resolve_xml_attr(value: str | None, expected_name: str) -> str | None | bool:
        """Kembalikan path berkas xml bila atribut menunjuk resource yang benar."""
        if value is None:
            return False
        if value == f"@xml/{expected_name}":
            return None
        if value.startswith("@0x"):
            entry = resources.get(value[1:].lower())
            if entry and entry[0] == expected_name:
                return entry[1]
        return False

    def check_xml_resource(
        value: str | None,
        expected_name: str,
        label: str,
        required_snippets: tuple[str, ...],
        forbidden_snippets: tuple[str, ...] = (),
    ) -> None:
        path = resolve_xml_attr(value, expected_name)
        if path is False:
            fail(f"{label} tidak terpasang ({value!r})")
            return
        if path is None:
            ok(f"{label} terpasang")
            return
        dump = run_tool([str(aapt2), "dump", "xmltree", str(apk), "--file", path])
        if dump.returncode != 0:
            fail(f"{label} ada tetapi isi {path} tidak dapat dibaca")
            return
        missing = [snippet for snippet in required_snippets if snippet not in dump.stdout]
        forbidden = [snippet for snippet in forbidden_snippets if snippet in dump.stdout]
        if missing:
            fail(f"{label} tidak memuat konfigurasi wajib: {', '.join(missing)}")
        elif forbidden:
            fail(f"{label} memuat konfigurasi terlarang: {', '.join(forbidden)}")
        else:
            ok(f"{label} terpasang dan isinya sesuai")

    manifest_attrs = manifest["attrs"]
    package = manifest_attrs.get("package", "")
    if package == EXPECTED_PACKAGE:
        ok(f"Package name: {package}")
    else:
        fail(f"Package name tidak sesuai: {package!r}")

    uses_sdk = find_children(manifest, "uses-sdk")
    min_sdk = int(uses_sdk[0]["attrs"].get("minSdkVersion", "0")) if uses_sdk else 0
    target_sdk = int(uses_sdk[0]["attrs"].get("targetSdkVersion", "0")) if uses_sdk else 0
    if min_sdk == MIN_SDK:
        ok(f"minSdkVersion={min_sdk}")
    else:
        fail(f"minSdkVersion={min_sdk}, diharapkan {MIN_SDK}")
    if target_sdk >= MIN_TARGET_SDK:
        ok(f"targetSdkVersion={target_sdk} (>= {MIN_TARGET_SDK})")
    else:
        fail(f"targetSdkVersion={target_sdk} terlalu lama (< {MIN_TARGET_SDK})")

    permissions = [
        node["attrs"].get("name", "")
        for node in manifest["children"]
        if node["tag"] in ("uses-permission", "uses-permission-sdk-23")
    ]
    permission_set = set(permissions)
    missing = sorted(REQUIRED_PERMISSIONS - permission_set)
    extra = sorted(permission_set - ALLOWED_PERMISSIONS)
    if missing:
        fail(f"Izin wajib hilang: {', '.join(missing)}")
    else:
        ok("Izin kamera & lokasi tetap ada")
    if extra:
        fail(f"Izin tidak diizinkan masuk APK: {', '.join(extra)}")
    else:
        ok("Tidak ada izin berlebih (biometrik/fingerprint/storage/background hilang)")

    app_nodes = find_children(manifest, "application")
    if not app_nodes:
        fail("Elemen <application> tidak ditemukan")
        return
    app = app_nodes[0]
    app_attrs = app["attrs"]

    def expect_attr(name: str, expected: str | None, label: str) -> None:
        actual = app_attrs.get(name)
        if actual == expected:
            ok(label)
        else:
            fail(f"{label} (nilai: {actual!r})")

    expect_attr("debuggable", None, "android:debuggable tidak aktif")
    expect_attr("testOnly", None, "android:testOnly tidak aktif")
    expect_attr("allowBackup", "false", "android:allowBackup=false")
    expect_attr("fullBackupContent", "false", "android:fullBackupContent=false")
    expect_attr("usesCleartextTraffic", "false", "android:usesCleartextTraffic=false")
    check_xml_resource(
        app_attrs.get("dataExtractionRules"),
        "data_extraction_rules",
        "android:dataExtractionRules",
        required_snippets=("E: cloud-backup", "E: device-transfer", "E: exclude"),
    )
    check_xml_resource(
        app_attrs.get("networkSecurityConfig"),
        "network_security_config",
        "android:networkSecurityConfig",
        required_snippets=("E: base-config", "cleartextTrafficPermitted=false", 'src="system"'),
        forbidden_snippets=("cleartextTrafficPermitted=true", 'src="user"'),
    )

    launchers: list[dict] = []
    component_errors: list[str] = []
    component_notes: list[str] = []
    for tag in ("activity", "activity-alias", "service", "receiver", "provider"):
        for component in find_children(app, tag):
            name = component["attrs"].get("name", "?")
            exported = component["attrs"].get("exported")
            permission = component["attrs"].get("permission")
            if tag in ("activity", "activity-alias") and is_launcher_activity(component):
                launchers.append(component)
                if exported != "true":
                    component_errors.append(f"launcher {name} harus exported=true")
                continue
            if exported == "true":
                if permission in PROTECTED_EXPORTED_PERMISSIONS:
                    component_notes.append(f"{name} ({permission})")
                else:
                    component_errors.append(f"{name} exported=true tanpa izin sistem yang dikenal")
            elif exported not in (None, "false"):
                component_errors.append(f"{name} nilai exported tidak valid: {exported!r}")
            else:
                extra_perm = component["attrs"].get("readPermission") or component["attrs"].get(
                    "writePermission"
                )
                if extra_perm and tag != "provider":
                    component_errors.append(f"{name} punya {extra_perm} tak terduga")

    if len(launchers) == 1:
        ok("Tepat satu launcher activity")
    else:
        fail(f"Jumlah launcher activity {len(launchers)}, harus 1")
    if component_errors:
        for error in component_errors:
            fail(f"Komponen: {error}")
    else:
        ok("Tidak ada komponen exported tanpa perlindungan")
    if component_notes:
        print("        Komponen exported dari SDK (terlindungi): " + "; ".join(component_notes))


def check_signing_and_badging(apk: Path) -> None:
    apksigner = find_build_tool("apksigner.bat") or find_build_tool("apksigner")
    if apksigner is None:
        fail("apksigner tidak ditemukan (set ANDROID_HOME)")
        return
    verify = run_tool([str(apksigner), "verify", "--verbose", "--print-certs", str(apk)])
    output = verify.stdout + "\n" + verify.stderr
    if verify.returncode != 0:
        fail(f"apksigner verify gagal: {output.strip()[:240]}")
        return
    v2 = "Verified using v2 scheme (APK Signature Scheme v2): true" in output
    if v2:
        ok("Signature APK Scheme v2 valid")
    else:
        fail("Signature APK Scheme v2 tidak terverifikasi")
    dn_match = re.search(r"Signer #1 certificate DN:\s*(.+)", output)
    dn = dn_match.group(1).strip() if dn_match else ""
    if "CN=EarthGoGreen" in dn and "Android Debug" not in dn:
        ok(f"Sertifikat rilis: {dn}")
    else:
        fail(f"Sertifikat bukan rilis EarthGoGreen: {dn!r}")
    sha256_match = re.search(r"Signer #1 certificate SHA-256 digest:\s*([0-9a-fA-F]+)", output)
    sha256 = sha256_match.group(1).lower() if sha256_match else ""
    if sha256 == EXPECTED_RELEASE_CERT_SHA256:
        ok("Sidik jari SHA-256 keystore rilis cocok")
    else:
        fail(f"Certificate SHA-256 tidak cocok: {sha256 or 'tidak terbaca'}")

    aapt2 = find_build_tool("aapt2.exe") or find_build_tool("aapt2")
    if aapt2 is None:
        fail("aapt2 tidak ditemukan (set ANDROID_HOME)")
        return
    badging = run_tool([str(aapt2), "dump", "badging", str(apk)])
    if badging.returncode != 0:
        fail("aapt2 dump badging gagal")
        return
    first_line = badging.stdout.splitlines()[0] if badging.stdout else ""
    package_match = re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", first_line)
    if package_match and package_match.group(1) == EXPECTED_PACKAGE:
        ok(
            "Badging: "
            f"{package_match.group(1)} v{package_match.group(3)} "
            f"(versionCode {package_match.group(2)})"
        )
    else:
        fail(f"Badging tidak sesuai: {first_line[:160]}")
    if "application-debuggable" in badging.stdout:
        fail("APK ditandai application-debuggable")
    else:
        ok("APK tidak debuggable")


def check_contents(apk: Path) -> None:
    try:
        archive = zipfile.ZipFile(apk)
    except zipfile.BadZipFile:
        fail("Berkas bukan APK/ZIP yang valid")
        return

    with archive:
        names = archive.namelist()
        forbidden_files = [
            name
            for name in names
            if any(re.search(pattern, name, re.IGNORECASE) for pattern in FORBIDDEN_ENTRY_PATTERNS)
        ]
        if forbidden_files:
            fail(f"Berkas sensitif ikut terpaket: {', '.join(forbidden_files[:5])}")
        else:
            ok("Tidak ada berkas konfigurasi/rahasia di dalam APK")

        found_secrets: dict[str, set[str]] = {}
        for name in names:
            if name.endswith((".png", ".jpg", ".jpeg", ".webp", ".ttf", ".otf")):
                continue
            data = archive.read(name)
            for label, pattern in SECRET_PATTERNS.items():
                for match in pattern.findall(data):
                    text = match.decode("ascii", "ignore") if isinstance(match, bytes) else str(match)
                    found_secrets.setdefault(label, set()).add(text[:80])
        if found_secrets:
            for label, values in found_secrets.items():
                fail(f"Pola sensitif ditemukan ({label}): {', '.join(sorted(values)[:3])}")
        else:
            ok("Tidak ada API key, client secret, private key, atau akun demo di APK")


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit keamanan statis APK rilis EarthGoGreen")
    parser.add_argument("apk", type=Path, help="Path APK yang akan diaudit")
    args = parser.parse_args()

    apk = args.apk if args.apk.is_absolute() else (Path.cwd() / args.apk)
    if not apk.exists():
        print(f"APK tidak ditemukan: {apk}")
        return 2
    apk = apk.resolve()

    print(f"Audit APK: {apk.name} ({apk.stat().st_size:,} byte)\n")
    aapt2 = find_build_tool("aapt2.exe") or find_build_tool("aapt2")
    if aapt2 is None:
        fail("aapt2 tidak ditemukan (set ANDROID_HOME)")
    else:
        check_manifest(apk, aapt2)
    check_signing_and_badging(apk)
    check_contents(apk)

    print()
    if failures:
        print(f"AUDIT GAGAL: {len(failures)} temuan, {len(passes)} lulus")
        return 1
    print(f"AUDIT LULUS: {len(passes)} pemeriksaan")
    return 0


if __name__ == "__main__":
    sys.exit(main())
