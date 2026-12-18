import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import test from 'node:test';
const read=name=>readFileSync(new URL('../entry/src/main/ets/'+name,import.meta.url),'utf8');
const plain=s=>stripTypeScriptTypes(s.replace(/^import[\s\S]*?;\n/gm,'').replace(/\bexport /g,''));
function fixture({failFirst=false}={}) {
 const leases=new Function(plain(read('service/ProfileOperationLease.ets'))+';return {tryAcquireProfileLease,ownsProfileLease,releaseProfileLease,waitForPreviewReadLease};')();
 let current='old'; const calls=[];
 let resume; let entered;
 const paused=new Promise(resolve=>{entered=resolve});
 const releaseWait=new Promise(resolve=>{resume=resolve});
 const wait=check=>leases.waitForPreviewReadLease(check,async()=>{entered();await releaseWait},3);
 const client={request:async()=>{calls.push('query');if(failFirst&&calls.filter(x=>x==='query').length===1)throw Error('rpc_not_connected');return JSON.stringify({proxies:{}})}};
 const bindings={
  ClashClient:{getInstance:()=>client},ProfileRepository:class {async list(){calls.push('list:'+current);return {current,profiles:[{uid:current}]};}},
  ensureCoreProfile:async(_context,uid,_force,_rescue,token)=>{assert.ok(leases.ownsProfileLease(token));calls.push('load:'+uid);return client;},
  waitForPreviewReadLease:wait,releaseProfileLease:leases.releaseProfileLease,I18n:{t:k=>k},RpcMethod:{QueryProxyGroup:1,1:'QueryProxyGroup'},isProxyGroup:()=>false,
 };
 const VM=new Function(...Object.keys(bindings),plain(read('viewmodel/ProxyViewModel.ets'))+';return ProxyViewModel;')(...Object.values(bindings));
 return {vm:new VM(),leases,calls,paused,resume,change:()=>{current='new'}};
}
test('actual preview refresh waits for warmup lease and then loads latest committed profile',async()=>{
 const f=fixture();
 const initial=f.leases.tryAcquireProfileLease();
 const work=f.vm.refresh({});
 await f.paused;
 assert.deepEqual(f.calls,[]);
 assert.equal(f.vm.error,'');
 f.change();f.leases.releaseProfileLease(initial);f.resume();
 await work;
 assert.deepEqual(f.calls,['list:new','load:new','query']);
 assert.equal(f.vm.error,'');
 const next=f.leases.tryAcquireProfileLease();assert.ok(next);f.leases.releaseProfileLease(next);
});
test('leaving homepage invalidates waiting refresh before it touches repository or core',async()=>{
 const f=fixture();const initial=f.leases.tryAcquireProfileLease();
 const work=f.vm.refresh({});
 await f.paused;f.vm.cancelRefresh();f.leases.releaseProfileLease(initial);f.resume();
 await work;assert.deepEqual(f.calls,[]);assert.equal(f.vm.error,'');
 const next=f.leases.tryAcquireProfileLease();assert.ok(next);f.leases.releaseProfileLease(next);
});
test('temporary disconnected query retries one time outside held lease',async()=>{
 const f=fixture({failFirst:true});await f.vm.refresh({});
 assert.deepEqual(f.calls,['list:old','load:old','query','list:old','load:old','query']);
 assert.equal(f.vm.error,'');
});
test('lease wait bounded without stealing other operation and releases only its own token',async()=>{
 const f=fixture();const initial=f.leases.tryAcquireProfileLease();let pauses=0;
 const result=await f.leases.waitForPreviewReadLease(()=>true,async()=>{pauses++},3);
 assert.equal(result,0);assert.equal(pauses,2);assert.ok(f.leases.ownsProfileLease(initial));
 f.leases.releaseProfileLease(initial);
});
