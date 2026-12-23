import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
const read = name => readFileSync(new URL('../entry/src/main/ets/' + name, import.meta.url), 'utf8');
const strip = source => stripTypeScriptTypes(source.replace(/^import[\s\S]*?;\n/gm, '').replace(/^@Concurrent\s*$/gm, '').replace(/\bexport /g, ''));
const profileType = {Remote:'remote'};
const { inspectSubscriptionUrl } = new Function('I18n', strip(read('service/ProfileInput.ets')) + ';return {inspectSubscriptionUrl};')({t:k=>k});
const {canAutomaticallyCheck,subscriptionRowKey} = new Function('ProfileType','inspectSubscriptionUrl',
 strip(read('service/SubscriptionPresentation.ets')) + ';return {canAutomaticallyCheck,subscriptionRowKey};')(profileType,inspectSubscriptionUrl);
const page = read('pages/ConfigurationPage.ets');
function method(begin,end,args=[],values=[]) {
 const body=page.slice(page.indexOf(begin),page.indexOf(end,page.indexOf(begin))).trim();
 return new Function(...args,'return '+stripTypeScriptTypes(body.replace(/^async (\w+)\(/,'async function $1(').replace(/^(\w+)\(/,'function $1(')))(...values);
}
const toggle = method('  async toggleAutomatic(', '  subscriptionText(', ['canAutomaticallyCheck','I18n'],[canAutomaticallyCheck,{t:k=>k}]);
test('render identity changes independently for auto, checks and quota without changing update timestamp',()=>{
 const p={uid:'u',name:'N',type:'remote',url:'https://example.invalid',updated:7};
 for(const patch of [{autoUpdate:true},{lastCheckAt:1},{lastCheckResult:'failed-retained'},{extra:{upload:0,download:0,total:0,expire:0}},{extra:{upload:1,download:2,total:100,expire:300}}]) {
  assert.notEqual(subscriptionRowKey(p),subscriptionRowKey({...p,...patch}));
 }
 assert.match(page,/\(p: Profile\) => subscriptionRowKey\(p, this\.hasRescue\(p\.uid\), this\.hasCleanup\(p\.uid\)\)/);
});
test('normalized inspector accepts mixed-case HTTPS and rejects HTTP automatic entry',()=>{
 for(const url of ['HTTPS://Example.invalid','hTtPs://Example.invalid'])assert.equal(canAutomaticallyCheck({type:'remote',url}),true);
 for(const url of ['http://example.invalid','https://','not-a-url'])assert.equal(canAutomaticallyCheck({type:'remote',url}),false);
 assert.match(page,/\.enabled\(!this\.automaticChanging && this\.recoveringUid\.length === 0 && canAutomaticallyCheck\(p\)\)/);
});
test('two sequential taps from an old card enable then disable using current repository state',async()=>{
 let current={uid:'u',type:'remote',url:'https://example.invalid',autoUpdate:false}; const writes=[];
 const vm={recoveringUid:'',automaticChanging:false,getRepository:()=>({list:async()=>({profiles:[{...current}]}),setAutomatic:async(_,v)=>{writes.push(v);current.autoUpdate=v;}}),refresh:async()=>{},toast:assert.fail};
 const stale={...current}; await toggle.call(vm,stale);await toggle.call(vm,stale);
 assert.deepEqual(writes,[true,false]);assert.equal(vm.automaticChanging,false);
});
test('overlapping taps serialize at UI boundary and HTTP tap does not write',async()=>{
 let done; let writes=0;
 const vm={recoveringUid:'',automaticChanging:false,getRepository:()=>({list:async()=>new Promise(r=>{done=r;}),setAutomatic:async()=>{writes++;}}),refresh:async()=>{},toast:()=>{}};
 const p={uid:'u',type:'remote',url:'https://example.invalid'};
 const first=toggle.call(vm,p);await toggle.call(vm,p);done({profiles:[p]});await first;
 assert.equal(writes,1);await toggle.call(vm,{...p,url:'http://example.invalid'});assert.equal(writes,1);
});
test('failed manual update refreshes stored failure state before returning',async()=>{
 const update=method('  async updateProfile(', '  hasRescue(',['inspectSubscriptionUrl','I18n','ProfileType'],[inspectSubscriptionUrl,{t:k=>k},profileType]);
 let refreshed=0;const vm={cleaningUid:'',hasCleanup:()=>false,recoveringUid:'',hasRescue:()=>false,getRepository:()=>({update:async()=>{throw Error('failed-retained');}}),refresh:async()=>{refreshed++;},toast:()=>{}};
 await update.call(vm,{type:'remote',url:'https://example.invalid'});assert.equal(refreshed,1);
});
test('late refresh cannot overwrite newer subscription status',async()=>{
 const refresh=method('  async refresh(', '  // 当前选中的订阅', [], []);
 const releases=[];const repository={listForPresentation:()=>new Promise(r=>releases.push(r)),takeIndexWarning:()=>''};
 const vm={pageAlive:true,refreshEpoch:0,getRepository:()=>repository,toast:()=>{}};
 const first=refresh.call(vm);const second=refresh.call(vm);
 releases[1]({store:{profiles:[{lastCheckAt:20}],current:'new'},rescueUids:['new'],cleanupUids:[]});await second;
 releases[0]({store:{profiles:[{lastCheckAt:10}],current:'old'},rescueUids:[],cleanupUids:['old']});await first;
 assert.equal(vm.currentUid,'new');assert.equal(vm.profiles[0].lastCheckAt,20);assert.deepEqual(vm.rescueUids,['new']);
});
test('automatic success and failure each notify the active page and mixed-case HTTPS is checked',async()=>{
 const map=new Map();const AppStorage={get:k=>map.get(k),setOrCreate:(k,v)=>map.set(k,v)};
 let updates=0;
 const Repository=class {async list(){return {profiles:[{autoUpdate:true,type:'remote',url:'HTTPS://example.invalid'},{autoUpdate:true,type:'remote',url:'https://other.invalid'}]};} async update(){if(++updates===2)throw Error('network');}};
 const Scheduler=new Function('ProfileRepository','canAutomaticallyCheck','shouldCheckSubscription','isProfileRestoreInProgress','AppStorage',
 strip(read('service/SubscriptionAutoCheck.ets')).replace(/const subscriptionAutoCheck = new SubscriptionAutoCheck\(\);/,'')+';return SubscriptionAutoCheck;')(
 Repository,canAutomaticallyCheck,()=>true,()=>false,AppStorage);
 const scheduler=new Scheduler();await scheduler.check({},0);
 assert.equal(updates,2);assert.equal(map.get('ClashH.profileChangeEpoch'),2);
 assert.match(page,/@Watch\('onProfileChanged'\)/);
 assert.match(page,/if \(this.pageAlive && this.active && this.appForeground\) void this.refresh\(\)/);
});


test('rescue file existence changes card identity independently of status metadata',()=>{
 const p={uid:'u',name:'N',type:'remote',url:'https://example.invalid'};
 assert.notEqual(subscriptionRowKey(p,false),subscriptionRowKey(p,true));
 assert.match(page,/presentation.rescueUids/);
 assert.match(page,/subscription_rescue_action/);
 assert.match(page.slice(page.indexOf('  async useProfile('),page.indexOf('  private async activateProfile(')),/this.hasRescue\(uid\)/);
});
test('explicit recovery confirms once, does not auto-stop, and refreshes success from disk',async()=>{
 const restore=method('  async restoreProfile(', '  async toggleAutomatic(', ['I18n'],[{t:k=>k}]);
 let confirms=0,calls=0,refreshes=0;const toasts=[];
 const vm={recoveringUid:'',confirm:async()=>{confirms++;return true;},getRepository:()=>({recoverLastGood:async uid=>{assert.equal(uid,'u');calls++;}}),
  refresh:async()=>{refreshes++;},toast:x=>toasts.push(x)};
 await restore.call(vm,{uid:'u'});
 assert.equal(confirms,1);assert.equal(calls,1);assert.equal(refreshes,1);assert.equal(vm.recoveringUid,'');
 assert.deepEqual(toasts,['subscription_rescue_success']);
 const source=page.slice(page.indexOf('  async restoreProfile('),page.indexOf('  async toggleAutomatic('));
 assert.doesNotMatch(source,/VpnControlService\.(start|stop|toggle)/);
});
test('recovery failure retains visible rescue state and permits retry, cancellation does not recover',async()=>{
 const restore=method('  async restoreProfile(', '  async toggleAutomatic(', ['I18n'],[{t:k=>k}]);
 let calls=0,refreshes=0;const toasts=[];
 const vm={recoveringUid:'',rescueUids:['u'],confirm:async()=>true,getRepository:()=>({recoverLastGood:async()=>{calls++;throw Error('offline');}}),
  refresh:async()=>{refreshes++;},toast:x=>toasts.push(x)};
 await restore.call(vm,{uid:'u'});await restore.call(vm,{uid:'u'});
 assert.equal(calls,2);assert.equal(refreshes,2);assert.deepEqual(vm.rescueUids,['u']);assert.equal(vm.recoveringUid,'');
 assert.deepEqual(toasts,['subscription_rescue_action_failed','subscription_rescue_action_failed']);
 vm.confirm=async()=>false;await restore.call(vm,{uid:'u'});assert.equal(calls,2);assert.equal(refreshes,3);
});
test('overlapping restore taps do not race a second confirmation or recovery',async()=>{
 const restore=method('  async restoreProfile(', '  async toggleAutomatic(', ['I18n'],[{t:k=>k}]);
 let finish,calls=0;
 const vm={recoveringUid:'',confirm:()=>new Promise(r=>finish=r),getRepository:()=>({recoverLastGood:async()=>{calls++;}}),
  refresh:async()=>{},toast:()=>{}};
 const first=restore.call(vm,{uid:'u'});await restore.call(vm,{uid:'other'});assert.equal(vm.recoveringUid,'u');
 finish(true);await first;assert.equal(calls,1);assert.equal(vm.recoveringUid,'');
});

test('committed cleanup has distinct card identity and never offers rescue',()=>{
 const p={uid:'u',name:'N',type:'remote',url:'https://example.invalid'};
 assert.notEqual(subscriptionRowKey(p,false,false),subscriptionRowKey(p,false,true));
 assert.match(page,/presentation.cleanupUids/);
 const cleanup=page.slice(page.indexOf('          if (this.hasCleanup(p.uid))'),page.indexOf('    .alignItems(HorizontalAlign.Start).padding(12).width(',page.indexOf('          if (this.hasCleanup(p.uid))')));
 assert.ok(cleanup.includes('} else if (this.hasRescue(p.uid))'));
 assert.ok(cleanup.includes('this.cleanupProfile(p)') && cleanup.includes('this.restoreProfile(p)'));
});
test('cleanup action only calls cleanup repository path, refreshes success, failure and cancel',async()=>{
 const cleanup=method('  async cleanupProfile(', '  async restoreProfile(', ['I18n'],[{t:k=>k}]);
 let calls=0,refreshes=0;const toasts=[];
 const vm={cleaningUid:'',recoveringUid:'',confirm:async()=>true,getRepository:()=>({cleanupLastGood:async uid=>{assert.equal(uid,'u');calls++;}}),
 refresh:async()=>{refreshes++;},toast:x=>toasts.push(x)};
 await cleanup.call(vm,{uid:'u'});
 assert.equal(calls,1);assert.equal(refreshes,1);assert.equal(vm.cleaningUid,'');
 assert.deepEqual(toasts,['subscription_cleanup_success']);
 vm.getRepository=()=>({cleanupLastGood:async()=>{calls++;throw Error('unlink');}});
 await cleanup.call(vm,{uid:'u'});
 assert.equal(calls,2);assert.equal(refreshes,2);assert.equal(toasts.at(-1),'subscription_cleanup_action_failed');
 vm.confirm=async()=>false;await cleanup.call(vm,{uid:'u'});
 assert.equal(calls,2);assert.equal(refreshes,3);
 const code=page.slice(page.indexOf('  async cleanupProfile('),page.indexOf('  async restoreProfile('));
 assert.doesNotMatch(code,/recoverLastGood|ensureCoreProfile|VpnControlService/);
});
test('pending cleanup success is not reported as a rescue failure',async()=>{
 const update=method('  async updateProfile(', '  hasRescue(',['inspectSubscriptionUrl','I18n','ProfileType'],[inspectSubscriptionUrl,{t:k=>k},profileType]);
 let clean=false;const toasts=[];
 const vm={cleaningUid:'',recoveringUid:'',hasCleanup:()=>clean,hasRescue:()=>false,getRepository:()=>({update:async()=>{clean=true;}}),
 refresh:async()=>{},toast:x=>toasts.push(x)};
 await update.call(vm,{type:'remote',url:'https://example.invalid'});
 assert.deepEqual(toasts,['subscription_cleanup_pending']);
});
test('activation holds one lease across live read, runtime load, commit and rollback',async()=>{
 const begin=page.indexOf('  private async activateProfile('),end=page.indexOf('  /** 分享链接批量导入失败',begin);
 const code=page.slice(begin,end).trim().replace('private async activateProfile(', 'async function activateProfile(');
 const ops=[];let lease=false;let fail=false;
 const repo={listForPresentation:async()=>{assert.equal(lease,true);ops.push('list');return {store:{profiles:[{uid:'old'},{uid:'new'}],current:'old'},rescueUids:[],cleanupUids:[]};},
 setCurrent:async(uid,token)=>{assert.equal(lease,true);assert.equal(token,7);ops.push('commit:'+uid);if(fail&&uid==='new')throw Error('index');}};
 const activate=new Function('isProfileRestoreInProgress','tryAcquireProfileLease','releaseProfileLease','I18n','ensureCoreProfile','shouldRestoreCurrentProfile','refreshAllCards',
 'return '+stripTypeScriptTypes(code))(
 ()=>false,()=>{assert.equal(lease,false);lease=true;ops.push('lease');return 7;},
 token=>{assert.equal(token,7);assert.equal(lease,true);lease=false;ops.push('release');},
 {t:k=>k},async(ctx,uid,force,rescue,token)=>{assert.equal(lease,true);assert.equal(token,7);assert.equal(rescue,false);ops.push('load:'+uid);return {};},
 (previous,attempted)=>previous!==attempted&&previous!=='',
 async()=>{assert.equal(lease,false);ops.push('cards');});
 const vm={currentUid:'stale',getRepository:()=>repo,getUIContext:()=>({getHostContext:()=>({})}),toast:()=>{},showActivationFailure:()=>ops.push('failure'),refresh:async()=>{assert.equal(lease,false);ops.push('refresh');}};
 await activate.call(vm,'new','ok');
 assert.deepEqual(ops,['lease','list','load:new','commit:new','release','cards','refresh']);
 assert.equal(vm.currentUid,'new');
 ops.length=0;fail=true;await activate.call(vm,'new','ok');
 assert.deepEqual(ops,['lease','list','load:new','commit:new','commit:old','load:old','failure','release','cards','refresh']);
 assert.equal(vm.currentUid,'old');assert.equal(lease,false);
});

test('only the entry check defers to pending VPN recovery, including uncertain network state',async()=>{
 for(const [desired,active,defer] of [[true,false,true],[true,null,true],[true,true,false],[false,false,false]]) {
  let lists=0;
  const Scheduler=new Function('ProfileRepository','VpnSessionStore','isOwnVpnActive','isProfileRestoreInProgress',
    strip(read('service/SubscriptionAutoCheck.ets'))+';return SubscriptionAutoCheck;')(
      class {async list(){lists++;return {profiles:[]};}},
      class {async read(){return {desired}}},async()=>active,()=>false);
  const scheduler=new Scheduler();
  await scheduler.check({},0,true);
  assert.equal(lists,defer?0:1);
  await scheduler.check({},0);
  assert.equal(lists,defer?1:2);
 }
});
