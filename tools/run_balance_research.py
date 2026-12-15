#!/usr/bin/env python3
"""Reproducible balance research. Each job keeps logs and per-run JSONL records."""
import argparse
import concurrent.futures
import hashlib
import json
import math
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]


def interval(wins, runs):
    z = 1.96
    p = wins / runs
    center = (p + z*z/(2*runs)) / (1 + z*z/runs)
    half = z * math.sqrt(p*(1-p)/runs + z*z/(4*runs*runs)) / (1 + z*z/runs)
    return [round(100*(center-half), 2), round(100*(center+half), 2)]


def stats(rows):
    wins = sum(r['victory'] for r in rows)
    values = sorted(r['max_turn_score'] for r in rows)
    return dict(runs=len(rows), wins=wins, win_percent=round(100*wins/len(rows), 2),
                wilson_95_percent=interval(wins, len(rows)),
                avg_fights_cleared=round(sum(r['floors'] for r in rows)/len(rows), 2),
                turn_peak_percentiles={str(p): values[round((len(values)-1)*p/100)] for p in (50, 90, 99, 100)},
                max_depth=max(r['max_depth'] for r in rows),
                cascade_cap_hits=sum(r['cascade_cap_hits'] for r in rows),
                runs_with_turn_at_least={str(t): sum(r['max_turn_score'] >= t for r in rows) for t in (1000, 10000, 100000)})


