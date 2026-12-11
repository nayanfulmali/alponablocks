#!/usr/bin/env python3
"""Turns the freshly generated `android/` folder into the Alpona Blocks build.

Run by the GitHub Actions workflow right after `flutter create`. It is written
to survive changes between Flutter versions (Kotlin-DSL or Groovy Gradle
files): rather than editing existing lines, it APPENDS overrides to the end of
android/app/build.gradle(.kts), which Gradle applies last.

What it sets:
  * applicationId  com.nayanfulmali.alponablocks   (cannot change after launch)
  * minSdk 23, targetSdk 36, compileSdk >= 36      (Google Play 2026 rules)
  * release signing from android/key.properties    (only when that file exists)
  * INTERNET + AD_ID permissions, AdMob app id, app label, icons
"""
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANDROID = os.path.join(ROOT, "android")
APP = os.path.join(ANDROID, "app")
MAIN = os.path.join(APP, "src", "main")

APPLICATION_ID = "com.nayanfulmali.alponablocks"
APP_LABEL = "Alpona Blocks"
TEST_ADMOB_APP_ID = "ca-app-pub-3940256099942544~3347511713"
ADMOB_APP_ID = os.environ.get("ADMOB_APP_ID", "").strip() or TEST_ADMOB_APP_ID


