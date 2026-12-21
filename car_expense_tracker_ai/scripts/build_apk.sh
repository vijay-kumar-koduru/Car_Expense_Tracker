#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "$0")/.." && pwd)"
source "$PROJECT_DIR/build.config.sh"
cd "$PROJECT_DIR"

if [[ ! -f signing.jks ]]; then
  echo "Missing project signing key: $PROJECT_DIR/signing.jks" >&2
  exit 1
fi

flutter create --platforms=android --project-name "$FLUTTER_PROJECT_NAME" .
sed -i "s/android:label=\"[^\"]*\"/android:label=\"$APP_NAME\"/" android/app/src/main/AndroidManifest.xml

# ---- NEW: Android Auto media support ----
flutter pub add flutter_carplay

M=android/app/src/main/AndroidManifest.xml
mkdir -p android/app/src/main/res/xml
cat > android/app/src/main/res/xml/automotive_app_desc.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<automotiveApp>
    <uses name="template"/>
</automotiveApp>
EOF

if ! grep -q "flutter_android_auto.AndroidAutoService" "$M"; then
  sed -i 's#<application#<uses-feature android:name="android.software.car.app.library" android:required="false"/>\n    <uses-permission android:name="androidx.car.app.MEDIA_TEMPLATES"/>\n    <application#' "$M"
  sed -i 's#</application>#    <meta-data android:name="com.google.android.gms.car.application" android:resource="@xml/automotive_app_desc"/>\n        <meta-data android:name="androidx.car.app.minCarApiLevel" android:value="1"/>\n        <service android:name="com.oguzhnatly.flutter_android_auto.AndroidAutoService" android:exported="true">\n            <intent-filter>\n                <action android:name="androidx.car.app.CarAppService"/>\n                <category android:name="androidx.car.app.category.MEDIA"/>\n            </intent-filter>\n        </service>\n    </application>#' "$M"
fi
# ---- END NEW ----

mkdir -p fonts
for weight in Regular SemiBold; do
  curl -fsSL -o "fonts/Poppins-$weight.ttf" "https://raw.githubusercontent.com/google/fonts/main/ofl/poppins/Poppins-$weight.ttf"
done

signing_config='rootProject.file("../signing.jks")'
if ! grep -Fq "$signing_config" android/app/build.gradle.kts; then
  printf '\nandroid { signingConfigs { getByName("debug") { storeFile = %s } } }\n' "$signing_config" >> android/app/build.gradle.kts
fi

flutter pub get
flutter build apk --release --build-number="${GITHUB_RUN_NUMBER:-1}"
