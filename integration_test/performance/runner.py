"""Android orchestration. This module never targets the regular app."""
import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import tempfile
import time

from build_probe import ROOT, APP, build, revision, verify_apk
from compare import QUICK, FULL, summarize

REMOTE = f'/sdcard/Android/data/{APP}/files/'


def select_device(listing, requested):
    devices = [line.split()[0] for line in listing.splitlines()
               if line.split()[1:2] == ['device']]
    if requested in devices:
        return requested
    if not requested and len(devices) == 1:
        return devices[0]
    raise ValueError('Connect one authorized device or select it with --serial')


class Device:
    def __init__(self, adb, serial):
        self.command = [adb]
        self.serial = select_device(self.adb('devices'), serial)
        self.command += ['-s', self.serial]

    def adb(self, *args, check=True):
        result = subprocess.run([*self.command, *args], capture_output=True,
                                text=True, timeout=90)
        if check and result.returncode:
            raise RuntimeError(result.stderr or result.stdout or str(args))
        return result.stdout.strip()

    def info(self):
        info = {prop: self.adb('shell', 'getprop', 'ro.' + prop)
                for prop in ('product.model', 'build.fingerprint',
                             'build.version.sdk', 'product.cpu.abilist')}
        return dict(info, serial=self.serial)

    def preflight(self):
        packages = self.adb('shell', 'pm', 'list', 'packages', '-u', APP)
        if packages and not all(line.startswith('package:') for line in packages.splitlines()):
            raise RuntimeError('Cannot verify installed packages')
        if f'package:{APP}' in packages.splitlines():
            raise RuntimeError(f'{APP} already exists; refusing to replace it')
        if 'arm64-v8a' not in self.info()['product.cpu.abilist']:
            raise RuntimeError('ARM64 device required')

    @contextmanager
    def installed(self, apk, keep):
        verify_apk(apk)
        self.preflight()
        installed = False
        try:
            reply = self.adb('install', '--no-streaming', '-R', '-t', str(apk))
            if 'Success' not in reply.splitlines():
                raise RuntimeError(reply)
            installed = True
            yield
        finally:
            if installed:
                if keep:
                    self.adb('shell', 'am', 'force-stop', APP)
                else:
                    reply = self.adb('uninstall', APP)
                    if 'Success' not in reply:
                        raise RuntimeError('Check benchmark uninstall: ' + reply)

    def read(self, name):
        raw = self.adb('exec-out', 'cat', REMOTE + name, check=False)
        if raw.startswith('{'):
            return json.loads(raw)

    def stage(self, index, name, out):
        print('Running', name, flush=True)
        self.adb('shell', 'am', 'force-stop', APP)
        launch = self.adb('shell', 'am', 'start', '-W', '-n',
                          f'{APP}/dev.shiori.reader.MainActivity')
        if 'Error:' in launch:
            raise RuntimeError(launch)
        deadline = time.monotonic() + (240 if name in ('stress', 'images') else 100)
        try:
            while time.monotonic() < deadline:
                time.sleep(1)
                result = self.read(f'stage-{index}.json')
                if result:
                    if result['stage'] != name:
                        raise ValueError('Unexpected stage: ' + result['stage'])
                    return result
                if not self.adb('shell', 'pidof', APP, check=False):
                    raise RuntimeError('Benchmark process exited')
            raise TimeoutError(name + ': check screen lock and USB authorization')
        except BaseException:
            partial = self.adb('exec-out', 'cat', REMOTE + 'pending.json', check=False)
            if partial.startswith('{'):
                (out / 'pending.json').write_text(partial)
            raise


def save(out, report):
    tmp = out / 'report.tmp'
    tmp.write_text(json.dumps(report, ensure_ascii=False, indent=2))
    tmp.replace(out / 'report.json')


def run(device, suite, stages, source, offset):
    parent = ROOT / '.tooling/reader-benchmark/runs'
    parent.mkdir(parents=True, exist_ok=True)
    out = Path(tempfile.mkdtemp(dir=parent, prefix=datetime.now().strftime('%Y%m%d-%H%M%S-')))
    print(out, flush=True)
    report = dict(schema=1, protocol=1, fixture=1, mode='profile', suite=suite,
                  font=20, turn='curl', waitsMs=[450, 5000], device=device.info(),
                  source=source, started=datetime.now(timezone.utc).isoformat(),
                  stages=[], status='running')
    save(out, report)
    try:
        for index, name in enumerate(stages, start=offset):
            result = device.stage(index, name, out)
            report['stages'].append(result)
            save(out, report)
            if result['status'] != 'pass':
                raise RuntimeError(f"{name}: {result['error']}\n{result['stack']}")
        report['status'] = 'pass'
    except BaseException as error:
        report.update(status='failed', error=str(error) or type(error).__name__)
        raise
    finally:
        report['ended'] = datetime.now(timezone.utc).isoformat()
        save(out, report)
        (out / 'summary.md').write_text(summarize(report))
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--suite', choices=['quick', 'full'], required=True)
    parser.add_argument('--serial')
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--keep-installed', action='store_true')
    parser.add_argument('--rounds', type=int, default=1, help='repeat quick in fresh processes')
    args = parser.parse_args()
    if args.rounds < 1 or (args.rounds > 1 and args.suite != 'quick'):
        parser.error('only quick supports multiple rounds')
    device = Device(args.adb, args.serial)
    device.preflight()
    stages = FULL if args.suite == 'full' else QUICK
    source = revision()
    with tempfile.TemporaryDirectory(prefix='shiori-profile-') as folder:
        apk = build(Path(folder), stages * args.rounds)
        with device.installed(apk, args.keep_installed):
            for i in range(args.rounds):
                run(device, args.suite, stages, source, i * len(stages))
