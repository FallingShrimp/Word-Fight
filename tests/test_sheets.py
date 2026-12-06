"""Check E/C reciprocal links and R/ loading. No third-party packages required.
Usage: python tests/test_sheets.py [sheets_directory]
Exit 0 means structure and links pass, not that meanings are linguistically correct.
"""
from pathlib import Path
import argparse
import sys


def check_sheets(folder):
    errors = []
    cache = {}
    def read(path, stack=()):
        path = path.resolve()
        if path in stack:
            errors.append(f'{path}: reference cycle'); return {}
        if path in cache: return cache[path]
        if not path.is_file():
            errors.append(f'{path}: referenced file missing'); return {}
        nodes = {}
        try: lines = path.read_text(encoding='utf-8-sig').splitlines()
        except (OSError, UnicodeError) as exc:
            errors.append(f'{path}: {exc}'); return {}
        for number, line in enumerate(lines, 1):
            if not line.strip(): continue
            loc = f'{path.name}:{number}'
            command, sep, payload = line.partition('/')
            key, colon, rest = payload.partition(':')
            command = command.lower().strip(); key = key.strip()
            if not sep or not colon or command not in ('e', 'c', 'r'):
                errors.append(f'{loc}: invalid command/format'); continue
            if command == 'r':
                if key or not rest.strip(): errors.append(f'{loc}: invalid reference')
                incoming = read(path.parent / rest.strip(), stack + (path,))
            else:
                links = tuple(x.strip() for x in rest.split(','))
                if not key or any(not x for x in links): errors.append(f'{loc}: empty key/meaning')
                if len(set(links)) != len(links): errors.append(f'{loc}: repeated meaning: {key}')
                if ';' in rest or '；' in rest: errors.append(f'{loc}: meanings must use ASCII commas')
                incoming = {key: (command, frozenset(links))}
            for name, node in incoming.items():
                if name in nodes and nodes[name] != node:
                    errors.append(f'{loc}: conflicting override of {name}')
                nodes[name] = node
        cache[path] = nodes
        return nodes

    files = sorted(folder.glob('*.txt'))
    if not files: errors.append(f'{folder}: no .txt sheets')
    global_nodes = {}
    for path in files:
        for name, node in read(path).items():
            if name in global_nodes and global_nodes[name] != node:
                errors.append(f'{path.name}: cross-file conflict for {name}')
            global_nodes[name] = node
    # Cross-sheet references are allowed: validate against the union of all tables.
    for name, (kind, links) in global_nodes.items():
        for other in links:
            if other not in global_nodes:
                errors.append(f'{name} -> {other}: target missing'); continue
            other_kind, reverse = global_nodes[other]
            if kind == other_kind: errors.append(f'{name} -> {other}: must link E to C or C to E')
            if name not in reverse: errors.append(f'{name} -> {other}: reverse link missing')
    # Each R/ entry point must also be complete using only the files it loads.
    for path in files:
        if not any(x.lower().startswith('r/') for x in path.read_text(encoding='utf-8-sig').splitlines()): continue
        loaded = cache[path.resolve()]
        for name, (_, links) in loaded.items():
            for other in links:
                if other not in loaded: errors.append(f'{path.name}: loading leaves {name} -> {other} unresolved')
    return errors, global_nodes, len(files)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', nargs='?', type=Path, default=Path(__file__).resolve().parents[1] / 'sheets')
    args = parser.parse_args()
    errors, nodes, count = check_sheets(args.folder)
    for error in sorted(set(errors)): print('FAIL:', error)
    print(f'{count} files; {sum(v[0] == "e" for v in nodes.values())} English nodes; '
          f'{sum(v[0] == "c" for v in nodes.values())} Chinese nodes; '
          f'{sum(len(v[1]) for v in nodes.values())} directed links; {len(set(errors))} errors')
    sys.exit(bool(errors))
