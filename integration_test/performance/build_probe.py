"""Build the test-only profile APK without touching IDE/build configurations."""
import json
from pathlib import Path
import shutil
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
APP = 'dev.shiori.reader.benchmark'
FLUTTER = ROOT / '.fvm/flutter_sdk/bin/flutter'


def output(*args):
    return subprocess.run(args, cwd=ROOT, text=True, capture_output=True,
                          check=True).stdout.strip()


def revision():
    sdk = json.loads(output(FLUTTER, '--version', '--machine'))
    return {
        'commit': output('git', 'rev-parse', 'HEAD'),
        'dirty': bool(output('git', 'status', '--porcelain')),
        'sdk': {k: sdk[k] for k in ('frameworkVersion', 'frameworkRevision',
                                     'engineRevision', 'dartSdkVersion')},
    }


def aapt_path():
    local = ROOT / 'android/local.properties'
    sdk = next(line.split('=', 1)[1] for line in local.read_text().splitlines()
               if line.startswith('sdk.dir='))
    return max((Path(sdk) / 'build-tools').glob('*/aapt'),
               key=lambda p: p.parent.name)


def verify_apk(apk):
    aapt = aapt_path()
    info = output(aapt, 'dump', 'badging', apk)
    manifest = output(aapt, 'dump', 'xmltree', apk, 'AndroidManifest.xml')
    if (not info.startswith(f"package: name='{APP}' ") or
            "application-label:'Shiori Benchmark'" not in info or
            'android.permission.INTERNET' in info or
            'android.permission.REQUEST_INSTALL_PACKAGES' in info or
            'android.intent.action.SEND' in manifest or
            'android.intent.action.VIEW' in manifest or
            'android:testOnly' not in manifest):
        raise ValueError('Not an isolated offline Shiori Benchmark APK')


def build(work, stages):
    # A disposable project also prevents a later IDE build from inheriting
    # FLUTTER_TARGET, signing properties, or a benchmark manifest.
    for name in ('lib', 'assets', 'third_party', 'integration_test/performance',
                 'android/gradle', 'android/app/src/main'):
        shutil.copytree(ROOT / name, work / name, ignore=shutil.ignore_patterns(
            '__pycache__', '.dart_tool', 'build', '.gradle'))
    for name in ('pubspec.yaml', 'pubspec.lock', '.flutter-plugins-dependencies',
                 '.dart_tool/package_config.json', '.dart_tool/package_graph.json',
                 'test/data/local/support/epub_fixtures.dart', 'android/gradlew',
                 'android/local.properties', 'android/build.gradle.kts',
                 'android/gradle.properties', 'android/settings.gradle.kts'):
        (work / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(ROOT / name, work / name)
    shutil.copy(HERE / 'android/build.gradle.kts', work / 'android/app')
    shutil.copy(HERE / 'android/AndroidManifest.xml', work / 'android/app/src/main')
    subprocess.run([FLUTTER.resolve(), 'build', 'apk', '--profile', '--no-pub',
                    '--target-platform', 'android-arm64',
                    '--target', 'integration_test/performance/benchmark.dart',
                    '--dart-define=SHIORI_PLAN=' + ','.join(stages)],
                   cwd=work, check=True)
    apk = work / 'build/app/outputs/flutter-apk/app-profile.apk'
    verify_apk(apk)
    return apk
