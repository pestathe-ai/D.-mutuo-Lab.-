"""Modifiche ad android/ dopo flutter create. Si ferma se il modello è cambiato."""
import pathlib, shutil

def cambia(p, *coppie):
    s = p.read_text()
    for a, b in coppie:
        if a not in s:
            raise SystemExit(f'error: in {p} non trovo: {a}')
        s = s.replace(a, b, 1)
    p.write_text(s)

app = pathlib.Path('android/app')
m = app / 'src/main/AndroidManifest.xml'
if 'POST_NOTIFICATIONS' not in m.read_text():
    cambia(m,
        ('    <application', '    <uses-permission android:name="android.permission.INTERNET"/>\n'
         '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
         '    <application\n        android:allowBackup="false"\n        android:fullBackupContent="false"'),
        ('android:label="d_mutuo_lab"', 'android:label="D. Mutuo Lab"'),
        ('<queries>', '<queries>\n        <intent>\n            <action android:name="android.intent.action.VIEW"/>\n'
         '            <data android:scheme="https"/>\n        </intent>'))
g = app / 'build.gradle.kts'
if 'desugar' not in g.read_text():
    cambia(g,
        ('compileSdk = flutter.compileSdkVersion', 'compileSdk = 37'),
        ('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true'))
    with g.open('a') as f:
        f.write('\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')
for d in ('drawable', 'raw'):
    shutil.copytree(f'tool/android/{d}', app / 'src/main/res' / d, dirs_exist_ok=True)
