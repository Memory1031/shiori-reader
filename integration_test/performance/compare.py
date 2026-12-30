"""Compare one or more chronologically paired, local Android profile runs."""
import argparse
import json
from pathlib import Path
from statistics import median
import sys

QUICK = ['core']
FULL = QUICK + ['images', 'stress', 'completion', 'seed', 'epub.first', 'txt.first',
                'txt.delayed', 'epub.delayed', 'epub.saved', 'txt.saved']
SUITES = {'quick': QUICK, 'full': FULL, 'fold': ['fold']}
FOLD_TEXT = {f'P7.{kind}.{path}' for kind in ('single', 'short')
             for path in ('direct', 'directBack', 'burst', 'burstBack', 'drag', 'font')}


def metrics(report):
    rows = {}
    for stage in report['stages']:
        for name, sample in stage['samples'].items():
            frames = sample.get('timingsUs')
            if not frames:
                continue
            budget = 1e6 / stage['display']['hz']
            gaps = [b[0] - a[0] for a, b in zip(frames, frames[1:])]

            def p95(values):
                return sorted(values)[round((len(values)-1)*.95)] / 1000

            rows[name] = dict(
                ms=sample['elapsedMs'], frames=len(frames),
                ui=p95([f[1] for f in frames]),
                raster=p95([f[2] for f in frames]),
                gap=p95(gaps) if gaps else None,
                over=100 * sum(max(f[1:]) > budget for f in frames) / len(frames),
                rss=sample['peakRss'] / 1048576, chunks=sample.get('measuredChunks'),
                settle=sample.get('settleMs'), discarded=sample.get('discardedChunks'))
        if stage['stage'] == 'images' and stage.get('status') == 'pass':
            memory = stage['checks']['images']['memory']
            rows['images'] = dict(rss=max(m['peakRss'] for m in memory) / 1048576)
    return rows


def summarize(report):
    lines = [f"# {report['suite']} · {report['status']}", '',
             f"{report['device']['product.model']} · {report['source']['commit'][:10]}"
             + ('（有未提交改动）' if report['source']['dirty'] else ''),
             '', '操作 | ms | 帧 | UI p95 ms | Raster p95 ms | 帧间隔 p95 ms | 超预算 % | 峰值 MiB | 测量块',
             '---|---:|---:|---:|---:|---:|---:|---:|---:']
    for name, row in metrics(report).items():
        cells = [row.get(k) for k in ('ms', 'frames', 'ui', 'raster', 'gap', 'over', 'rss', 'chunks')]
        lines.append(' | '.join([name] + [
            '—' if v is None else str(v) if isinstance(v, int) else f'{v:.2f}' for v in cells]))
    for stage in report['stages']:
        checks = stage['checks']
        if stage.get('status') != 'pass':
            continue
        if stage['stage'] == 'core':
            lines.extend(['', f"九次翻页写入 {checks['writes']} 次，取消写入 {checks['cancelWrites']} 次。"])
        elif stage['stage'] == 'fold':
            lines.extend(['', '操作 | 最终窗口到正文可见 ms | 中间版式测量块', '---|---:|---:'])
            for name, sample in stage['samples'].items():
                if name in FOLD_TEXT:
                    lines.append(f"{name} | {sample['settleMs']:.2f} | {sample['discardedChunks']}")
            lines.extend(['', f"图文往返：取图 {checks['mediaRequests']} 次，"
                          f"显示的图像句柄 {checks['rasters']} 个。"])
        elif stage['stage'] == 'completion':
            lines.append('完成页：' + '、'.join(checks['completion']) + '。')
        elif '.' in stage['stage']:
            positions = [checks[p]['exit'] for p in ('cold', 'warm')]
            anchors = ' → '.join(f'块 {p[0]} 的 {p[1]:.1%}' for p in positions)
            lines.append(f"{stage['stage']}：两次退出时保存于 {anchors}，书签及中间写入已核对。")
    if report.get('error'):
        lines.extend(['', report['error']])
    return '\n'.join(lines) + '\n'


class Incompatible(ValueError):
    pass


def conditions(report):
    if report['schema'] != 1:
        raise Incompatible('报告版本不支持')
    if report['status'] != 'pass':
        raise ValueError(report.get('error', '未完成'))
    stages = report['stages']
    if [s['stage'] for s in stages] != SUITES[report['suite']]:
        raise ValueError('场景不完整')
    if any(s['status'] != 'pass' for s in stages):
        raise ValueError('场景失败')
    return {**{k: report[k] for k in ('protocol', 'fixture', 'mode', 'suite', 'font',
                                       'turn', 'waitsMs', 'device')},
            'sdk': report['source']['sdk'], 'display': [s['display'] for s in stages],
            'prewarm': {k: v['readyAtStart'] for s in stages
                        for k, v in s['samples'].items() if 'readyAtStart' in v},
            'operations': [sorted(s['samples']) for s in stages]}


