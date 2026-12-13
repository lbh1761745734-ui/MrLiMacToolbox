#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import json,re,pathlib
root=pathlib.Path('Locales')
catalogs={p.stem:json.loads(p.read_text()) for p in root.glob('*.json')}
assert len(catalogs)==18
en=catalogs['en']
for lang,values in catalogs.items():
    assert set(values)==set(en),lang
    for k,v in values.items():
        assert v.strip() or k==' 结束',(lang,k)
        assert sorted(re.findall(r'\{\d+\}',k))==sorted(re.findall(r'\{\d+\}',v)),(lang,k,v)
        if lang not in ('ja','zh-Hant'):assert not re.search('[一-龥]',v),(lang,k)
for code in list(catalogs)+['zh-Hans']:
    assert (root/'Bundles'/(code+'.lproj')/'InfoPlist.strings').is_file(),code
print('PASS',len(en),'strings and placeholders in',len(catalogs)+1,'languages')
PY
d="$(mktemp -d "${TMPDIR:-/tmp}/MrLiLanguages.XXXXXXXX")"
trap 'rm -rf "$d"' EXIT
ditto Locales "$d/Locales"
swiftc -swift-version 5 -D ARTBOARD Sources/Localization.swift Tests/LocalizationCheck.swift -o "$d/check"
"$d/check"