def fail(msg):
    print(f"patch_android: ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


# ------------------------------------------------------------------ gradle
KTS_BLOCK = '''

// ---- Alpona Blocks overrides (added by tool/patch_android.py) ----
android {
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    defaultConfig {
        applicationId = "__APP_ID__"
        minSdk = 23
        targetSdk = 36
    }
    lint {
        // Release lint crashed on CI; it is not needed to produce the APK/AAB.
        checkReleaseBuilds = false
        abortOnError = false
    }
    buildTypes {
        getByName("release") {
            // R8 stripped WorkManager's database (pulled in by the ads SDK)
            // and the app crashed on start. Keep the release build unshrunk.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

val alponaKeyFile = rootProject.file("key.properties")
if (alponaKeyFile.exists()) {
    val alponaProps = Properties()
    alponaKeyFile.inputStream().use { stream -> alponaProps.load(stream) }
    android {
        signingConfigs {
            create("upload") {
                keyAlias = alponaProps.getProperty("keyAlias")
                keyPassword = alponaProps.getProperty("keyPassword")
                storeFile = file(alponaProps.getProperty("storeFile"))
                storePassword = alponaProps.getProperty("storePassword")
            }
        }
        buildTypes {
            getByName("release") {
                signingConfig = signingConfigs.getByName("upload")
            }
        }
    }
}
'''

GROOVY_BLOCK = '''

// ---- Alpona Blocks overrides (added by tool/patch_android.py) ----
android {
    compileSdk = Math.max(flutter.compileSdkVersion as int, 36)
    defaultConfig {
        applicationId = "__APP_ID__"
        minSdk = 23
        targetSdk = 36
    }
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }
    buildTypes {
        release {
            minifyEnabled false
            shrinkResources false
        }
    }
}

def alponaKeyFile = rootProject.file("key.properties")
if (alponaKeyFile.exists()) {
    def alponaProps = new Properties()
    alponaKeyFile.withInputStream { alponaProps.load(it) }
    android {
        signingConfigs {
            upload {
                keyAlias alponaProps["keyAlias"]
                keyPassword alponaProps["keyPassword"]
                storeFile file(alponaProps["storeFile"])
                storePassword alponaProps["storePassword"]
            }
        }
        buildTypes {
            release {
                signingConfig signingConfigs.upload
            }
        }
    }
}
'''


def patch_gradle():
    kts = os.path.join(APP, "build.gradle.kts")
    groovy = os.path.join(APP, "build.gradle")
    if os.path.exists(kts):
        path, block = kts, KTS_BLOCK
    elif os.path.exists(groovy):
        path, block = groovy, GROOVY_BLOCK
    else:
        fail("no android/app/build.gradle(.kts) - did `flutter create` run?")
    text = read(path)
    if "Alpona Blocks overrides" in text:
        print("gradle already patched")
        return
    if path == kts and "import java.util.Properties" not in text:
        # Kotlin DSL: `java.util...` is shadowed by Gradle's `java` extension,
        # so Properties must be imported at the very top of the file.
        text = "import java.util.Properties\n" + text
    write(path, text + block.replace("__APP_ID__", APPLICATION_ID))
    print(f"patched {os.path.relpath(path, ROOT)}")


# ---------------------------------------------------------------- manifest
def patch_manifest():
    path = os.path.join(MAIN, "AndroidManifest.xml")
    if not os.path.exists(path):
        fail("AndroidManifest.xml not found")
    text = read(path)

    perms = []
    for p in ("android.permission.INTERNET",
              "android.permission.ACCESS_NETWORK_STATE",
              "com.google.android.gms.permission.AD_ID"):
        if p not in text:
            perms.append(f'    <uses-permission android:name="{p}"/>\n')
    if perms:
        text = re.sub(r"(<manifest[^>]*>\n)", lambda m: m.group(1) + "".join(perms), text, count=1)

    # App label and round icon.
    text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_LABEL}"', text, count=1)
    if "android:roundIcon" not in text:
        text = text.replace('android:icon="@mipmap/ic_launcher"',
                            'android:icon="@mipmap/ic_launcher"\n        android:roundIcon="@mipmap/ic_launcher_round"', 1)

    # AdMob application id (required, otherwise the app crashes on start).
    if "com.google.android.gms.ads.APPLICATION_ID" not in text:
        meta = ('        <meta-data\n'
                '            android:name="com.google.android.gms.ads.APPLICATION_ID"\n'
                f'            android:value="{ADMOB_APP_ID}"/>\n')
        text = re.sub(r"(<application[^>]*>\n)", lambda m: m.group(1) + meta, text, count=1)

    # Let url_launcher open the mail app (package visibility, Android 11+).
    mail_query = ('        <intent>\n'
                  '            <action android:name="android.intent.action.SENDTO"/>\n'
                  '            <data android:scheme="mailto"/>\n'
                  '        </intent>\n')
    if 'android:scheme="mailto"' not in text:
        if "</queries>" in text:
            text = text.replace("</queries>", mail_query + "    </queries>", 1)
        else:
            text = text.replace("</manifest>", "    <queries>\n" + mail_query + "    </queries>\n</manifest>", 1)

    write(path, text)
    kind = "TEST" if ADMOB_APP_ID == TEST_ADMOB_APP_ID else "REAL"
    print(f"patched AndroidManifest.xml (AdMob app id: {kind})")


# ------------------------------------------------------------------- icons
ADAPTIVE = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
'''

COLORS = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#FBF3E4</color>
</resources>
'''


def patch_icons():
    src = os.path.join(ROOT, "tool", "icons")
    if not os.path.isdir(src):
        fail("tool/icons missing - run tool/make_assets.py")
    res = os.path.join(MAIN, "res")
    for density in os.listdir(src):
        shutil.copytree(os.path.join(src, density), os.path.join(res, density), dirs_exist_ok=True)
    write(os.path.join(res, "mipmap-anydpi-v26", "ic_launcher.xml"), ADAPTIVE)
    write(os.path.join(res, "mipmap-anydpi-v26", "ic_launcher_round.xml"), ADAPTIVE)
    write(os.path.join(res, "values", "ic_launcher_background.xml"), COLORS)
    print("installed launcher icons")


if __name__ == "__main__":
    if not os.path.isdir(ANDROID):
        fail("android/ folder not found. Run: flutter create --platforms=android .")
    patch_gradle()
    patch_manifest()
    patch_icons()
    print("patch_android: done")
