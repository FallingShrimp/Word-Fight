import tempfile
import unittest
from pathlib import Path
from test_sheets import check_sheets

class ValidatorTests(unittest.TestCase):
    def errors(self, files):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            for name,text in files.items():
                p=root/name; p.parent.mkdir(parents=True,exist_ok=True)
                p.write_text(text,encoding='utf-8')
            return check_sheets(root)[0]
    def test_valid_cross_file_links(self):
        self.assertFalse(self.errors({'a.txt':'E/apple:苹果','b.txt':'C/苹果:apple','all.txt':'R/:a.txt\nR/:b.txt'}))
    def test_missing_target(self):
        self.assertTrue(any('target missing' in x for x in self.errors({'a.txt':'E/apple:苹果'})))
    def test_missing_reverse(self):
        self.assertTrue(any('reverse link missing' in x for x in self.errors({'a.txt':'E/a:甲\nE/b:甲\nC/甲:a'})))
    def test_reference_cycle(self):
        self.assertTrue(any('cycle' in x for x in self.errors({'a.txt':'R/:b.txt','b.txt':'R/:a.txt'})))
    def test_missing_file(self):
        self.assertTrue(any('file missing' in x for x in self.errors({'a.txt':'R/:gone.txt'})))
    def test_conflict(self):
        self.assertTrue(any('conflict' in x for x in self.errors({'a.txt':'E/a:甲\nE/a:乙'})))
    def test_empty_meaning(self):
        self.assertTrue(any('empty' in x for x in self.errors({'a.txt':'E/a:甲,'})))
    def test_same_language_link(self):
        self.assertTrue(any('E to C' in x for x in self.errors({'a.txt':'E/a:b\nE/b:a'})))
    def test_repeated_meaning(self):
        self.assertTrue(any('repeated' in x for x in self.errors({'a.txt':'E/a:甲,甲\nC/甲:a'})))
    def test_entry_point_missing_dependency(self):
        self.assertTrue(any('loading leaves' in x for x in self.errors({'a.txt':'E/a:甲','b.txt':'C/甲:a','all.txt':'R/:a.txt'})))

if __name__ == '__main__': unittest.main()
