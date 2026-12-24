"""The clipboard uses the engine's registry snapshot, without private suffixes."""
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from phone.build import stage_domain_suffixes


class ClipboardBuildTest(unittest.TestCase):
    def test_domain_suffixes(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / 'src/net/base/registry_controlled_domains/effective_tld_names.dat'
            source.parent.mkdir(parents=True)
            source.write_text("""// ===BEGIN ICANN DOMAINS===
// top-level domains
com
com.cn
*.uk
!cities.uk
中国
// ===END ICANN DOMAINS===
site.invalid
""", encoding='utf-8')
            dest = root / 'web_engine/src/main/ets/utils/PhoneDomainSuffixes.ets'
            dest.parent.mkdir(parents=True)
            stage_domain_suffixes(root, root)
            self.assertIn('" cn com uk xn--fiqs8s "', dest.read_text(encoding='utf-8'))
