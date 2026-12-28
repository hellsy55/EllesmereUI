"""Regression fixtures for load paths, source removals and ZIP deltas."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from deletion_integrity import deletion_report, digest, verify_zip
from distribution_integrity import check_load_graph


class LoadGraphTests(unittest.TestCase):
    def check(self, toc, payload, kind='shared'):
        files = {'Core/Core.toc': toc, **payload}
        return check_load_graph(files, files.__getitem__, {'Core/Core.toc': kind})

    def test_removed_reference_and_clean_removal(self):
        self.assertEqual(self.check(b'Gone.lua', {}), ['Core/Core.toc: missing load path Core/Gone.lua'])
        self.assertEqual(self.check(b'# Gone.lua', {}), [])

    def test_report_load_reference_to_retained_source_removal(self):
        files = {'Core/Core.toc': b'Old.lua', 'Core/Old.lua': b''}
        watched = {'Core/Old.lua': set()}
        self.assertEqual(check_load_graph(files, files.__getitem__,
                                          {'Core/Core.toc': 'shared'}, watched), [])
        self.assertEqual(watched, {'Core/Old.lua': {'Core/Core.toc'}})

    def test_renames_and_windows_paths(self):
        payload = {'Core/Lib/New.lua': b''}
        self.assertEqual(self.check(b'Lib\\New.lua', payload), [])
        self.assertIn('Lib/Old.lua', self.check(b'Lib/Old.lua', payload)[0])
        self.assertIn('actual casing', self.check(b'lib/new.lua', payload)[0])

    def test_xml_chain_and_nonload_resources(self):
        files = {
            'Core/Sub/First.xml': b'<Ui><Include file="Second.xml"/></Ui>',
            'Core/Sub/Second.xml': b'<Ui><Frame virtual="true" inherits="Template"/>'
                                   b'<Script file="..\\Code.lua"/></Ui>',
            'Core/Code.lua': b'',
        }
        self.assertEqual(self.check(b'Sub/First.xml', files), [])
        del files['Core/Code.lua']
        self.assertIn('Core/Sub/Second.xml: missing load path Core/Code.lua',
                      self.check(b'Sub/First.xml', files))

    def test_implicit_bindings_and_embedded_toc(self):
        files = {
            'Core/Lib/Internal.toc': b'NeverLoaded.lua',
            'Core/Bindings.xml': b'<Bindings><Script file="Missing.lua"/></Bindings>',
        }
        self.assertIn('Core/Bindings.xml: missing load path Core/Missing.lua', self.check(b'', files))
        del files['Core/Bindings.xml']
        self.assertEqual(self.check(b'', files), [])

    def test_explicit_required_external_and_packaged_peer(self):
        toc = b'## RequiredDeps: External\nLoader.xml'
        payload = {'Core/Loader.xml': b'<Ui><Include file="Interface\\AddOns\\External\\Shared.xml"/></Ui>'}
        self.assertEqual(self.check(toc, payload), [])
        self.assertTrue(self.check(b'Loader.xml', payload))
        payload['External/Another.xml'] = b'<Ui/>'
        self.assertTrue(self.check(toc, payload))

    def test_inactive_client_entry_and_locale_union(self):
        self.assertEqual(self.check(b'Future.lua [AllowLoadGameType camelot]', {}, 'retail'), [])
        self.assertTrue(self.check(b'Translation.lua [AllowLoadTextLocale ptBR]', {}, 'retail'))
        self.assertEqual(self.check(b'Core.lua [AllowLoadGameType standard]', {}, 'camelot'), [])

    def test_distribution_missing_file_and_baseline_failure(self):
        baseline = self.check(b'Old.lua', {})
        fixed = self.check(b'New.lua', {'Core/New.lua': b''})
        regression = self.check(b'New.lua', {})
        self.assertEqual(fixed, [])
        self.assertNotEqual(baseline, regression)
        self.assertEqual(len(baseline), 1)
        self.assertEqual(len(regression), 1)


class DeletionTests(unittest.TestCase):
    def test_incoming_rename_retained_file_and_fork_loss(self):
        report = deletion_report({'old': 'blob', 'shared': 'same'},
                                 {'old': 'fork', 'shared': 'same', 'consumer': 'fork-only'},
                                 {'new': 'blob', 'shared': 'same'}, {'old': 'fork', 'new': 'blob'})
        self.assertEqual(report['source_removals'],
                         [{'path': 'old', 'identical_new_paths': ['new'], 'fork_changed': True}])
        self.assertEqual(report['retained_source_removals'], ['old'])
        self.assertEqual(report['candidate_only_removals'], ['shared'])
        self.assertEqual(report['removed_fork_only_paths'], ['consumer'])

    def test_rename_and_deletion_reconstruct_for_both_purposes(self):
        before = {'old.lua': digest(b'old'), 'Delete.lua': digest(b'gone')}
        after = {'new.lua': digest(b'new')}
        with tempfile.TemporaryDirectory() as temporary:
            archive = Path(temporary) / 'delta.zip'
            for target in ('new-features', '12.2-PTR-features'):
                for purpose in ('commit', 'installer'):
                    protection = {
                        'version': 1, 'hash_mode': 'sha256-raw-v1', 'target_branch': target,
                        'files': [
                            {'path': path, 'operation': 'delete' if path in before else 'add',
                             'base_sha256': before.get(path), 'final_sha256': after.get(path)}
                            for path in (*before, *after)
                        ],
                    }
                    key = 'deleted_files' if purpose == 'commit' else 'installer_deleted_files'
                    meta = {'repository': 'EllesmereUI', 'schema_version': 2,
                            key: list(before), 'file_protection': protection}
                    with zipfile.ZipFile(archive, 'w') as package:
                        package.writestr('new.lua', b'new')
                        package.comment = json.dumps(meta).encode()
                    verify_zip(archive, before, after, target, purpose)
                    with zipfile.ZipFile(archive, 'a') as package:
                        meta[key] = ['old.lua']
                        package.comment = json.dumps(meta).encode()
                    with self.assertRaisesRegex(ValueError, f'Incorrect {key}'):
                        verify_zip(archive, before, after, target, purpose)


if __name__ == '__main__':
    unittest.main()