def outcomes(report):
    result = {}
    for stage in report['stages']:
        checks = stage['checks']
        if stage['stage'] == 'core':
            if checks['cancelWrites'] or not checks['writes'] or checks['imagePages'] < 1:
                raise ValueError('取消、保存或图文断言失败')
            result['saved'] = checks['nineTurns'], checks['afterReflow']
        elif stage['stage'] == 'fold':
            if set(stage['samples']) != FOLD_TEXT | {'P7.mixed'}:
                raise ValueError('动态窗口场景不完整')
            if checks['mediaRequests'] != 1 or checks['rasters'] < 1:
                raise ValueError('图文重排未通过')
            for name in FOLD_TEXT:
                sample = stage['samples'][name]
                if not 0 < sample['settleMs'] <= sample['elapsedMs'] or sample['discardedChunks'] < 0:
                    raise ValueError(f'{name} 重排测量错误')
        elif stage['stage'] == 'completion':
            if set(checks['completion']) != {'curl', 'cover', 'slide'}:
                raise ValueError('完成页效果不完整')
        elif stage['stage'] == 'images':
            images = checks['images']
            if (len(images['memory']) != 10 or
                    any(images[f'images{i}']['visited'] != 20 for i in range(1, 11))):
                raise ValueError('图文内存采样不完整')
        elif '.' in stage['stage']:
            for p in ['cold', 'warm']:
                if not checks[p]['bookmarkOK']:
                    raise ValueError('书签错误')
                result[stage['stage'] + p] = checks[p]['exit']
        for name, sample in stage['samples'].items():
            if not sample['timingsUs']:
                raise ValueError(f'{name} 缺少帧数据')
            if not name.endswith('.shelf'):
                result[name] = sample['position'], sample['page']
    if not result:
        raise ValueError('空报告')
    return result


def hint(field, name, a, b, enough, frame):
    # Conservative: require consistent direction and exceed observed run spread.
    if not enough:
        return '仅观察'
    base, after = median(a), median(b)
    if field in ('ms', 'settle') and abs(after - base) < frame:
        return '不足一帧'
    if min(b) <= max(a):
        return '区间重叠' if after > base else '—'
    if field == 'over':
        delta, low, high = after - base, 1, 3
    elif not base:
        return '零基线'
    else:
        delta = (after - base) * 100 / base
        low, high = (10, 25) if field == 'chunks' else (10, 20)
        if field == 'ms' and name == 'P1.continuous':
            low, high = 5, 10
    return '明显退化' if delta >= high else '关注' if delta >= low else '—'


def compare(before, after):
    if not before or len(before) != len(after):
        raise Incompatible('需要等量的基线和候选报告')
    first = conditions(before[0])
    expected = outcomes(before[0])
    for group in (before, after):
        if any(r['source'] != group[0]['source'] for r in group):
            raise Incompatible('同一侧混入不同版本或工作区状态')
    for report in before + after:
        config = conditions(report)
        mismatch = [k for k in first if config[k] != first[k]]
        if mismatch:
            raise Incompatible('条件不同：' + ', '.join(mismatch))
        actual = outcomes(report)
        if actual != expected:
            raise ValueError('结果不一致：' + ', '.join(
                k for k in expected if expected[k] != actual.get(k)))
    ordered = [r for pair in zip(before, after) for r in pair]
    enough = len(before) >= 3 and all(a['ended'] < b['started']
                                      for a, b in zip(ordered, ordered[1:]))
    frame = 1000 / first['display'][0]['hz']
    left, right = list(map(metrics, before)), list(map(metrics, after))
    lines = [f'正确性一致 · {len(before)} 组' + (
        '交错对照' if enough else '，不足三组交错对照，仅观察波动'), '',
        'ms：耗时；rss：峰值 MiB；over：超预算帧占比（差值为百分点）；chunks：测量块数。', '',
        '操作 | 指标 | 基线中位 | 候选中位 | 逐组差值（候选−基线） | 提示',
        '---|---|---:|---:|---|---']
    if first['suite'] == 'fold':
        lines[2] += ' settle：最终尺寸到正文可见的毫秒数；discarded：中间版式测量块数。'
    for name in left[0]:
        for field in ('ms', 'rss', 'over', 'chunks', 'settle', 'discarded'):
            if left[0][name].get(field) is None:
                continue
            a, b = ([row[name][field] for row in side] for side in (left, right))
            diffs = ', '.join(f'{y-x:+.2f}' for x, y in zip(a, b))
            note = hint(field, name, a, b, enough, frame)
            lines.append(f'{name} | {field} | {median(a):.2f} | {median(b):.2f} | {diffs} | {note}')
    return '\n'.join(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--baseline', required=True, nargs='+', type=Path)
    parser.add_argument('--candidate', required=True, nargs='+', type=Path)
    args = parser.parse_args()

    def read(paths):
        return [json.loads(((p / 'report.json') if p.is_dir() else p).read_text()) for p in paths]

    try:
        print(compare(read(args.baseline), read(args.candidate)))
    except Incompatible as error:
        print('不可直接比较：', error, file=sys.stderr)
        return 2
    except (ValueError, KeyError, OSError, TypeError, IndexError) as error:
        print('正确性或报告校验失败：', error, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
