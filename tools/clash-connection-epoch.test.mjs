import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
const read = path => readFileSync(new URL('../'+path, import.meta.url),'utf8');
const plain = source => stripTypeScriptTypes(source.replace(/^import[\s\S]*?;\n/gm,'').replace(/^export /gm,''), {mode:'transform'});
const deferred = () => {let resolve,reject; const promise=new Promise((a,b)=>{resolve=a;reject=b;});return {promise,resolve,reject};};
const I18n={t:key=>key};
function clientFixture() {
 const sockets=[];
 const socket={constructLocalSocketInstance:()=>{
   const item={handlers:{},queued:{},connectDone:null,closeDone:null,
    async connect(){if(this.connectDone)await this.connectDone.promise;},
    async close(){if(this.closeDone)await this.closeDone.promise;},
    on(name,cb){this.handlers[name]=cb;this.queued[name]=cb;},off(name){delete this.handlers[name];},
    async send(){}};
   sockets.push(item);return item;
 }};
 const Client=new Function('socket','I18n','RpcFrameDecoder','encodeFrame','RPC_MAX_FRAME_BYTES',
   plain(read('proxy_core/src/main/ets/core/ClashClient.ets'))+';return ClashClient;')(
   socket,I18n,class {reset(){}},()=>new ArrayBuffer(1),1024);
 return {client:Client.getInstance(),sockets,socket};
}
test('old asynchronous disconnect cannot reject new StartClash or reset a reconnected socket',async()=>{
 const {client,sockets}=clientFixture();await client.connect({filesDir:'/fixture'});
 sockets[0].closeDone=deferred();
 const stopping=client.disconnect();
 assert.equal(client.getState(),'disconnected');
 await client.connect({filesDir:'/fixture'});
 let settled=false;
 const start=client.request(13,[],1000).then(v=>{settled=true;return v;});
 const key=client.requestSeq;
 sockets[0].closeDone.resolve();await stopping;
 assert.equal(client.getState(),'connected');assert.equal(settled,false);
 client.dispatch({key,result:'started'});assert.equal(await start,'started');await client.disconnect();
});
test('late platform connect after stop never resurrects its old socket or clears a newer connect promise',async()=>{
 const {client,socket,sockets}=clientFixture();
 const factory=socket.constructLocalSocketInstance;const delayed=deferred();
 socket.constructLocalSocketInstance=()=>{const s=factory();if(sockets.length===1)s.connectDone=delayed;return s;};
 const old=client.connect({filesDir:'/fixture'});const oldRejected=assert.rejects(old,/rpc_disconnected/);
 await client.disconnect();await client.connect({filesDir:'/fixture'});
 const current=client.client;delayed.resolve();await oldRejected;
 assert.equal(client.client,current);assert.equal(client.getState(),'connected');await client.disconnect();
});
test('queued close/message from retired sockets cannot damage new pending RPCs',async()=>{
 const {client,sockets}=clientFixture();await client.connect({filesDir:'/fixture'});
 const old=sockets[0];await client.disconnect();await client.connect({filesDir:'/fixture'});
 const call=client.request(13,[],1000);const key=client.requestSeq;
 old.queued.close();old.queued.message({message:new ArrayBuffer(0)});
 assert.equal(client.getState(),'connected');client.dispatch({key,result:'ok'});assert.equal(await call,'ok');
 await client.disconnect();
});
test('actual RPC client supports five immediate start/stop/connect cycles without stale pending state',async()=>{
 const {client}=clientFixture();
 for(let i=0;i<5;i++){
  await client.connect({filesDir:'/fixture'});
  for(const method of [13,14]){const call=client.request(method,[],1000);client.dispatch({key:client.requestSeq,result:'ok'});await call;}
  await client.disconnect();assert.equal(client.pendingRequests.size,0);assert.equal(client.getState(),'disconnected');
 }
});
function vpnFixture(){
 const conns=[],timers=new Map();let timerId=0;
 const vpnExtension={createVpnConnection:()=>{const c={done:deferred(),protectDone:deferred(),destroys:0,async create(){return await this.done.promise;},async destroy(){this.destroys++;},async protectProcessNet(){await this.protectDone.promise;}};conns.push(c);return c;}};
 const Base=new Function('vpnExtension','I18n','RpcFrameDecoder','setTimeout','clearTimeout',
  plain(read('proxy_core/src/main/ets/core/ClashVpnService.ets'))+';return ClashVpnService;')(
    vpnExtension,I18n,class{},fn=>{timers.set(++timerId,fn);return timerId;},id=>timers.delete(id));
 const base=new Base({});base.buildVpnConfig=()=>({});
 return {base,conns,timers,expire:()=>{const [id,fn]=[...timers][0];timers.delete(id);fn();}};
}
test('timed-out OS create blocks next generation until late connection is truly destroyed',async()=>{
 const f=vpnFixture();const first=f.base.getTunFd();f.expire();await assert.rejects(first,/vpn_tun_create_timeout/);
 await assert.rejects(f.base.getTunFd(),/vpn_busy/);assert.equal(f.conns.length,1);
 f.conns[0].done.resolve(11);await new Promise(resolve=>setImmediate(resolve));assert.ok(f.conns[0].destroys>=1);
 const next=f.base.getTunFd();const nextConnection=f.conns[1];nextConnection.done.resolve(22);assert.equal(await next,22);
 assert.equal(f.base.vpnConnection,nextConnection);await f.base.stopVpn();
});
test('stop invalidates in-flight OS create before a new generation is created',async()=>{
 const f=vpnFixture();const pending=f.base.getTunFd();await f.base.stopVpn();
 await assert.rejects(f.base.getTunFd(),/vpn_busy/);
 f.conns[0].done.resolve(11);assert.equal(await pending,-1);
 const next=f.base.getTunFd();f.conns[1].done.resolve(22);assert.equal(await next,22);assert.equal(f.base.vpnConnection,f.conns[1]);
 await f.base.stopVpn();
});
test('OS process protection has a bounded wait and cannot approve a destroyed connection',async()=>{
 const f=vpnFixture();const create=f.base.getTunFd();f.conns[0].done.resolve(10);await create;
 const protection=f.base.protectProcess();f.expire();await assert.rejects(protection,/vpn_process_protect_timeout/);
 await f.base.stopVpn();f.conns[0].protectDone.resolve();assert.equal(f.base.vpnConnection,undefined);
 await assert.rejects(f.base.getTunFd(),/vpn_busy/);assert.equal(f.conns.length,1);
 const g=vpnFixture();const next=g.base.getTunFd();g.conns[0].done.resolve(11);await next;
 const invalid=g.base.protectProcess();await g.base.stopVpn();g.conns[0].protectDone.resolve();
 await assert.rejects(invalid,/vpn_connection_not_initialized_process/);
});
test('Home clears old connection error and refreshes immediately when configuration changes',async()=>{
 const source=read('entry/src/main/ets/pages/HomePage.ets');
 assert.match(source, /profileChangeEpoch.*number = 0/);
 const from=source.indexOf('  onProfileChanged():');const end=source.indexOf('\n  onForegroundEpoch()',from);
 const method=new Function(plain('class Home {'+source.slice(from,end)+'}')+';return Home.prototype.onProfileChanged;')();
 let reads=0;const ui={connectError:'old failure',active:true,appForeground:true,vm:{refreshNow:async()=>{reads++;}}};
 method.call(ui);assert.equal(ui.connectError,'');assert.equal(reads,1);
});

test('next OS create is blocked for entire platform destroy, not just local pointer reset',async()=>{
 const f=vpnFixture();const first=f.base.getTunFd();f.conns[0].done.resolve(12);await first;
 const closed=deferred();f.conns[0].destroy=()=>closed.promise;
 const stopped=f.base.stopVpn();await assert.rejects(f.base.getTunFd(),/vpn_busy/);assert.equal(f.conns.length,1);
 closed.resolve();await stopped;const next=f.base.getTunFd();f.conns[1].done.resolve(13);assert.equal(await next,13);await f.base.stopVpn();
});

test('failed platform destroy permanently blocks reuse of that extension lifecycle',async()=>{
 const f=vpnFixture();const first=f.base.getTunFd();f.conns[0].done.resolve(12);await first;
 f.conns[0].destroy=async()=>{throw Error('synthetic destroy failure');};await f.base.stopVpn();
 await assert.rejects(f.base.getTunFd(),/vpn_busy/);assert.equal(f.conns.length,1);
});
