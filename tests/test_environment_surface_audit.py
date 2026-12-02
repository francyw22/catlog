"""A static inventory must not advertise name matching as runtime fidelity."""
from pathlib import Path
import importlib.util
import json
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('environment_surface_audit',ROOT/'scripts/audit_environment_surface.py')
module=importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class EnvironmentSurfaceAuditTests(unittest.TestCase):
    def test_comments_and_embedded_code_are_not_method_handlers(self):
        source='''-- methods.NotReal = function() end
local s=[[methods.AlsoNotReal = function() end]]
methods.Real = function() end
'''
        dump={'Classes':[{'Name':'Instance','Members':[
            {'MemberType':'Function','Name':'Real'},
            {'MemberType':'Function','Name':'Absent'}]}]}
        report=module.audit(source,dump)
        self.assertEqual(report['explicit_method_names'],['Real'])
        self.assertEqual(report['summary']['method_entries_with_name_match'],1)
        self.assertEqual(report['summary']['method_entries_without_name_match'],1)
        self.assertFalse(report['runtime_conformance_verified'])

    def test_duplicate_assignments_remain_visible(self):
        report=module.audit('methods.Foo=function()end\nmethods.Foo=function()end',{'Classes':[]})
        self.assertEqual(len(report['duplicate_method_assignments']['Foo']),2)

    def test_installed_inventory_matches_current_engine(self):
        source=(ROOT/'main.luau').read_text()
        dump=json.loads((ROOT/'core/io/apidump.json').read_text())
        report=module.audit(source,dump)
        installed=json.loads((ROOT/'docs/environment_surface_v2.json').read_text())
        self.assertEqual(installed,report)
        self.assertGreater(report['summary']['method_entries_without_name_match'],0)
        for fixed in ('GetAsync','GetTagged','GetInstanceAddedSignal','GetInstanceRemovedSignal'):
            self.assertNotIn(fixed,report['duplicate_method_assignments'])

if __name__=='__main__': unittest.main()
