"""Offline host contracts: no Android SDK or phone required."""
from pathlib import Path
import unittest
from unittest.mock import Mock, patch, call

import compare
from runner import APP, Device, select_device


class IsolationTest(unittest.TestCase):
    def setUp(self):
        self.device = Device.__new__(Device)
        self.device.adb = Mock()
        self.device.info = Mock(return_value={'product.cpu.abilist': 'arm64-v8a'})
        self.verify = patch('runner.verify_apk').start()
        self.addCleanup(patch.stopall)

    def test_unambiguous_device_only(self):
        listing = 'List of devices attached\nA device\nB unauthorized\n'
        self.assertEqual(select_device(listing, None), 'A')
        with self.assertRaises(ValueError):
            select_device(listing, 'B')
        with self.assertRaises(ValueError):
            select_device(listing + 'C device\n', None)
        self.assertEqual(select_device(listing + 'C device\n', 'C'), 'C')

    def test_wrong_apk_never_touches_phone(self):
        self.verify.side_effect = ValueError()
        with self.assertRaises(ValueError), self.device.installed(Path('other'), False):
            self.fail()
        self.device.adb.assert_not_called()

    def test_existing_package_not_replaced_or_removed(self):
        self.device.adb.return_value = 'package:' + APP
        with self.assertRaisesRegex(RuntimeError, 'already exists'), self.device.installed('x', False):
            self.fail()
        self.device.adb.assert_called_once_with('shell', 'pm', 'list', 'packages', '-u', APP)

    def test_install_failure_does_not_uninstall(self):
        self.device.adb.side_effect = ['', 'Failure']
        with self.assertRaises(RuntimeError), self.device.installed('x', False):
            self.fail()
        self.assertEqual(self.device.adb.call_count, 2)

    def test_interrupted_run_only_removes_own_install(self):
        self.device.adb.side_effect = ['', 'Success', 'Success']
        with self.assertRaises(KeyboardInterrupt), self.device.installed('x', False):
            raise KeyboardInterrupt
        self.assertEqual(self.device.adb.call_args_list[1:], [
            call('install', '--no-streaming', '-R', '-t', 'x'), call('uninstall', APP)])


def sample(start=0, ms=100):
    return dict(schema=1, protocol=1, fixture=1, mode='profile', suite='quick',
                font=20, turn='curl', waitsMs=[450, 5000], device={'serial': 'A'},
                source={'sdk': 'pinned', 'commit': 'abc'}, started=start, ended=start+1,
                status='pass', stages=[dict(
                    stage='core', status='pass', display={'hz': 60},
                    checks=dict(writes=1, cancelWrites=0, nineTurns=[38], afterReflow=[1499],
                                imagePages=2),
                    samples={'P2.first': dict(elapsedMs=ms, peakRss=1024, position=[1499],
                                              measuredChunks=10, page=[0, 1, 3, 4],
                                              timingsUs=[[100, 300, 200], [20100, 50, 17000]])})])


class ComparisonTest(unittest.TestCase):
    def test_fold_compares_settling_and_discarded_work_separately(self):
        report = sample()
        report['suite'] = 'fold'
        report['device']['product.model'] = 'Test device'
        report['source']['dirty'] = False
        stage = report['stages'][0]
        original = stage['samples']['P2.first']
        stage.update(stage='fold', checks=dict(mediaRequests=1, rasters=1),
                     samples={name: dict(original, settleMs=50, discardedChunks=24)
                              for name in compare.FOLD_TEXT})
        stage['samples']['P7.mixed'] = original
        text = compare.compare([report], [report])
        self.assertIn('P7.short.drag | discarded | 24.00', text)
        self.assertIn('P7.single.burstBack | settle | 50.00', text)
        self.assertNotIn('P7.mixed | settle', text)
        self.assertIn('P7.short.drag | 50.00 | 24', compare.summarize(report))
        stage['samples']['P7.short.drag']['settleMs'] = 110
        with self.assertRaisesRegex(ValueError, '重排测量'):
            compare.outcomes(report)
        del stage['samples']['P7.short.drag']
        with self.assertRaisesRegex(ValueError, '场景不完整'):
            compare.outcomes(report)

    def test_mismatch_is_not_a_slowdown(self):
        other = sample()
        other['fixture'] += 1
        with self.assertRaises(compare.Incompatible):
            compare.compare([sample()], [other])

    def test_changed_page_and_canceled_write_fail(self):
        bad = sample()
        bad['stages'][0]['samples']['P2.first']['page'][0] = 2
        with self.assertRaisesRegex(ValueError, 'P2.first'):
            compare.compare([sample()], [bad])
        bad = sample()
        bad['stages'][0]['checks']['cancelWrites'] = 1
        with self.assertRaisesRegex(ValueError, '取消'):
            compare.compare([sample()], [bad])

    def test_frame_statistics_and_noise(self):
        stats = compare.metrics(sample())['P2.first']
        self.assertEqual((stats['over'], stats['gap'], stats['raster']), (50, 20, 17))
        self.assertIn('仅观察', compare.compare([sample()], [sample(2, 200)]))
        left = [sample(i) for i in (0, 4, 8)]
        right = [sample(i, 130) for i in (2, 6, 10)]
        self.assertIn('明显退化', compare.compare(left, right))
        self.assertNotIn('明显退化', compare.compare(left, list(reversed(right))))
        self.assertEqual(compare.hint('ms', 'P2.first', [20], [30], True, 16), '不足一帧')
        self.assertEqual(compare.hint('rss', 'images', [8, 15, 10], [12, 14, 16], True, 16), '区间重叠')