def summarize(out, jobs):
    groups = {}
    failures = []
    for job in jobs:
        log = (out / (job['name'] + '.log')).read_text()
        rows = [json.loads(line) for line in (out / (job['name'] + '.jsonl')).read_text().splitlines()]
        if 'SCRIPT ERROR' in log or 'ERROR:' in log or 'TOP SCORES:' not in log:
            failures.append(job['name'])
        if len(rows) != job['expected']:
            failures.append(f"{job['name']}: expected {job['expected']}, got {len(rows)}")
        groups.setdefault(job['group'], []).extend(rows)
    if failures:
        raise RuntimeError(f'Failed/incomplete jobs: {failures}')
    result = {'total_runs': sum(map(len, groups.values())), 'groups': {}}
    for name, rows in groups.items():
        keys = [(r['deck'], r['stake'], r['seed']) for r in rows]
        if len(keys) != len(set(keys)):
            raise RuntimeError(f'Duplicate runs within {name}')
        detail = {}
        for deck, stake, _ in keys:
            key = f'{deck}/A{stake}'
            if key not in detail:
                detail[key] = stats([r for r in rows if r['deck'] == deck and r['stake'] == stake])
        by_stake = {str(s): stats([r for r in rows if r['stake'] == s]) for s in sorted({r['stake'] for r in rows})}
        deaths = {}
        for r in rows:
            if not r['victory']:
                floor = str(r['floors'])
                deaths[floor] = deaths.get(floor, 0) + 1
        result['groups'][name] = dict(**stats(rows), by_stake=by_stake, by_deck_stake=detail,
                                     deaths_by_fights_cleared=deaths,
                                     records=sorted(rows, key=lambda r: r['max_turn_score'], reverse=True)[:5])
    baseline = {(r['deck'], r['stake'], r['seed']): r for r in groups.get('normal/greedy', [])}
    result['paired_vs_normal_greedy'] = {}
    for name, rows in groups.items():
        if name == 'normal/greedy' or name.startswith('forced/'):
            continue
        pairs = [(baseline[(r['deck'], r['stake'], r['seed'])], r) for r in rows
                 if (r['deck'], r['stake'], r['seed']) in baseline]
        if pairs:
            base_only = sum(a['victory'] and not b['victory'] for a, b in pairs)
            probe_only = sum(b['victory'] and not a['victory'] for a, b in pairs)
            result['paired_vs_normal_greedy'][name] = dict(pairs=len(pairs), baseline_only_wins=base_only,
                probe_only_wins=probe_only, probe_minus_baseline_percent=round(100*(probe_only-base_only)/len(pairs), 2))
    (out / 'summary.json').write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--out', type=Path, default=ROOT / 'docs/balance/research')
    parser.add_argument('--runs', type=int, default=100, help='Seeds per deck/stake for the 80-cell main matrix')
    parser.add_argument('--probe-runs', type=int, default=10)
    parser.add_argument('--workers', type=int, default=8)
    parser.add_argument('--seed-offset', type=int, default=10000)
    parser.add_argument('--suite', choices=('standard', 'ablation', 'rare_builder', 'engines'), default='standard')
    parser.add_argument('--summarize-only', action='store_true')
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    if args.summarize_only:
        jobs = json.loads((out / 'manifest.json').read_text())['jobs']
        print(json.dumps(summarize(out, jobs), ensure_ascii=False))
        return
    if args.runs < 1 or args.probe_runs < 1 or args.workers < 1:
        parser.error('runs, probe-runs and workers must be positive')
    if (out / 'manifest.json').exists():
        parser.error('Output directory already contains a manifest; choose a fresh directory')
    jobs = []
    def add(name, group, options, expected):
        jobs.append(dict(name=name, group=group, options=options, expected=expected))
    for shard in range(args.workers):
        count = len(range(shard, args.runs, args.workers))
        if count:
            add(f'matrix-{shard}', 'normal/greedy',
                [f'--runs={args.runs}', '--stakes=0,1,2,3,4,5,6,7', f'--shards={args.workers}', f'--shard={shard}'], count*80)
    for policy in ('elite', 'skip_gold_early', 'skip_upgrade_early'):
        add(policy, f'{policy}/greedy', [f'--runs={args.probe_runs}', '--stakes=0,2,4,7', f'--policy={policy}'], args.probe_runs*40)
    for agent in ('random', 'largest'):
        add(agent, f'normal/{agent}', [f'--runs={args.probe_runs}', '--stakes=0,2,4,7', f'--agent={agent}'], args.probe_runs*40)
    builds = {
        'bridge_demolition': ('rainbow_bridge,red_laser,yellow_bolt,orange_meteor,glass_edge,demolition', 'rainbow_prism,blast_core'),
        'red_mono': ('red_orb,red_frenzy,red_ember,red_mirror,red_harvest,red_laser', 'red_lens'),
        'glass_rainbow': ('rainbow_bridge,glass_edge,glass_cannon,molten_core,rainbow_weave,fragile_genius', 'rainbow_prism'),
        'gold_bombs': ('golden_touch,gilded_vein,gold_fever,demolition,bomb_shell,shatter_blast', 'blast_core'),
    }
    for name, (cards, relics) in builds.items():
        add(name, f'forced/{name}', [f'--runs={args.probe_runs*5}', '--decks=base', '--stakes=0,7', f'--set-cards={cards}', f'--extra-relics={relics}'], args.probe_runs*10)
    if args.suite == 'ablation':
        jobs.clear()
        core = 'rainbow_bridge,red_frenzy,glass_edge,yellow_bolt,rainbow_bridge,red_frenzy'
        variants = {
            'double_bridge': (core, 'rainbow_prism'),
            'single_bridge': (core.replace('yellow_bolt,rainbow_bridge', 'yellow_bolt,red_ember'), 'rainbow_prism'),
            'no_prism': (core, ''),
            'no_glass': (core.replace('glass_edge', 'blue_ice'), 'rainbow_prism'),
        }
        for name, (cards, relics) in variants.items():
            options = [f'--runs={args.runs}', '--decks=base', '--stakes=0,7', f'--set-cards={cards}']
            if relics:
                options.append(f'--extra-relics={relics}')
            add(name, f'forced/{name}', options, args.runs*2)
    if args.suite == 'rare_builder':
        jobs.clear()
        for shard in range(args.workers):
            count = len(range(shard, args.runs, args.workers))
            if count:
                add(f'rare-builder-{shard}', 'normal/rare_builder',
                    [f'--runs={args.runs}', '--stakes=0,7', f'--shards={args.workers}', f'--shard={shard}'], count*20)
                jobs[-1]['script'] = 'res://tests/balance_rare_builder.gd'
    if args.suite == 'engines':
        jobs.clear()
        for shard in range(args.workers):
            count = len(range(shard, args.runs, args.workers))
            if count:
                add(f'engine-matrix-{shard}', 'normal/engine_builder',
                    [f'--runs={args.runs}', '--stakes=0,1,2,3,4,5,6,7', f'--shards={args.workers}', f'--shard={shard}'], count*80)
                jobs[-1]['script'] = 'res://tests/balance_engine_builder.gd'
        builds = {
            'reactor': 'thermal_reactor,orange_barrel,orange_ram,red_frenzy,green_vine,red_orb',
            'reactor_control': 'green_growth,orange_barrel,orange_ram,red_frenzy,green_vine,red_orb',
            'ice_bank': 'ice_bank,blue_ice,blue_glacier,blue_storm,red_orb,purple_vortex',
            'ice_control': 'blue_prism,blue_ice,blue_glacier,blue_storm,red_orb,purple_vortex',
            'condenser': 'condenser,purple_vortex,purple_battery,purple_echo,purple_maelstrom,red_orb',
            'condenser_control': 'purple_surge,purple_vortex,purple_battery,purple_echo,purple_maelstrom,red_orb',
            'mixed': 'thermal_reactor,ice_bank,condenser,blue_ice,purple_vortex,orange_barrel',
            'double_reactor': 'thermal_reactor,thermal_reactor,orange_barrel,red_frenzy,green_vine,red_orb',
        }
        for name, cards in builds.items():
            add(name, f'forced/{name}', [f'--runs={args.probe_runs}', '--decks=base', '--stakes=0,2,4,7', f'--set-cards={cards}'], args.probe_runs*4)
            jobs[-1]['script'] = 'res://tests/balance_engine_builder.gd'
    digest = hashlib.sha256()
    for path in sorted([*ROOT.glob('scripts/**/*.gd'), *ROOT.glob('resources/**/*.tres'), ROOT / 'tests/balance_sim.gd']):
        digest.update(str(path.relative_to(ROOT)).encode())
        digest.update(path.read_bytes())
    manifest = dict(source_sha256=digest.hexdigest(),
                    policy_sources={str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                                    for p in (ROOT / 'tests/balance_rare_builder.gd', ROOT / 'tests/balance_engine_builder.gd') if p.exists()},
                    rare_builder_sha256=hashlib.sha256((ROOT / 'tests/balance_rare_builder.gd').read_bytes()).hexdigest() if args.suite == 'rare_builder' else None, seed_offset=args.seed_offset, suite=args.suite, jobs=jobs,
                    note='Forced builds are injected at start; their success does not estimate natural build availability.')
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    def run(job):
        command = [args.godot, '--headless', '--path', str(ROOT), '--script', job.get('script', 'res://tests/balance_sim.gd'), '--',
                   f'--seed-offset={args.seed_offset}', f"--records={out / (job['name'] + '.jsonl')}", *job['options']]
        started = time.monotonic()
        with (out / (job['name'] + '.log')).open('w') as log:
            completed = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
        if completed.returncode:
            raise RuntimeError(f"{job['name']} exited {completed.returncode}")
        print(f"Completed {job['name']}: {job['expected']} runs in {time.monotonic()-started:.1f}s", flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as executor:
        list(executor.map(run, jobs))
    result = summarize(out, jobs)
    print(f"Verified {result['total_runs']} runs. Summary: {out / 'summary.json'}", flush=True)


if __name__ == '__main__':
    main()
