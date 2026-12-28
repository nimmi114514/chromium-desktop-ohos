"""Stage one or six offline MV3 messaging fixtures. See mv3_port.md."""

import argparse
import json
from pathlib import Path
import re


ROOT = Path(__file__).parent
PAGE = 'http://127.0.0.1:18784/hold'
CASES = ('idle', 'active', 'once')
MIXED = ('idle', 'idle', 'active', 'active', 'once', 'once')
COUNTS = (1, len(MIXED))


def stage(directory, url=PAGE, count=1):
    if type(count) is not int or count not in COUNTS:
        raise ValueError('Expected 1 or 6 MV3 fixtures')
    match = re.fullmatch(r'http://127\.0\.0\.1:([1-9][0-9]{0,4})(/(?:test-[0-9a-fA-F]{12}/)?hold)', url)
    if not match or not 1024 <= int(match[1]) <= 65535:
        raise ValueError('Expected a loopback fixture URL without query or fragment')
    pages = {url: ''}
    pages.update({f'{url}?case={case}': case for case in CASES})
    mixed_url = f'{url}?case=mixed'
    allowed = list(pages)
    if count > 1:
        allowed.append(mixed_url)
    script = (ROOT / 'mv3_port_panel.js').read_text(encoding='utf-8')
    worker = (ROOT / 'mv3_port_worker.js').read_bytes()
    manifest = {
        'manifest_version': 3,
        'version': '1.0',
        'name': 'Local MV3 port lifetime trial',
        'background': {'service_worker': 'worker.js'},
        'content_scripts': [{
            'matches': [f'http://127.0.0.1{match[2]}*'],
            'include_globs': allowed,
            'js': ['panel.js'],
        }],
    }
    directory.mkdir(mode=0o700)
    for index in range(1, count + 1):
        folder = directory / f'mv3_{index}'
        folder.mkdir(mode=0o700)
        modes = {**pages, mixed_url: MIXED[index - 1]} if count > 1 else pages
        suffix = f'-{index}' if count > 1 else ''
        config = {**manifest, 'name': manifest['name'] + suffix}
        (folder / 'manifest.json').write_text(json.dumps(config, indent=2) + '\n', encoding='utf-8')
        (folder / 'worker.js').write_bytes(worker)
        panel = script.replace('/* exact pages */ {}', json.dumps(modes))
        panel = panel.replace("/* panel suffix */ ''", json.dumps(suffix))
        (folder / 'panel.js').write_text(panel, encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='New staging directory outside the browser profile')
    parser.add_argument('--url', default=PAGE, help='Loopback fixture URL before ?case=...')
    parser.add_argument('--count', type=int, choices=COUNTS, default=1,
                        help='Stage 6 independent extensions to enable ?case=mixed')
    args = parser.parse_args()
    try:
        stage(args.directory, args.url, args.count)
    except (ValueError, OSError) as error:
        parser.error(str(error))
