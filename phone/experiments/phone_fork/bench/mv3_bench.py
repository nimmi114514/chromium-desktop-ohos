"""Stage synthetic unpacked extensions for the existing /hold trial. See mv3_bench.md."""

import argparse
import json
from pathlib import Path


ROOT = Path(__file__).parent
PAGE = 'http://127.0.0.1:18784/hold'


def stage(directory, count, listen):
    if count not in (1, 6):
        raise ValueError('Use one or six extensions')
    worker = (ROOT / 'mv3_worker.js').read_text(encoding='utf-8')
    listener = "chrome.tabs.onCreated.addListener(() => record('tab'));"
    worker = worker.replace('/* tab listener */', listener if listen else '')
    panel = (ROOT / 'mv3_panel.js').read_text(encoding='utf-8')
    # Never reuse a directory. In particular, don't rewrite an installed fixture.
    directory.mkdir(mode=0o700)
    for index in range(1, count + 1):
        folder = directory / f'mv3_{index}'
        folder.mkdir(mode=0o700)
        manifest = {
            'name': f'Local M0 trial {index}',
            'version': '1.0',
            'manifest_version': 3,
            'permissions': ['storage'],
            'background': {'service_worker': 'worker.js'},
            'content_scripts': [{
                'matches': ['http://127.0.0.1/hold'],
                'include_globs': [PAGE],
                'js': ['panel.js'],
            }],
        }
        (folder / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
        (folder / 'worker.js').write_text(worker, encoding='utf-8')
        (folder / 'panel.js').write_text(
            panel.replace('/* slot and count */', f'const slot = {index}, count = {count};'),
            encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='New staging directory outside the browser profile')
    parser.add_argument('--count', type=int, choices=(1, 6), default=6)
    parser.add_argument('--no-tabs', action='store_true', help='Control without a tabs.onCreated listener')
    args = parser.parse_args()
    try:
        stage(args.directory, args.count, not args.no_tabs)
    except OSError as error:
        parser.error(str(error))
