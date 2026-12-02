#!/usr/bin/env python3
"""Check every production translation unit without linking or packaging.

Usage: python3 Tools/syntax_check.py --sdk SDK --headers THEOS/include \
  --logos THEOS/vendor/logos/bin/logos.pl --output /tmp/bigtime-syntax
Requires Apple SDK headers and real Theos dependency headers; no stubs.
"""
import argparse
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk', required=True)
    parser.add_argument('--headers', required=True)
    parser.add_argument('--logos', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--clang', default='clang')
    args = parser.parse_args()
    out = Path(args.output).resolve()
    out.mkdir(parents=True, exist_ok=True)
    generated = []
    for source in (ROOT / 'Tweak.xm', ROOT / 'backboardd/Backboardd.xm'):
        target = out / (source.stem + '.mm')
        result = subprocess.run(['perl', args.logos, str(source)], capture_output=True, text=True)
        if result.returncode:
            sys.stderr.write(result.stderr)
            return result.returncode
        target.write_text(result.stdout)
        generated.append(target)
    sources = sorted(ROOT.glob('Sources/*.m')) + sorted(ROOT.glob('prefs/*.m'))
    sources += sorted(ROOT.glob('backboardd/*.mm')) + generated
    common = out / 'Common.h'
    common.write_text('#import <Foundation/Foundation.h>\n#import <UIKit/UIKit.h>\n#import <QuartzCore/QuartzCore.h>\n')
    results = []
    for arch in ('arm64', 'arm64e'):
        base = [args.clang, '-target', arch + '-apple-ios15.0', '-isysroot', args.sdk,
                '-fobjc-arc', '-fblocks', '-Wall', '-Werror', '-Wno-unused-function',
                '-I' + str(ROOT / 'Headers'), '-I' + str(ROOT / 'Sources'),
                '-I' + args.headers, '-F' + args.sdk + '/System/Library/PrivateFrameworks']
        pch = out / ('Common-' + arch + '.pch')
        subprocess.run(base + ['-x', 'objective-c-header', str(common), '-o', str(pch)], check=True)
        for source in sources:
            flags = ['-std=c++17'] if source.suffix == '.mm' else ['-include-pch', str(pch)]
            result = subprocess.run(base + flags + ['-fsyntax-only', str(source)], capture_output=True, text=True)
            log = out / (arch + '-' + source.parent.name + '-' + source.name + '.log')
            log.write_text(result.stdout + result.stderr)
            label = str(source.relative_to(ROOT)) if source.is_relative_to(ROOT) else source.name
            results.append(dict(arch=arch, source=label, returncode=result.returncode, log=str(log)))
            print(arch, label, 'PASS' if result.returncode == 0 else 'FAIL', flush=True)
            if result.returncode:
                print(result.stderr, flush=True)
        (out / 'results.json').write_text(json.dumps(results, indent=2) + '\n')
    passed = sum(item['returncode'] == 0 for item in results)
    print(f'{passed}/{len(results)} translation-unit checks passed')
    return int(passed != len(results))

if __name__ == '__main__':
    raise SystemExit(main())
