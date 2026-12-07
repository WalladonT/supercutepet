"""Integration tests in an isolated .qa directory; canonical game data is never changed."""
import copy
import importlib.util
import json
from pathlib import Path
import shutil
import tempfile
import threading
import unittest
import urllib.error
import urllib.request

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('balance_server',ROOT/'tools/balance-editor/server.py')
server=importlib.util.module_from_spec(spec)
spec.loader.exec_module(server)
server.GODOT=r'E:\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe'

class EditorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        (ROOT/'.qa').mkdir(exist_ok=True)
        cls.temp=tempfile.TemporaryDirectory(dir=ROOT/'.qa')
        server.DATA=Path(cls.temp.name)
        cls.baseline={n:json.loads((ROOT/'data'/f'{n}.json').read_text(encoding='utf-8')) for n in server.NAMES}
        shutil.copytree(ROOT/'data/schemas',server.DATA/'schemas')
        cls.http=server.ThreadingHTTPServer(('127.0.0.1',0),server.Handler)
        cls.url='http://127.0.0.1:'+str(cls.http.server_address[1])
        cls.thread=threading.Thread(target=cls.http.serve_forever,daemon=True); cls.thread.start()
    @classmethod
    def tearDownClass(cls):
        cls.http.shutdown(); cls.http.server_close(); cls.thread.join(); cls.temp.cleanup()
    def setUp(self):
        for name,value in self.baseline.items(): server.atomic_json(server.DATA/f'{name}.json',value)
        (server.DATA/'.write-lock').unlink(missing_ok=True)
    def request(self,path,body=None,token=True,origin=None):
        headers={}
        if body is not None:
            headers={'Content-Type':'application/json'}
            if token: headers['X-Editor-Token']=server.TOKEN
        if origin: headers['Origin']=origin
        req=urllib.request.Request(self.url+path,data=None if body is None else json.dumps(body).encode(),headers=headers)
        try:
            with urllib.request.urlopen(req,timeout=40) as r: return r.status,json.load(r)
        except urllib.error.HTTPError as e: return e.code,json.load(e)
    def test_save_refresh_restore(self):
        _,loaded=self.request('/api/data')
        draft=copy.deepcopy(loaded['bundle']); draft['pets']['items'][0]['atk']=17
        code,saved=self.request('/api/save',{'bundle':draft,'revision':loaded['revision']})
        self.assertEqual(code,200); self.assertTrue(saved['saved'])
        _,fresh=self.request('/api/data'); self.assertEqual(fresh['bundle']['pets']['items'][0]['atk'],17)
        code,restored=self.request('/api/restore',{'revision':fresh['revision']})
        self.assertTrue(restored['saved']); self.assertEqual(server.read_bundle(),self.baseline)
    def test_invalid_does_not_write(self):
        draft=copy.deepcopy(self.baseline); draft['pets']['items'][0]['hp']=-1
        _,result=self.request('/api/save',{'bundle':draft,'revision':server.revision(self.baseline)})
        self.assertTrue(result['errors']); self.assertEqual(server.read_bundle(),self.baseline)
    def test_stale_revision(self):
        code,_=self.request('/api/save',{'bundle':self.baseline,'revision':'stale'})
        self.assertEqual(code,409)
    def test_runtime_star_previews(self):
        code, result = self.request('/api/preview', {'bundle':self.baseline,'ability_id':'hamster_ability'})
        self.assertEqual(code,200)
        self.assertEqual(result['errors'],[])
        self.assertEqual([r['parameters'][0]['attack'] for r in result['previews']['innate']] ,[1,2,3,5,10,100])
        self.assertEqual([r['parameters'][0]['attack'] for r in result['previews']['seal']] ,[1,1,1,1,1,1])
        self.assertIn('+3 ATK',result['previews']['innate'][2]['description'])
        draft=copy.deepcopy(self.baseline)
        draft['abilities']['items'][0]['effects'][0]['scaling']['attack']={'mode':'custom','values':{'1':1,'2':3,'3':5}}
        _, result = self.request('/api/preview', {'bundle':draft,'ability_id':'hamster_ability'})
        self.assertEqual([r['parameters'][0]['attack'] for r in result['previews']['innate']],[1,3,5,5,10,100])
    def test_relic_editor_roundtrip(self):
        _,state=self.request('/api/data')
        draft=copy.deepcopy(state['bundle'])
        draft['relics']['items'][0]['weight']=2
        draft['relic_rewards']['progression'][1]['tier_weights']={'1':50,'2':50,'3':0}
        code,result=self.request('/api/save',{'bundle':draft,'revision':state['revision']})
        self.assertEqual(code,200); self.assertTrue(result['saved'])
        self.assertEqual(server.read_bundle()['relics'],draft['relics'])
        _,preview=self.request('/api/preview',{'bundle':draft,'ability_id':'relic_war_banner'})
        self.assertEqual([r['parameters'][0]['attack'] for r in preview['previews']['relic']] ,[1,1,1,1,1,1])
    def test_invalid_relic_reference_and_probability(self):
        draft=copy.deepcopy(self.baseline)
        draft['relics']['items'][0]['abilities']=['missing_ability']
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
        draft=copy.deepcopy(self.baseline)
        draft['relic_rewards']['progression'][0]['tier_weights']['1']=99
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
        self.assertEqual(server.read_bundle(),self.baseline)
    def test_marketplace_configuration(self):
        draft=copy.deepcopy(self.baseline)
        self.assertNotIn('pets',draft['balance']['chaos']['spoils'])
        draft['balance']['marketplace']['default_listing_price']=7
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertFalse(result['errors'])
        draft['balance']['marketplace']['maximum_listing_price']=11
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
        draft=copy.deepcopy(self.baseline)
        draft['balance']['marketplace']['victory_milestones']=[6,6,30]
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
    def test_pet_class_configuration(self):
        draft=copy.deepcopy(self.baseline)
        draft['pets']['items'][0]['classes']=['mammal','flying']
        draft['balance']['pet_classes'][0]['bonuses'][0]['health']=3
        draft['abilities']['items'][0]['effects'][0]['target_class']='mammal'
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertFalse(result['errors'])
        draft['pets']['items'][0]['classes']=['unknown_class']
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
        draft=copy.deepcopy(self.baseline)
        draft['balance']['pet_classes'][0]['bonuses'].append(copy.deepcopy(draft['balance']['pet_classes'][0]['bonuses'][0]))
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
    def test_five_rarities(self):
        draft=copy.deepcopy(self.baseline)
        for rarity in ['Legendary','Mythical']:
            draft['pets']['items'][0]['rarity']=rarity
            _,result=self.request('/api/validate',{'bundle':draft})
            self.assertFalse(result['errors'])
        draft['pets']['items'][0]['rarity']='Unknown'
        _,result=self.request('/api/validate',{'bundle':draft})
        self.assertTrue(result['errors'])
    def test_token_and_origin(self):
        self.assertEqual(self.request('/api/save',{},token=False)[0],403)
        self.assertEqual(self.request('/api/save',{},origin='https://example.com')[0],403)
    def test_path_and_registry_guards(self):
        self.assertEqual(self.request('/assets/../project.godot')[0],403)
        self.assertEqual(self.request('/data/pets.json')[0],404)
        draft=copy.deepcopy(self.baseline); draft['effects']['items'][0]['id']='eval'
        self.assertEqual(self.request('/api/save',{'bundle':draft})[0],400)
    def test_corrupt_json_recovery(self):
        server.atomic_json(server.DATA/'.backups/last-valid.json',self.baseline)
        (server.DATA/'pets.json').write_text('{broken',encoding='utf-8')
        _,state=self.request('/api/data'); self.assertTrue(state['interrupted'])
        code,restored=self.request('/api/restore',{'revision':state['revision']})
        self.assertEqual(code,200); self.assertTrue(restored['saved']); self.assertEqual(server.read_bundle(),self.baseline)
    def test_interrupted_transaction(self):
        server.atomic_json(server.DATA/'.backups/last-valid.json',self.baseline)
        server.atomic_json(server.DATA/'.write-lock',{})
        self.assertEqual(self.request('/api/save',{'bundle':self.baseline,'revision':server.revision(self.baseline)})[0],400)
        _,result=self.request('/api/restore',{'revision':server.revision(self.baseline)})
        self.assertTrue(result['saved']); self.assertFalse((server.DATA/'.write-lock').exists())

if __name__=='__main__': unittest.main(verbosity=2)
