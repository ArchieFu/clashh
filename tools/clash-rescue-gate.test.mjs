import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
const read = name => readFileSync(new URL('../entry/src/main/ets/service/' + name, import.meta.url), 'utf8');
test('recovery can only validate preview under the held restore gate', async () => {
  const source = read('CoreSession.ets');
  const code = source.slice(source.indexOf('export async function ensureCoreProfile('), source.indexOf('/** 查询内核当前'));
  const calls = [];
  let gate = false;
  const fn = new Function('I18n','ClashClient','RpcMethod','isProfileRestoreInProgress','ensurePreviewConnected','isProfileLoaded','tryAcquireProfileLease','ownsProfileLease','releaseProfileLease',
    stripTypeScriptTypes(code.replace(/^export /,'')) + ';return ensureCoreProfile;')(
    {t:k=>k}, {getInstance:()=>({request:async (...args)=>{calls.push(args);}})},
    {Load:'Load'}, ()=>gate, async()=>{}, async()=>false, ()=>1, t=>t===1, ()=>{});
  await assert.rejects(fn({}, 'p', true, true), /backup_requires_offline/);
  gate = true;
  await assert.rejects(fn({}, 'p', true), /backup_requires_offline/);
  await fn({}, 'p', true, true);
  assert.deepEqual(calls, [['Load',['p'],30000]]);
});
test('VPN start rejects rescue profiles before intent and TUN mutation; release defers during restore', () => {
  const s = read('VpnControlService.ets');
  const start = s.slice(s.indexOf('static async start('),s.indexOf('static async releaseWarmCore('));
  assert.match(start,/presentation\.rescueUids\.includes\(store\.current\)/);
  assert.ok(start.indexOf('presentation.rescueUids.includes') < start.indexOf('session.write'));
  assert.ok(start.indexOf('presentation.rescueUids.includes') < start.indexOf('RpcMethod.StartClash'));
  const release = s.slice(s.indexOf('static async releaseWarmCore('),s.indexOf('static async stop('));
  assert.match(release,/const operationToken = tryAcquireProfileLease\(\);\s*if \(operationToken === 0\) \{\s*VpnControlService\.scheduleCoreRelease\(context\);\s*return;/);
});
