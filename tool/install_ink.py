"""Install the Android ink bridge into a fresh generated Flutter host."""
from pathlib import Path
import shutil

app = Path('android/app')
src = app / 'src/main'
package = Path('dev/tunyaa/inkcheck/brain_training')
kt = src / 'kotlin' / package / 'MainActivity.kt'
java = src / 'java' / package / 'MainActivity.java'
if not kt.exists() and not java.exists():
    raise RuntimeError('Generate the dev.tunyaa.inkcheck host first')
kt.unlink(missing_ok=True)
java.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(Path(__file__).with_name('MainActivity.java'), java)
shutil.copyfile(Path(__file__).with_name('Reader.java'), java.with_name('Reader.java'))
manifest = src / 'AndroidManifest.xml'
s = manifest.read_text().replace('android:label="brain_training"', 'android:label="MindKata · 8"')
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
manifest.write_text(s)
gradle = app / 'build.gradle.kts'
s = gradle.read_text().replace('minSdk = flutter.minSdkVersion', 'minSdk = maxOf(23, flutter.minSdkVersion)')
if 'digital-ink-recognition' not in s:
    s += '\ndependencies { implementation("com.google.mlkit:digital-ink-recognition:19.0.0") }\n'
gradle.write_text(s)
