#!/usr/bin/env python3
"""Pool deterministic balance_sim logs; replacement logs supersede matching deck/stake rows."""
import argparse
import collections
import json
import math
import re
from pathlib import Path

ROW = re.compile(r"^(\w+)\s+A(\d+)\s+\|\s+(\d+)\s+(\d+)\s+[\d.]+%\s+([\d.]+)\s+(\d+)\s+(\d+)$")


def read_logs(paths):
    rows = []
    for path in paths:
        text = Path(path).read_text()
        if 'SCRIPT ERROR' in text or 'TOP PICKS' not in text:
            raise ValueError(f'Incomplete or failed simulation: {path}')
        for line in text.splitlines():
            match = ROW.match(line)
            if match:
                deck, stake, runs, wins, avg_floor, best_floor, avg_score = match.groups()
                rows.append(dict(deck=deck.lower(), stake=int(stake), runs=int(runs), wins=int(wins),
                                 avg_floor=float(avg_floor), best_floor=int(best_floor), avg_score=int(avg_score)))
    return rows


def pool(rows):
    runs = sum(row['runs'] for row in rows)
    wins = sum(row['wins'] for row in rows)
    rate = wins / runs
    z2 = 1.96 ** 2
    center = (rate + z2 / (2 * runs)) / (1 + z2 / runs)
    half = 1.96 * math.sqrt(rate * (1 - rate) / runs + z2 / (4 * runs * runs)) / (1 + z2 / runs)
    return dict(runs=runs, wins=wins, win_percent=round(100 * rate, 2),
                wilson_95_percent=[round(100 * (center - half), 2), round(100 * (center + half), 2)],
                avg_floor=round(sum(row['avg_floor'] * row['runs'] for row in rows) / runs, 2),
                avg_score=round(sum(row['avg_score'] * row['runs'] for row in rows) / runs))


def summarize(rows):
    by_stake = collections.defaultdict(list)
    by_deck = collections.defaultdict(lambda: collections.defaultdict(list))
    for row in rows:
        by_stake[str(row['stake'])].append(row)
        by_deck[row['deck']][str(row['stake'])].append(row)
    return dict(total_runs=sum(row['runs'] for row in rows),
                by_stake={key: pool(value) for key, value in sorted(by_stake.items())},
                by_deck={deck: {stake: pool(value) for stake, value in sorted(stakes.items())}
                         for deck, stakes in sorted(by_deck.items())})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logs', nargs='+')
    parser.add_argument('--replace', nargs='+', default=[])
    parser.add_argument('--out', type=Path)
    args = parser.parse_args()
    rows = read_logs(args.logs)
    replacements = read_logs(args.replace)
    keys = {(row['deck'], row['stake']) for row in replacements}
    rows = [row for row in rows if (row['deck'], row['stake']) not in keys] + replacements
    result = summarize(rows)
    text = json.dumps(result, indent=2, ensure_ascii=False) + '\n'
    if args.out:
        args.out.write_text(text)
    else:
        print(text, end='')


if __name__ == '__main__':
    main()
