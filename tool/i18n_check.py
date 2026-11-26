"""Lists English strings passed to t(...) in lib/ that have no Kiswahili translation
(neither in the generated web dictionary nor in mobileSw). Run from mobile/: python3 tool/i18n_check.py"""
import re, pathlib, sys

lib = pathlib.Path(__file__).resolve().parent.parent / 'lib'
lit = r"""(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")"""
def unescape(s): return s.replace("\\'", "'").replace('\\"', '"').replace('\\$', '$')

def keys(path):
    text = path.read_text()
    return {unescape(a or b) for a, b in re.findall(r'^\s*' + lit + r'\s*:', text, re.M)}

known = keys(lib / 'core/sw.dart') | keys(lib / 'core/i18n.dart')
missing = {}
for f in lib.rglob('*.dart'):
    if f.name == 'sw.dart': continue
    src = f.read_text()
    # direct t('...') calls, plus string tables fed to t() later (labels in const lists/maps)
    for m in re.finditer(r'\bt\(\s*' + lit, src):
        s = unescape(m.group(1) or m.group(2))
        if '$' in s or s in known: continue
        missing.setdefault(s, set()).add(f.relative_to(lib).as_posix())
for s, files in sorted(missing.items()):
    print(f'{s!r:90}  {", ".join(sorted(files))}')
print(f'\n{len(missing)} untranslated', file=sys.stderr)
