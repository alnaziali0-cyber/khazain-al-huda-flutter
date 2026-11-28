#!/usr/bin/env python3
"""Offline integrity and release-blocker audit for Khazain Al-Huda.

This script validates files that are present in the repository. It does not
claim that an external source is online, licensed, or approved for republication.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import sys
from pathlib import Path
from zipfile import BadZipFile, ZipFile
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
AUDIO_EXTENSIONS = {".mp3", ".m4a", ".aac", ".ogg", ".wav", ".flac", ".opus"}


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read_json(path: Path, errors: list[str]):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # report exact path and continue auditing
        errors.append(f"JSON غير صالح: {path.relative_to(ROOT)} — {exc}")
        return None


def audit_json_files() -> int:
    files = list(ROOT.rglob("*.json"))
    errors: list[str] = []
    for path in files:
        read_json(path, errors)
    for error in errors:
        print(f"ERROR: {error}")
    return len(files) - len(errors)


def audit_zip_files() -> tuple[int, int]:
    archives = list(ROOT.rglob("*.zip"))
    bad = 0
    for path in archives:
        try:
            with ZipFile(path) as archive:
                member = archive.testzip()
                if member:
                    bad += 1
                    print(f"ERROR: ZIP تالف: {path.relative_to(ROOT)} :: {member}")
        except (BadZipFile, OSError) as exc:
            bad += 1
            print(f"ERROR: ZIP غير قابل للقراءة: {path.relative_to(ROOT)} :: {exc}")
    return len(archives), bad


def audit_quran_bundle() -> tuple[int, int, list[str]]:
    errors: list[str] = []
    quran_dir = ROOT / "apps/mobile/assets/data/quran"
    manifest_path = quran_dir / "quran.json"
    manifest = read_json(manifest_path, errors)
    if not isinstance(manifest, dict):
        return 0, 0, errors
    integrity = manifest.get("integrity")
    if not isinstance(integrity, dict):
        errors.append("بيان المصحف لا يحتوي جدول integrity.")
        return 0, 0, errors
    verified = 0
    for relative, expected in integrity.items():
        target = quran_dir / relative
        if not target.is_file():
            errors.append(f"ملف مصحف مفقود: {target.relative_to(ROOT)}")
            continue
        actual = sha256_file(target)
        if actual != expected:
            errors.append(f"بصمة SHA-256 غير مطابقة: {target.relative_to(ROOT)}")
            continue
        verified += 1
    ayahs_path = quran_dir / "ayahs.json"
    try:
        ayahs = json.loads(ayahs_path.read_text(encoding="utf-8"))
        total = sum(len(rows) for rows in ayahs.values())
        if len(ayahs) != 114 or total != 6236:
            errors.append(f"بنية الآيات غير مطابقة: {len(ayahs)} سورة / {total} آية")
    except Exception as exc:
        errors.append(f"تعذر حساب بنية آيات المصحف: {exc}")
    expected_text_hash = manifest.get("text_sha256")
    if expected_text_hash and sha256_file(ayahs_path) != expected_text_hash:
        errors.append("بصمة متن القرآن في البيان لا تطابق الملف الفعلي.")
    return len(integrity), verified, errors


def audit_audio_catalog() -> tuple[int, int, list[str]]:
    errors: list[str] = []
    path = ROOT / "apps/mobile/assets/data/catalogs/audio_library_catalog.json"
    data = read_json(path, errors)
    if not isinstance(data, dict) or not isinstance(data.get("groups"), list):
        errors.append("فهرس الصوتيات لا يحتوي groups صحيحة.")
        return 0, 0, errors
    entries = 0
    for group in data["groups"]:
        if not isinstance(group, dict) or not isinstance(group.get("items"), list):
            errors.append("مجموعة غير صالحة في فهرس الصوتيات.")
            continue
        for item in group["items"]:
            entries += 1
            if not isinstance(item, dict):
                errors.append("سجل غير صالح في فهرس الصوتيات.")
                continue
            url = item.get("url")
            name = item.get("name")
            rights = item.get("rights_status")
            note = item.get("rights_note_ar")
            if not isinstance(name, str) or not name.strip():
                errors.append("سجل صوتي بلا اسم.")
            if not isinstance(url, str) or not url.startswith("https://"):
                errors.append(f"رابط غير HTTPS في فهرس الصوتيات: {name}")
            if not isinstance(rights, str) or not rights.strip():
                errors.append(f"حالة حقوق غير موثقة في فهرس الصوتيات: {name}")
            if not isinstance(note, str) or not note.strip():
                errors.append(f"تنبيه حقوق مفقود في فهرس الصوتيات: {name}")
    return len(data["groups"]), entries, errors


def audit_pubspec_assets() -> tuple[int, list[str]]:
    errors: list[str] = []
    pubspec = ROOT / "apps/mobile/pubspec.yaml"
    if not pubspec.is_file():
        return 0, ["ملف pubspec.yaml مفقود."]
    declared: set[str] = set()
    for line in pubspec.read_text(encoding="utf-8").splitlines():
        match = re.match(r"\s+-\s+((?:assets|fonts)/[^#\s]+)\s*$", line)
        if match:
            declared.add(match.group(1))
    for item in sorted(declared):
        target = ROOT / "apps/mobile" / item
        if not target.exists():
            errors.append(f"أصل معلن في pubspec غير موجود: {item}")
    return len(declared), errors



def audit_visitor_guide() -> tuple[int, list[str]]:
    """Validate the bundled offline visitor catalogue and its source links."""
    errors: list[str] = []
    path = ROOT / "apps/mobile/assets/data/visitor_guide/iraq_places.json"
    data = read_json(path, errors)
    if not isinstance(data, dict):
        errors.append("دليل الزائر المحلي يجب أن يكون كائن JSON.")
        return 0, errors

    items = data.get("items")
    if not isinstance(items, list) or not items:
        errors.append("دليل الزائر لا يحتوي قائمة مواقع غير فارغة.")
        return 0, errors

    ids: set[str] = set()
    for index, item in enumerate(items, start=1):
        prefix = f"دليل الزائر، السجل {index}"
        if not isinstance(item, dict):
            errors.append(f"{prefix}: السجل ليس كائناً.")
            continue
        for field in ("id", "name", "governorate", "city", "description", "coordinate_source", "coordinate_status"):
            if not isinstance(item.get(field), str) or not item[field].strip():
                errors.append(f"{prefix}: الحقل {field} مفقود أو فارغ.")
        item_id = item.get("id")
        if isinstance(item_id, str):
            if item_id in ids:
                errors.append(f"{prefix}: معرّف الموقع مكرر: {item_id}")
            ids.add(item_id)
        if item.get("type") not in {"mosque", "shrine"}:
            errors.append(f"{prefix}: نوع موقع غير معروف.")
        latitude, longitude = item.get("latitude"), item.get("longitude")
        if not isinstance(latitude, (int, float)) or not 29 <= latitude <= 38:
            errors.append(f"{prefix}: خط العرض خارج النطاق الجغرافي المعتمد.")
        if not isinstance(longitude, (int, float)) or not 38 <= longitude <= 49:
            errors.append(f"{prefix}: خط الطول خارج النطاق الجغرافي المعتمد.")
        source_url = item.get("source_url")
        try:
            parsed = urlsplit(source_url) if isinstance(source_url, str) else None
        except ValueError:
            parsed = None
        if parsed is None or parsed.scheme != "https" or not parsed.netloc or parsed.username or parsed.password:
            errors.append(f"{prefix}: رابط المصدر يجب أن يكون HTTPS صالحاً.")

    coverage_note = data.get("coverage_note")
    map_note = data.get("map_note")
    if not isinstance(coverage_note, str) or "ليست سجلاً شاملاً" not in coverage_note:
        errors.append("دليل الزائر يجب أن يصرّح بأن التغطية الحالية غير شاملة.")
    if not isinstance(map_note, str) or "لا تعرض الشوارع" not in map_note:
        errors.append("دليل الزائر يجب أن يصرّح بأن الرسم المحلي ليس خريطة شوارع أو ملاحة.")
    return len(items), errors

def audit_migrations() -> tuple[int, list[str]]:
    folder = ROOT / "services/api/alembic/versions"
    rows: dict[str, str | None] = {}
    errors: list[str] = []
    for path in sorted(folder.glob("*.py")):
        source = path.read_text(encoding="utf-8")
        revision = re.search(r'^revision\s*=\s*["\']([^"\']+)', source, re.M)
        down = re.search(r'^down_revision\s*=\s*(None|["\'][^"\']+["\'])', source, re.M)
        if not revision or not down:
            errors.append(f"تعريف migration ناقص: {path.name}")
            continue
        parent = None if down.group(1) == "None" else down.group(1)[1:-1]
        key = revision.group(1)
        if key in rows:
            errors.append(f"معرّف migration مكرر: {key}")
        rows[key] = parent
    roots = [key for key, parent in rows.items() if parent is None]
    if len(roots) != 1:
        errors.append(f"سلسلة migrations يجب أن تحتوي جذراً واحداً؛ الموجود {len(roots)}")
    for revision, parent in rows.items():
        if parent is not None and parent not in rows:
            errors.append(f"migration {revision} تشير إلى أب غير موجود: {parent}")
    children: dict[str, list[str]] = {}
    for revision, parent in rows.items():
        if parent is not None:
            children.setdefault(parent, []).append(revision)
    branches = {parent: child for parent, child in children.items() if len(child) > 1}
    if branches:
        errors.append(f"سلسلة migrations متفرعة: {branches}")
    return len(rows), errors



def audit_local_library() -> tuple[int, list[str]]:
    """Validate every bundled book/hadith/dua/visit/ethics/story record."""
    errors: list[str] = []
    base = ROOT / "apps/mobile/assets/data/library"
    index_path = base / "index.json"
    data = read_json(index_path, errors)
    if not isinstance(data, dict) or not isinstance(data.get("items"), list):
        errors.append("فهرس المكتبة المحلية لا يحتوي قائمة items صحيحة.")
        return 0, errors

    allowed_categories = {"book", "hadith", "dua", "visit", "ethics", "story"}
    allowed_licenses = {"CC-BY-4.0", "CC-BY-SA-4.0"}
    required_fields = (
        "id", "category", "title", "summary", "author", "source_name",
        "license_id", "attribution", "content_kind", "content_file",
        "sha256", "review_note",
    )
    identifiers: set[str] = set()
    paths: set[str] = set()
    for number, item in enumerate(data["items"], start=1):
        prefix = f"المكتبة المحلية، السجل {number}"
        if not isinstance(item, dict):
            errors.append(f"{prefix}: السجل ليس كائناً.")
            continue
        for field in required_fields:
            if not isinstance(item.get(field), str) or not item[field].strip():
                errors.append(f"{prefix}: الحقل {field} مفقود أو فارغ.")
        item_id = item.get("id")
        if isinstance(item_id, str):
            if item_id in identifiers:
                errors.append(f"{prefix}: معرّف مكرر {item_id}.")
            identifiers.add(item_id)
        category = item.get("category")
        if category not in allowed_categories:
            errors.append(f"{prefix}: تصنيف غير معروف {category}.")
            continue
        if item.get("license_id") not in allowed_licenses:
            errors.append(f"{prefix}: ترخيص غير معتمد في الفهرس {item.get('license_id')}.")
        relative = item.get("content_file")
        if not isinstance(relative, str) or not relative.endswith(".txt") or relative.startswith("/") or ".." in Path(relative).parts:
            errors.append(f"{prefix}: مسار محتوى غير آمن.")
            continue
        expected_prefix = {
            "book": "books/", "hadith": "hadith/", "dua": "duas/",
            "visit": "visits/", "ethics": "ethics/", "story": "stories/",
        }[category]
        if not relative.startswith(expected_prefix):
            errors.append(f"{prefix}: الملف لا ينتمي إلى مجلد التصنيف {category}.")
            continue
        if relative in paths:
            errors.append(f"{prefix}: مسار محتوى مكرر {relative}.")
        paths.add(relative)
        target = base / relative
        if not target.is_file():
            errors.append(f"{prefix}: ملف محتوى مفقود {relative}.")
            continue
        raw = target.read_bytes()
        if not raw.strip():
            errors.append(f"{prefix}: ملف محتوى فارغ {relative}.")
        expected_hash = item.get("sha256")
        if isinstance(expected_hash, str) and expected_hash and sha256_file(target) != expected_hash:
            errors.append(f"{prefix}: بصمة SHA-256 لا تطابق {relative}.")

    declared_count = data.get("records_count")
    if declared_count != len(data["items"]):
        errors.append("عدد records_count لا يطابق عدد عناصر فهرس المكتبة المحلية.")
    return len(data["items"]), errors


def audit_android_integration() -> tuple[list[str], list[str]]:
    """Check native permissions/components for implemented Android capabilities."""
    errors: list[str] = []
    notes: list[str] = []
    manifest_path = ROOT / "apps/mobile/android/app/src/main/AndroidManifest.xml"
    if not manifest_path.is_file():
        return [], ["ملف AndroidManifest.xml مفقود."]
    try:
        root = ET.parse(manifest_path).getroot()
    except ET.ParseError as exc:
        return [], [f"AndroidManifest.xml غير صالح: {exc}"]

    android_ns = "{http://schemas.android.com/apk/res/android}"
    permissions = {
        node.attrib.get(android_ns + "name")
        for node in root.findall("uses-permission")
    }
    required_permissions = {
        "android.permission.INTERNET",
        "android.permission.ACCESS_COARSE_LOCATION",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.VIBRATE",
        "android.permission.RECEIVE_BOOT_COMPLETED",
        "android.permission.SCHEDULE_EXACT_ALARM",
        "android.permission.WAKE_LOCK",
        "android.permission.FOREGROUND_SERVICE",
        "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    }
    for permission in sorted(required_permissions - permissions):
        errors.append(f"إذن Android مفقود: {permission}")

    app = root.find("application")
    if app is None:
        errors.append("AndroidManifest لا يحتوي application.")
        return notes, errors
    components = {}
    for tag in ("activity", "service", "receiver"):
        components[tag] = {
            node.attrib.get(android_ns + "name"): node
            for node in app.findall(tag)
        }

    activity = components["activity"].get(".MainActivity")
    if activity is None:
        errors.append("نشاط .MainActivity غير معلن في AndroidManifest.")
    main_activity_path = ROOT / "apps/mobile/android/app/src/main/kotlin/org/khazainalhuda/khazain_al_huda/MainActivity.kt"
    if not main_activity_path.is_file() or "AudioServiceActivity" not in main_activity_path.read_text(encoding="utf-8"):
        errors.append("MainActivity يجب أن يرث AudioServiceActivity لتكامل audio_service.")

    audio_service = components["service"].get("com.ryanheise.audioservice.AudioService")
    if audio_service is None:
        errors.append("خدمة AudioService غير معلنة.")
    elif audio_service.attrib.get(android_ns + "foregroundServiceType") != "mediaPlayback":
        errors.append("AudioService يجب أن يعلن foregroundServiceType=mediaPlayback.")
    if "com.ryanheise.audioservice.MediaButtonReceiver" not in components["receiver"]:
        errors.append("MediaButtonReceiver غير معلن.")
    if "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" not in components["receiver"]:
        errors.append("ScheduledNotificationReceiver غير معلن.")
    if "com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver" not in components["receiver"]:
        errors.append("ScheduledNotificationBootReceiver غير معلن.")

    wrapper_script = ROOT / "apps/mobile/android/gradlew"
    wrapper_batch = ROOT / "apps/mobile/android/gradlew.bat"
    wrapper_properties = ROOT / "apps/mobile/android/gradle/wrapper/gradle-wrapper.properties"
    if not wrapper_script.is_file() or not wrapper_batch.is_file():
        errors.append("ملفات Gradle Wrapper (gradlew وgradlew.bat) مفقودة.")
    if wrapper_properties.is_file():
        wrapper_config = wrapper_properties.read_text(encoding="utf-8")
        if "gradle-8.14.8-bin.zip" not in wrapper_config or "distributionSha256Sum=" not in wrapper_config:
            errors.append("Gradle Wrapper يجب أن يثبت التوزيعة مع بصمة SHA-256.")
    else:
        errors.append("ملف gradle-wrapper.properties مفقود.")

    gradle_path = ROOT / "apps/mobile/android/app/build.gradle.kts"
    if gradle_path.is_file():
        gradle = gradle_path.read_text(encoding="utf-8")
        if "maxOf(flutter.compileSdkVersion, 35)" not in gradle and not re.search(r"compileSdk\s*=\s*(3[5-9]|[4-9]\d)", gradle):
            errors.append("compileSdk يجب ألا يقل عن 35 لحزمة flutter_local_notifications 19.5.0.")
        if "isCoreLibraryDesugaringEnabled = true" not in gradle or "desugar_jdk_libs" not in gradle:
            errors.append("Android يتطلب تفعيل Core Library Desugaring لمجدول الإشعارات.")
    else:
        errors.append("ملف Android app/build.gradle.kts مفقود.")

    if not errors:
        notes.append("تكامل Android: أذونات الموقع والإنترنت والتنبيهات، وإعادة الجدولة بعد الإقلاع، وخدمة تشغيل الوسائط موجودة.")
    return notes, errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict-release", action="store_true", help="اجعل غياب ملفات المنصات أو ملفات الصوت عائق فشل")
    args = parser.parse_args()

    print("KHAZAIN AL-HUDA — OFFLINE PROJECT AUDIT")
    print(f"Root: {ROOT}")

    json_ok = audit_json_files()
    zip_count, bad_zips = audit_zip_files()
    quran_total, quran_ok, quran_errors = audit_quran_bundle()
    groups, audio_entries, audio_errors = audit_audio_catalog()
    declared_assets, pubspec_errors = audit_pubspec_assets()
    migrations, migration_errors = audit_migrations()
    visitor_places, visitor_errors = audit_visitor_guide()
    library_items, library_errors = audit_local_library()
    android_notes, android_errors = audit_android_integration()

    for group in (quran_errors, audio_errors, pubspec_errors, migration_errors, visitor_errors, library_errors, android_errors):
        for error in group:
            print(f"ERROR: {error}")

    audio_files = [p for p in ROOT.rglob("*") if p.is_file() and p.suffix.lower() in AUDIO_EXTENSIONS]
    translations = list((ROOT / "content/resources/quran/03_QURAN_TRANSLATIONS").glob("*.zip"))
    placeholders = list((ROOT / "docs/reference/requirements-pack").rglob("*PLACEHOLDER*"))
    platform_android = (ROOT / "apps/mobile/android").is_dir()
    platform_ios = (ROOT / "apps/mobile/ios").is_dir()

    print("\nملخص الملفات والتحقق:")
    print(f"- JSON صالح: {json_ok}")
    print(f"- أرشيفات ZIP: {zip_count}؛ تالفة: {bad_zips}")
    print(f"- ملفات بيان المصحف المطابقة للبصمة: {quran_ok}/{quran_total}")
    print(f"- مجموعات فهرس الصوتيات: {groups}؛ مصادر مفهرسة: {audio_entries}")
    print(f"- أرشيفات ترجمات QuranEnc: {len(translations)}")
    print(f"- أصول Flutter المعلنة: {declared_assets}")
    print(f"- Alembic migrations: {migrations}")
    print(f"- ملفات صوتية ثنائية محلية: {len(audio_files)}")
    print(f"- مواقع دليل الزائر المحلي: {visitor_places}")
    print(f"- مواد المكتبة المحلية (كتب/روايات/أدعية/زيارات/أخلاق/قصص): {library_items}")
    for note in android_notes:
        print(f"- {note}")
    print(f"- ملفات PLACEHOLDER المرجعية: {len(placeholders)}")
    print(f"- منصة Android: {'موجودة' if platform_android else 'غير موجودة'}")
    print(f"- منصة iOS: {'موجودة' if platform_ios else 'غير موجودة'}")

    blockers = []
    if not platform_android:
        blockers.append("يجب توليد وتهيئة منصة Android من Flutter SDK.")
    if not platform_ios:
        blockers.append("يجب توليد وتهيئة منصة iOS على macOS/Xcode.")
    if not audio_files:
        blockers.append("لا توجد ملفات صوتية فعلية ضمن الأرشيف؛ الفهرس لا يساوي تنزيل تسجيلات.")
    blockers.extend(quran_errors + audio_errors + pubspec_errors + migration_errors + visitor_errors + library_errors + android_errors)
    if bad_zips:
        blockers.append(f"يوجد {bad_zips} أرشيف ZIP تالف.")

    print("\nالموانع/النواقص:")
    for blocker in blockers:
        print(f"- {blocker}")
    if not blockers:
        print("- لم يرصد الفحص البنيوي موانع ضمن نطاقه.")

    hard_errors = bool(quran_errors or audio_errors or pubspec_errors or migration_errors or visitor_errors or library_errors or android_errors or bad_zips)
    return 1 if hard_errors or (args.strict_release and blockers) else 0


if __name__ == "__main__":
    raise SystemExit(main())
