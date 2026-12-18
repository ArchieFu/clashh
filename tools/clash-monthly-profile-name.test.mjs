// 按 ID 区分同名配置，实际账本展示与删除事务，不读设备数据。
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import test from 'node:test';
const read=name=>readFileSync(new URL('../entry/src/main/ets/'+name,import.meta.url),'utf8');
const strip=s=>stripTypeScriptTypes(s.replace(/^import[\s\S]*?;\n/gm,'').replace(/\bexport /g,''));
const {recordRetiredTrafficProfiles,monthlyTrafficDisplayRows,monthlyTrafficTotals}=new Function(strip(read('service/MonthlyTrafficRecorder.ets'))+';return {recordRetiredTrafficProfiles,monthlyTrafficDisplayRows,monthlyTrafficTotals};')();
const now=new Date(2026,11,18).getTime();
const counters=[{profileId:'old-uid',upload:100,download:200},{profileId:'new-uid',upload:5,download:10}];
test('same-name new configuration has separate usage from deleted original',()=>{
 const retired=recordRetiredTrafficProfiles(undefined,[{uid:'old-uid',name:'My Profile'}],now);
 const rows=monthlyTrafficDisplayRows(counters,[{uid:'new-uid',name:'My Profile'}],'Deleted profile',retired,' (Deleted)');
 assert.deepEqual(rows.map(r=>[r.name,r.upload+r.download]),[['My Profile',15],['My Profile (Deleted)',300]]);
 assert.deepEqual(monthlyTrafficTotals(counters),{up:105,down:210});
});
test('last name is saved by stable UID and month-scoped with clock rollback protection',()=>{
 let retired=recordRetiredTrafficProfiles(undefined,[{uid:'x',name:'Old'}],now);
 retired=recordRetiredTrafficProfiles(retired,[{uid:'x',name:'Renamed'},{uid:'y',name:'Renamed'}],now);
 assert.deepEqual(retired.map(r=>[r.uid,r.name]),[['x','Renamed'],['y','Renamed']]);
 assert.equal(recordRetiredTrafficProfiles(retired,[],new Date(2026,10,1).getTime()).length,2);
 const rollbackDelete=recordRetiredTrafficProfiles(retired,[{uid:'rollback',name:'Rollback'}],new Date(2026,10,1).getTime());
 assert.equal(recordRetiredTrafficProfiles(rollbackDelete,[],now).length,3);
 assert.equal(recordRetiredTrafficProfiles(retired,[],new Date(2027,0,1).getTime()).length,0);
});
test('legacy deleted usage never displays an internal ID; multiple unnamed rows are distinguished',()=>{
 const rows=monthlyTrafficDisplayRows(counters,[],'Deleted profile');
 assert.deepEqual(rows.map(r=>r.name),['Deleted profile 1','Deleted profile 2']);
 assert.ok(rows.every(r=>!r.name.includes(r.profileId)));
 assert.equal(monthlyTrafficDisplayRows([counters[0]],[],'Deleted profile')[0].name,'Deleted profile');
});
test('actual repository deletion persists latest name in same index commit rather than UI stale name',async()=>{
 const source=read('service/ProfileRepository.ets');
 const start=source.indexOf('  private async deleteInternal('),end=source.indexOf('  private async saveNewProfile(',start);
 const code=source.slice(start,end).trim().replace('private async deleteInternal(', 'async function deleteInternal(');
 const deleted=new Function('recordRetiredTrafficProfiles','fileIo','return '+stripTypeScriptTypes(code))(recordRetiredTrafficProfiles,{unlink:async()=>{}});
 let saved;
 const vm={listInternal:async()=>({current:'old-uid',profiles:[{uid:'old-uid',name:'Renamed'},{uid:'new-uid',name:'Renamed'}]}),
 saveIndex:async store=>saved=structuredClone(store),
 profilePath:uid=>uid+'.yaml',exists:async()=>true};
 await deleted.call(vm,{uid:'old-uid',name:'Stale'});
 assert.equal(saved.current,'new-uid');
 assert.equal(saved.profiles.length,1);
 assert.equal(saved.retiredTrafficProfiles[0].uid,'old-uid');
 assert.equal(saved.retiredTrafficProfiles[0].name,'Renamed');
});
test('successfully loaded empty profile repository is deleted, not unavailable',()=>{
 const card=read('components/ProfileMonthlyTrafficCard.ets');
 assert.match(card,/const unknownLabel: string = this.profilesLoaded\s*\? I18n.t\('profile_deleted_label'\)/);
 assert.doesNotMatch(card,/this.profilesLoaded && this.profiles.length > 0/);
});
