import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import test from 'node:test';
const read=f=>readFileSync(new URL('../entry/src/main/ets/'+f,import.meta.url),'utf8');
const leaseState={ token:0, next:1 };
const tryAcquireProfileLease=()=>leaseState.token ? 0 : (leaseState.token=leaseState.next++);
const ownsProfileLease=t=>t!==0&&leaseState.token===t;
const releaseProfileLease=t=>{if(ownsProfileLease(t))leaseState.token=0};
const leaseScope='const inspectConfigContentAsync=async v=>({valid:typeof v==="string"&&v.length>0&&v!=="bad"});const tryAcquireProfileLease=lease.tryAcquireProfileLease;const ownsProfileLease=lease.ownsProfileLease;const releaseProfileLease=lease.releaseProfileLease;';
const lease={tryAcquireProfileLease,ownsProfileLease,releaseProfileLease};
const policy=stripTypeScriptTypes(read('service/SubscriptionPolicy.ets').replace(/export /g,''));
const {parseSubscriptionQuota,ProfileOperationQueue,shouldCheckSubscription}=new Function(policy+';return {parseSubscriptionQuota,ProfileOperationQueue,shouldCheckSubscription}')();
test('provider counters are bounded, case insensitive and not local traffic',()=>{
 assert.deepEqual(parseSubscriptionQuota({'Subscription-Userinfo':'upload=10; download=20; total=100; expire=200'}),{upload:10,download:20,total:100,expire:200});
 assert.equal(parseSubscriptionQuota({'subscription-userinfo':'total=100'}),undefined);
 assert.equal(parseSubscriptionQuota({'subscription-userinfo':'upload=-1;download=0;total=1'}),undefined);
 assert.equal(parseSubscriptionQuota({'subscription-userinfo':'upload=0;upload=1;download=0;total=1'}),undefined);
});
test('24 hour opt-in policy handles clock rollback',()=>{
 assert.equal(shouldCheckSubscription(undefined,1),true);
 assert.equal(shouldCheckSubscription(10,11),false);
 assert.equal(shouldCheckSubscription(100,1),true);
});
test('FIFO mutations survive a failure',async()=>{
 const q=new ProfileOperationQueue();const seen=[];
 await Promise.allSettled([q.run(async()=>{seen.push(1);throw Error()}),q.run(async()=>seen.push(2))]);
 assert.deepEqual(seen,[1,2]);
});
function fixture(loadFails=false,indexFails=false){
 const source=read('service/ProfileRepository.ets').replace(/^import[\s\S]*?;\n/gm,'').replace(/export /g,'');
 let body='old',loads=0,saves=0;const files=new Map();
 const Repository=new Function('lease','ProfileOperationQueue','I18n','ProfileType','fileIo','ensureCoreProfile','isProfileRestoreInProgress','inspectSubscriptionUrl',
 leaseScope+stripTypeScriptTypes(source)+';return ProfileRepository;')(
 lease,ProfileOperationQueue,{t:k=>k},{Remote:'remote',Local:'local'},{readText:async p=>p.endsWith('.yaml')?body:files.get(p),unlink:async p=>files.delete(p)},
 async()=>{loads++;if(loadFails&&loads===1)throw Error('bad load')},()=>false,url=>({valid:/^https:\/\//i.test(url),secure:/^https:\/\//i.test(url)}));
 const repository=new Repository({filesDir:'/fixture'});repository.newUid=()=> 'transaction-p';repository.exists=async p=>files.has(p);
 let profile={uid:'p',type:'remote',url:'https://example.invalid',name:'P',updated:1};
 repository.listInternal=async()=>({profiles:[{...profile}],current:'p'});
 repository.ensureSubscriptionUrl=()=>{};
 repository.download=async()=> 'new';
 repository.writeProfileContent=async(_,v)=>{body=v};
 repository.readTextIfExists=async p=>p.endsWith('.yaml')?body:files.get(p);
 repository.writeText=async(p,v)=>files.set(p,v);repository.removeQuietly=async p=>files.delete(p);
 repository.saveIndex=async store=>{saves++;if(indexFails&&saves===1)throw Error('disk');profile=store.profiles[0]};
 return {repository,get:()=>({body,loads,profile})};
}
test('current config runtime load failure restores last-good bytes and metadata',async()=>{
 const f=fixture(true);await assert.rejects(f.repository.update({uid:'p'}),/failed_retained/);
 assert.equal(f.get().body,'old'); assert.equal(f.get().loads,2);assert.equal(f.get().profile.updated,1);
 assert.equal(f.get().profile.lastCheckResult,'failed-retained');
});
test('index failure restores bytes and reloads old current config',async()=>{
 const f=fixture(false,true);await assert.rejects(f.repository.update({uid:'p'}));
 assert.equal(f.get().body,'old'); assert.equal(f.get().loads,2);
});
test('success commits timestamp only after runtime load',async()=>{
 const f=fixture();const p=await f.repository.update({uid:'p'});
 assert.equal(f.get().body,'new');assert.ok(p.updated>1);assert.equal(p.lastCheckResult,'updated');
});
test('queued automatic request rechecks disabled opt-in rather than a stale profile',async()=>{
 const f=fixture(); const original=await f.repository.update({uid:'p',autoUpdate:true},false,true);
 assert.equal(original.updated,1);assert.equal(f.get().body,'old');assert.equal(f.get().loads,0);
});
test('unchanged check updates check time without falsifying successful-update timestamp',async()=>{
 const f=fixture();f.repository.download=async()=> 'old';
 const p=await f.repository.update({uid:'p'});
 assert.equal(p.updated,1);assert.equal(p.lastCheckResult,'unchanged');assert.ok(p.lastCheckAt>0);
 assert.equal(f.get().loads,0);
});
test('malformed journal or damaged primary cannot block recovery or authorize deletion',async()=>{
 const source=read('service/ProfileRepository.ets');
 const begin=source.indexOf('    // 恢复日志损坏');
 const end=source.indexOf('    const fileNames',begin);
 for (const [journal,index] of [['{truncated','{"profiles":[]}'],['["staged"]','{broken'],['[123]','{"profiles":[]}']]) {
   const removed=[];const renamed=[];
   const run=new Function('fileIo','inspectIndexContent','MAX_INDEX_FILE_SIZE',
     'return '+stripTypeScriptTypes('async function checkJournal(indexText: string) {'+source.slice(begin,end)+'}'))(
       {rename:async(...args)=>renamed.push(args)},text=>{try{return {valid:Array.isArray(JSON.parse(text).profiles)}}catch{return {valid:false}}},1048576);
   await run.call({profilesDir:'/profiles',exists:async()=>true,readTextIfExists:async()=>journal,
     removeQuietly:async p=>removed.push(p),profilePath:uid=>'/profiles/'+uid+'.yaml'},index);
   assert.deepEqual(removed,[]);
 }
});

// Exercise the production file writer rather than a successful write stub.
function fileFixture(fault={}) {
 const source=read('service/ProfileRepository.ets').replace(/^import[\s\S]*?;\n/gm,'').replace(/export /g,'');
 const files=new Map([['/fixture/profiles/p.yaml','old']]);
 let profile={uid:'p',type:'remote',url:'HTTPS://example.invalid',name:'P',updated:1};
 let loads=0, saves=0, restoreWrite=0;
 const target='/fixture/profiles/p.yaml';
 const io={
   readText:async p=>{if(!files.has(p))throw Error('missing');return files.get(p)},
   copyFile:async(a,b)=>{if(fault.copyRestore&&b===target)throw Error('restore copy failed');if(!files.has(a))throw Error('missing'); files.set(b,files.get(a))},
   unlink:async p=>{if(fault.unlink || fault.cleanup&&p.endsWith('.last-good'))throw Error('unlink failed');files.delete(p)},
   rename:async(a,b)=>{
     if(b===target&&files.has(b))throw Object.assign(Error('no overwrite'),{code:13900015});
     if(b===target&&(fault.renameAll||fault.renameFirst&&files.get(a)==='new'))throw Error('rename failed');
     if(!files.has(a))throw Error('missing temp');
     files.set(b,files.get(a));files.delete(a);
   }
 };
 const Repo=new Function('lease','ProfileOperationQueue','I18n','ProfileType','fileIo','ensureCoreProfile','isProfileRestoreInProgress','inspectSubscriptionUrl','shouldCheckSubscription',
 leaseScope+stripTypeScriptTypes(source)+';return ProfileRepository;')(
 lease,ProfileOperationQueue,{t:k=>k},{Remote:'remote',Local:'local'},io,
 async()=>{loads++;if(fault.load&&loads===1)throw Error('bad runtime')},()=>false,
 url=>({valid:/^https:\/\//i.test(url),secure:/^https:\/\//i.test(url)}),shouldCheckSubscription);
 const repository=new Repo({filesDir:'/fixture'});repository.newUid=()=> 'transaction-p';
 repository.listInternal=async()=>({profiles:[{...profile}],current:'p'});
 repository.ensureSubscriptionUrl=()=>{};
 repository.download=async()=> 'new';
 repository.exists=async p=>files.has(p);
 repository.readTextIfExists=async p=>files.get(p);
 repository.writeText=async(p,v)=>{if(p===target+'.tmp'&&v==='old'){restoreWrite++;if(fault.restoreWrite)throw Error('restore write failed')}files.set(p,v)};
 repository.removeQuietly=async p=>files.delete(p);
 repository.saveIndex=async store=>{saves++;if(fault.partialIndex){if(saves===1)profile=store.profiles[0];throw Error('post-rename error')}if(fault.index&&saves===1)throw Error('index failed');profile=store.profiles[0]};
 return {repository,files,get:()=>({profile,loads,restoreWrite})};
}
test('rollback writer never overwrites last-good or backup with rejected new bytes',async()=>{
 const f=fileFixture({load:true,restoreWrite:true});
 await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
 assert.equal(f.files.get('/fixture/profiles/p.yaml.bak'),'old');
 assert.equal(f.get().profile.lastCheckResult,'rollback-failed');
});
test('initial destructive rename failure is recovered even when writer never returned success',async()=>{
 const f=fileFixture({renameFirst:true,copyRestore:true});
 await assert.rejects(f.repository.update({uid:'p'}),/failed_retained/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
 assert.equal(f.get().restoreWrite,1);
 assert.equal(f.get().profile.lastCheckResult,'failed-retained');
});
test('combined rename and restore-copy failure never claims original retained',async()=>{
 const f=fileFixture({renameAll:true,copyRestore:true});
 await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
 assert.equal(f.files.has('/fixture/profiles/p.yaml'),false);
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
 assert.equal(f.get().profile.lastCheckResult,'rollback-failed');
});
test('unlink failure keeps verified original without false successful update',async()=>{
 const f=fileFixture({unlink:true});
 await assert.rejects(f.repository.update({uid:'p'}),/failed_retained/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
});
test('mixed-case HTTPS automatic update uses same inspected security policy',async()=>{
 const f=fileFixture();const list=f.repository.listInternal;
 f.repository.listInternal=async()=>{const s=await list();s.profiles[0].autoUpdate=true;return s};
 const p=await f.repository.update({uid:'p'},false,true);
 assert.equal(p.lastCheckResult,'updated');
});
test('HTTP automatic enable gives HTTPS-specific reason, not local-file error',async()=>{
 const f=fileFixture();const list=f.repository.listInternal;
 f.repository.listInternal=async()=>{const s=await list();s.profiles[0].url='http://example.invalid';return s};
 await assert.rejects(f.repository.setAutomatic('p',true),/subscription_https_required/);
});

test('retry never overwrites rescue snapshot after unconfirmed rollback',async()=>{
 const f=fileFixture({load:true,restoreWrite:true});
 await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
 const target='/fixture/profiles/p.yaml';
 assert.equal(f.files.get(target),'new');
 assert.equal(f.files.get(target+'.last-good'),'old');
 let downloads=0;
 f.repository.download=async()=>{downloads++;return 'third'};
 await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
 assert.equal(downloads,0);
 assert.equal(f.files.get(target),'new');
 assert.equal(f.files.get(target+'.last-good'),'old');
 assert.equal(f.get().profile.lastCheckResult,'rollback-failed');
});
test('leftover rescue snapshot refuses update even if status was lost or target is missing',async()=>{
 for(const missing of [false,true]) {
   const f=fileFixture();const target='/fixture/profiles/p.yaml';
   f.files.set(target+'.last-good','rescue');
   if(missing)f.files.delete(target);
   let downloads=0;
   f.repository.download=async()=>{downloads++;return 'third'};
   await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
   assert.equal(downloads,0);assert.equal(f.files.get(target+'.last-good'),'rescue');
 }
});

// Invoke the actual recovery transaction with controllable file/runtime boundaries.
function rescueFixture(fault={}) {
 const source=read('service/ProfileRepository.ets').replace(/^import[\s\S]*?;\n/gm,'').replace(/export /g,'');
 let gate=false,active=false,desired=false,connecting=false,loads=[],saved=0,intentWrites=0;
 const target='/fixture/profiles/p.yaml';
 const files=new Map([[target,'new'],[target+'.last-good','old'],['/fixture/profiles/q.yaml','other']]);
 const profile={uid:'p',type:'remote',url:'https://example.invalid',name:'P',updated:1};
 const store={profiles:[profile,{uid:'q',type:'local',name:'Q'}],current:fault.noncurrent?'q':'p'};
 const io={
  readText:async p=>{if(!files.has(p))throw Error('missing');return files.get(p)},
  unlink:async p=>{if(fault.unlink)throw Error('unlink');files.delete(p)}
 };
 const runtime=async(_,uid)=>{loads.push(uid);if(fault.runtime)throw Error('load')};
 const Vpn={isConnecting:()=>connecting,waitForProfileRestoreIdle:async()=>{}};
 const Session=class {
  async read(){return {desired}}
  async write(value){intentWrites++;if(fault.intentWrite)throw Error('persist failed');if(!fault.intentReadback)desired=value.desired}
 };
 const Repo=new Function('lease','ProfileOperationQueue','I18n','ProfileType','fileIo','ensureCoreProfile',
 'isProfileRestoreInProgress','beginProfileRestore','endProfileRestore','VpnControlService','VpnSessionStore',
 'isOwnVpnActive','awaitWarmUp','resetWarmUp','inspectSubscriptionUrl',
 leaseScope+stripTypeScriptTypes(source)+';return ProfileRepository;')(
 lease,ProfileOperationQueue,{t:k=>k},{Remote:'remote',Local:'local'},io,runtime,()=>gate,
 ()=>{if(gate)return false;gate=true;return true},()=>{gate=false},Vpn,Session,
 async()=>active,async()=>{},()=>{},()=>({valid:true,secure:true}));
 const repository=new Repo({filesDir:'/fixture'});repository.newUid=()=> 'transaction-p';
 repository.listInternal=async()=>store;
 repository.exists=async p=>files.has(p);
 repository.readTextIfExists=async p=>files.get(p);
 repository.writeProfileContent=async(_,v,restoring)=>{assert.equal(restoring,true);if(fault.write)throw Error('write');files.set(target,v)};
 repository.saveIndex=async()=>{saved++;if(fault.index)throw Error('index')};
 return {repository,files,store,setState:(a,d,c=false)=>{active=a;desired=d;connecting=c},
 setGate:v=>{gate=v},state:()=>({gate,loads,saved,desired,intentWrites})};
}
test('explicit rescue verifies runtime and index, clears snapshot, then allows updates',async()=>{
 const f=rescueFixture();
 await f.repository.recoverLastGood('p');
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
 assert.equal(f.files.has('/fixture/profiles/p.yaml.last-good'),false);
 assert.deepEqual(f.state().loads,['p']);
 assert.equal(f.state().saved,1);assert.equal(f.state().gate,false);
 f.repository.ensureSubscriptionUrl=()=>{};
 f.repository.download=async()=> 'old'; f.repository.downloadedQuota=undefined;
 // Recovery leaves the existing update entry point unblocked (unchanged data).
 f.repository.writeText=async()=>{};f.repository.removeQuietly=async()=>{};
 const result=await f.repository.update({uid:'p'});
 assert.equal(result.lastCheckResult,'unchanged');
});
test('rescue failure at write, runtime, index or snapshot removal keeps rescue for retry',async()=>{
 for(const fault of [{write:true},{runtime:true},{index:true},{unlink:true}]) {
  const f=rescueFixture(fault);
  await assert.rejects(f.repository.recoverLastGood('p'),/rescue_failed/);
  assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
  assert.equal(f.state().gate,false);
 }
});
test('rescue rejects connected, unknown or connecting without touching files',async()=>{
 for(const s of [[true,false],[null,false],[false,false,true]]) {
  const f=rescueFixture();f.setState(...s);
  await assert.rejects(f.repository.recoverLastGood('p'),/requires_offline/);
  assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
  assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
  assert.deepEqual(f.state().loads,[]);
 }
});
test('rescue of noncurrent profile reloads original current preview without changing index',async()=>{
 const f=rescueFixture({noncurrent:true});
 await f.repository.recoverLastGood('p');
 assert.deepEqual(f.state().loads,['p','q']);
 assert.equal(f.store.current,'q');
});
test('rescue state comes from disk and guarded delete cannot orphan it',async()=>{
 const f=rescueFixture();
 const presentation=await f.repository.listForPresentation();
 assert.deepEqual(presentation.rescueUids,['p']);
 await assert.rejects(f.repository.delete({uid:'p'}),/rescue_required/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
});
test('missing or malformed rescue is never treated as successful recovery',async()=>{
 for(const text of [undefined,'bad']) {
  const f=rescueFixture();if(text===undefined)f.files.delete('/fixture/profiles/p.yaml.last-good');else f.files.set('/fixture/profiles/p.yaml.last-good',text);
  await assert.rejects(f.repository.recoverLastGood('p'),/rescue_missing/);
  assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
 }
});
test('replace cannot drop a profile that still owns a rescue snapshot',async()=>{
 const f=rescueFixture();f.setGate(true);
 await assert.rejects(f.repository.restoreFromBackup({current:'i',entries:[{profile:{uid:'i'},content:'x'}]},true),/rescue_required/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
});

test('confirmed offline rescue clears persisted dropped-VPN intent before mutation',async()=>{
 const f=rescueFixture();f.setState(false,true);
 const original=f.repository.writeProfileContent;
 f.repository.writeProfileContent=async(...args)=>{
  assert.equal(f.state().desired,false);
  assert.equal(f.state().intentWrites,1);
  return original(...args);
 };
 await f.repository.recoverLastGood('p');
 assert.equal(f.state().desired,false);assert.equal(f.state().intentWrites,1);
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
 assert.equal(f.files.has('/fixture/profiles/p.yaml.last-good'),false);
});
test('rescue does not mutate profile when clearing reconnect intent fails or is not confirmed',async()=>{
 for(const fault of [{intentWrite:true},{intentReadback:true}]) {
  const f=rescueFixture(fault);f.setState(false,true);
  await assert.rejects(f.repository.recoverLastGood('p'),/rescue_failed/);
  assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
  assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
  assert.equal(f.state().gate,false);
  assert.deepEqual(f.state().loads,[]);
 }
});
test('repository selection refuses a rescue-bearing target',async()=>{
 const f=rescueFixture();
 await assert.rejects(f.repository.setCurrent('p'),/rescue_required/);
 assert.equal(f.store.current,'p');
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
});

test('occupied connection lease rejects actual update before network or writes',async()=>{
 const f=fileFixture();let downloads=0;
 f.repository.download=async()=>{downloads++;return 'new'};
 const token=tryAcquireProfileLease();
 try {
  await assert.rejects(f.repository.update({uid:'p'}),/subscription_operation_busy/);
  assert.equal(downloads,0);
  assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
  assert.equal(ownsProfileLease(token),true);
 } finally { releaseProfileLease(token); }
 await f.repository.update({uid:'p'});
 assert.equal(downloads,1);assert.equal(leaseState.token,0);
});
test('actual update retains lease while download waits and releases after runtime failure',async()=>{
 const f=fileFixture({load:true});let resolve;const pending=new Promise(r=>resolve=r);
 f.repository.download=()=>pending;
 const op=f.repository.update({uid:'p'});
 await new Promise(r=>setImmediate(r));
 assert.equal(tryAcquireProfileLease(),0);
 resolve('new');await assert.rejects(op,/failed_retained/);
 const token=tryAcquireProfileLease();assert.notEqual(token,0);releaseProfileLease(token);
});
test('committed update cleanup failure is not rescue and cleanup cannot overwrite new bytes',async()=>{
 const f=fileFixture({cleanup:true});const path='/fixture/profiles/p.yaml.last-good';
 const result=await f.repository.update({uid:'p'});
 assert.equal(result.lastCheckResult,'updated');
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
 assert.equal(f.files.get(path),'old');
 const view=await f.repository.listForPresentation();
 assert.deepEqual(view.rescueUids,[]);assert.deepEqual(view.cleanupUids,['p']);
 await assert.rejects(f.repository.cleanupLastGood('p'),/cleanup_failed/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
 assert.equal(f.files.get(path),'old');
 // Simulate retry with restored filesystem; real cleanup only deletes the obsolete snapshot.
 const clean=Object.getPrototypeOf(f.repository).clearCommittedSnapshot;
 // Existing production fileIo stub is faulted, so use a second fixture carrying same transaction data.
 const g=fileFixture();
 for(const [key,value]of f.files)g.files.set(key,value);
 g.repository.listInternal=async()=>({profiles:[result],current:'p'});
 await g.repository.cleanupLastGood('p');
 assert.equal(g.files.has(path),false);
 assert.equal(g.files.get('/fixture/profiles/p.yaml'),'new');
});
test('missing or mismatched commit marker remains rescue, never cleanup-only',async()=>{
 for(const marker of [undefined,'another-transaction']) {
  const f=fileFixture({cleanup:true});
  const p=await f.repository.update({uid:'p'});
  const key='/fixture/profiles/p.yaml.last-good.commit';
  marker===undefined?f.files.delete(key):f.files.set(key,marker);
  const v=await f.repository.listForPresentation();
  assert.deepEqual(v.rescueUids,['p']);assert.deepEqual(v.cleanupUids,[]);
  await assert.rejects(f.repository.cleanupLastGood('p'),/cleanup_failed/);
  assert.equal(f.files.get('/fixture/profiles/p.yaml'),'new');
 }
});
test('caller-owned selection lease is accepted but never released by repository',async()=>{
 const f=fileFixture();f.repository.setCurrentInternal=async uid=>uid;
 const token=tryAcquireProfileLease();
 try {
  await f.repository.setCurrent('p',token);
  assert.equal(ownsProfileLease(token),true);
  await assert.rejects(f.repository.setCurrent('p',token+1),/operation_busy/);
 } finally {releaseProfileLease(token)}
});

test('committed marker never authorizes cleanup if primary bytes are missing, malformed or changed',async()=>{
 for(const actual of [undefined,'bad','other']) {
  const f=fileFixture({cleanup:true});await f.repository.update({uid:'p'});
  const path='/fixture/profiles/p.yaml';
  actual===undefined?f.files.delete(path):f.files.set(path,actual);
  const view=await f.repository.listForPresentation();
  assert.deepEqual(view.cleanupUids,[]);assert.deepEqual(view.rescueUids,['p']);
  await assert.rejects(f.repository.cleanupLastGood('p'),/cleanup_failed/);
  assert.equal(f.files.get(path+'.last-good'),'old');
 }
});

test('index commit that throws after persistence cannot misclassify rolled-back bytes as obsolete cleanup',async()=>{
 const f=fileFixture({partialIndex:true});
 await assert.rejects(f.repository.update({uid:'p'}),/rollback_failed/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml'),'old');
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
 assert.ok(f.get().profile.updateCommitId);
 const v=await f.repository.listForPresentation();
 assert.deepEqual(v.rescueUids,['p']);assert.deepEqual(v.cleanupUids,[]);
 await assert.rejects(f.repository.cleanupLastGood('p'),/cleanup_failed/);
 assert.equal(f.files.get('/fixture/profiles/p.yaml.last-good'),'old');
});
