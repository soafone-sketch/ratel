"""Personnalise les dossiers générés par `flutter create`.

Usage : python3 packaging/prepare.py android|windows|linux
"""
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "branding"


def edit(path, *changes):
    """Applique des remplacements ; échoue si le modèle de Flutter a changé."""
    path = ROOT / path
    text = path.read_text(encoding="utf8")
    for old, new in changes:
        if old not in text:
            raise SystemExit(f"Introuvable dans {path} : {old}")
        text = text.replace(old, new)
    path.write_text(text, encoding="utf8")


def patch_package(name, patch):
    """Corrige une dépendance téléchargée. Sans effet si c'est déjà fait."""
    config = ROOT / ".dart_tool/package_config.json"
    packages = json.loads(config.read_text(encoding="utf8"))["packages"]
    uri = next(p["rootUri"] for p in packages if p["name"] == name)
    folder = Path(unquote(urlparse(uri).path))
    if not folder.is_absolute():
        folder = config.parent / folder
    command = ["patch", "-p1", "-d", folder, "-i", ROOT / "packaging" / patch]
    done = subprocess.run(
        [*command, "--reverse", "--force", "--dry-run"], stdout=subprocess.DEVNULL
    )
    if done.returncode != 0:
        subprocess.run([*command, "--forward"], check=True)


def android():
    launcher = '<category android:name="android.intent.category.LAUNCHER"/>'
    edit(
        "android/app/src/main/AndroidManifest.xml",
        ('android:label="ratel"', 'android:label="RATEL"'),
        # Android TV.
        (
            launcher,
            launcher
            + """
                <category android:name="android.intent.category.LEANBACK_LAUNCHER"/>""",
        ),
        # Lecture de la musique en arrière-plan (audio_service).
        (
            "</application>",
            """    <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService"/>
            </intent-filter>
        </service>
        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON"/>
            </intent-filter>
        </receiver>
    </application>""",
        ),
        (
            "<application",
            """<uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
    <uses-permission android:name="android.permission.UPDATE_PACKAGES_WITHOUT_USER_ACTION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
    <uses-feature android:name="android.software.leanback" android:required="false"/>
    <uses-feature android:name="android.hardware.touchscreen" android:required="false"/>
    <application
        android:usesCleartextTraffic="true"
        android:banner="@drawable/banner\"""",
        ),
    )
    shutil.copytree(
        BRANDING / "android", ROOT / "android/app/src/main/res", dirs_exist_ok=True
    )


    # Activité de RATEL : audio_service et installation des mises à jour.
    shutil.copy(
        ROOT / "packaging/android/MainActivity.kt",
        ROOT / "android/app/src/main/kotlin/fr/soafone/ratel/MainActivity.kt",
    )
    # Clé de signature fixe : sans elle, Android refuse les mises à jour.
    if os.environ.get("RATEL_KEYSTORE"):
        edit(
            "android/app/build.gradle.kts",
            (
                "    buildTypes {",
                """    signingConfigs {
        create("ratel") {
            storeFile = file(System.getenv("RATEL_KEYSTORE"))
            storePassword = System.getenv("RATEL_KEYSTORE_PASSWORD")
            keyAlias = "ratel"
            keyPassword = System.getenv("RATEL_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {""",
            ),
            ('signingConfigs.getByName("debug")', 'signingConfigs.getByName("ratel")'),
        )


def windows():
    edit("windows/runner/main.cpp", ('L"ratel"', 'L"RATEL"'))
    shutil.copy(BRANDING / "icon.ico", ROOT / "windows/runner/resources/app_icon.ico")


def linux():
    edit("linux/runner/my_application.cc", ('"ratel"', '"RATEL"'))
    # Affichage vidéo par la carte graphique avec les versions récentes de
    # Flutter. À retirer quand media_kit_video le fera lui-même.
    patch_package("media_kit_video", "media_kit_video-linux.patch")


if __name__ == "__main__":
    {"android": android, "windows": windows, "linux": linux}[sys.argv[1]]()
