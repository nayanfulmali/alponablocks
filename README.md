# Alpona Blocks

A calm block puzzle woven from Bengali alpona folk art. Flutter / Dart, Android.
Built into an APK and an AAB by GitHub Actions - you never need Android Studio.

- Drag blocks onto an 8x8 board, fill rows/columns to clear them
- **Fair hands:** every set of three blocks can always be placed (checked by a solver)
- Streak bonuses, daily challenge (same puzzle for everyone each day), undo, one revive per game
- 3 hand-drawn themes: Alpona, Nakshi Kantha, Shapla Pond
- Optional rewarded ads only for undo / revive, at most one full-screen ad per 3 games and 3 minutes
- One-time "Remove ads" purchase
- English UI, works offline, no accounts, ages 13+

Package id: `com.nayanfulmali.alponablocks` - **cannot be changed after the first Play upload.**

---

## 1. Put the project on GitHub (once)

1. On github.com click **New repository**. Name it `alpona-blocks` (Private is fine). Do not add a README.
2. On your computer, unzip `alpona_blocks.zip`, open a terminal in that folder and run:

```
git init
git add .
git commit -m "Alpona Blocks"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/alpona-blocks.git
git push -u origin main
```

(No git? Install **GitHub Desktop**, choose *Add existing repository*, then *Publish*.)
Make sure the hidden `.github` folder is included - it contains the build.

## 2. Get your first APK (about 10 minutes)

1. Open the repo > **Actions** tab. The build starts by itself after the push (or choose **Build Alpona Blocks > Run workflow**).
2. When it turns green, open the run and download **AlponaBlocks-apk** from *Artifacts*.
3. Unzip it, copy `AlponaBlocks.apk` to your phone, install it (allow "install unknown apps" when asked).

This first build uses Google's **test ads** and the debug key. It is for testing only.

**If the run is red:** open it, click the failed step, copy the red error text and send it to your developer manager (me). Fixes are normally one small change.

## 3. Create your signing key (once, before Play Store)

Google Play needs every release signed with the same key. **Back this file up - if you lose it you cannot update your app the easy way.**

```
keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

Then turn it into text (Windows PowerShell shown; on Mac/Linux use `base64 -w0 upload.jks`):

```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload.jks"))
```

In GitHub: **Settings > Secrets and variables > Actions > New repository secret**:

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | the long text from above |
| `KEYSTORE_PASSWORD` | the password you typed |
| `KEY_ALIAS` | `upload` |
| `KEY_PASSWORD` | the key password (same as above if you pressed Enter) |

Never commit `upload.jks` to the repo (`.gitignore` already blocks it).

## 4. Add your real AdMob ads (final round)

In AdMob create an Android app, then three ad units: **Banner**, **Interstitial**, **Rewarded**. Add these secrets:

| Secret | Example |
|---|---|
| `ADMOB_APP_ID` | `ca-app-pub-1234567890123456~1234567890` |
| `ADMOB_BANNER_ID` | `ca-app-pub-1234567890123456/1111111111` |
| `ADMOB_INTERSTITIAL_ID` | `ca-app-pub-1234567890123456/2222222222` |
| `ADMOB_REWARDED_ID` | `ca-app-pub-1234567890123456/3333333333` |

Do not click your own live ads while testing (that can get AdMob accounts banned). The test build is safe.

## 5. Privacy policy link

1. Repo **Settings > Pages**: Source *Deploy from a branch*, branch `main`, folder `/docs`, Save.
2. Your policy is then at `https://YOUR-USERNAME.github.io/alpona-blocks/privacy.html`.
3. **Settings > Secrets and variables > Actions > Variables > New variable**: name `PRIVACY_URL`, value = that address.
4. Use the same address in Play Console. (Private repos need a paid GitHub plan for Pages - or make the repo public; it contains no secrets.)

## 6. Publish a release

1. Edit `version:` in `pubspec.yaml` if you want a new version name (the build number goes up automatically).
2. Create a tag: `git tag v1.0.0 && git push origin v1.0.0`.
3. The tag build refuses to run unless the signing and AdMob secrets exist (so you can't ship test ads by accident). It attaches `AlponaBlocks.aab` to a GitHub Release.
4. Upload that `.aab` in Play Console > your app > Testing / Production > Create new release.

Play Console checklist, store texts and the Data-safety answers are in `store_assets/STORE_LISTING.md`.

## 7. Sending updates later

Change code (or ask your developer manager), bump `version:`, push, tag, upload the new `.aab`. Keep the same signing key and package id forever.

---

## Project layout

```
lib/game/        rules: board, pieces, fair tray generator, scoring, controller
lib/ui/          screens, painters (alpona artwork), themes
lib/services/    ads (AdMob + consent), purchases, storage, sound
test/            unit tests for the rules (run in CI)
tool/            make_assets.py (sounds/icons), patch_android.py (build setup)
docs/privacy.html
store_assets/    icon 512, feature graphic, store texts
.github/workflows/build.yml
```

The `android/` folder is generated on every build by `flutter create`, then adjusted by `tool/patch_android.py`
(API 36, AdMob id, permissions, icons, signing). That keeps the repo small and upgrade-proof.

Regenerate sounds/icons: `pip install numpy pillow && python tool/make_assets.py`.
