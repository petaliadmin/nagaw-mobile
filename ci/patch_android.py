"""Réglages Android appliqués après `flutter create` (le dossier android/ est généré en CI).

- permission INTERNET dans le manifeste principal (flutter create ne la met que pour debug) ;
- nom affiché « Nagaw » ;
- requête d'intention https (ouverture de WhatsApp via wa.me, Android 11+) ;
- icône de lancement Nagaw ;
- minSdk ≥ 21 (mobile_scanner).
"""

import pathlib
import re
import shutil
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".")
manifest = root / "android/app/src/main/AndroidManifest.xml"
text = manifest.read_text(encoding="utf-8")

if "android.permission.INTERNET" not in text:
    text = text.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )

text = re.sub(r'android:label="[^"]*"', 'android:label="Nagaw"', text, count=1)

https_query = (
    '<intent>\n'
    '            <action android:name="android.intent.action.VIEW"/>\n'
    '            <data android:scheme="https"/>\n'
    '        </intent>'
)
if 'android:scheme="https"' not in text:
    if "<queries>" in text:
        text = text.replace("<queries>", "<queries>\n        " + https_query, 1)
    else:
        text = text.replace("</manifest>", "    <queries>\n        " + https_query + "\n    </queries>\n</manifest>", 1)

manifest.write_text(text, encoding="utf-8")

res = root / "android/app/src/main/res"
for density_dir in (root / "ci/launcher").glob("mipmap-*"):
    target = res / density_dir.name
    target.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(density_dir / "ic_launcher.png", target / "ic_launcher.png")

for name in ("build.gradle.kts", "build.gradle"):
    gradle = root / "android/app" / name
    if not gradle.exists():
        continue
    g = gradle.read_text(encoding="utf-8")
    g2 = re.sub(r"minSdk(\s*=\s*|\s+)(\d+)", lambda m: f"minSdk{m.group(1)}{max(21, int(m.group(2)))}", g)
    if g2 != g:
        gradle.write_text(g2, encoding="utf-8")

print("Android : manifeste, icône et minSdk réglés.")
print(text)
