// 只使用 .invalid 合成节点，覆盖 anytls 分享链接与订阅 UA 兜底逻辑。
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import test from 'node:test';
const read = name => readFileSync(new URL('../entry/src/main/ets/' + name, import.meta.url), 'utf8');
const strip = s => stripTypeScriptTypes(s.replace(/^import[\s\S]*?;\n/gm, '').replace(/^@Concurrent\s*$/gm, '').replace(/\bexport /g, ''));
const run = (file, names, bindings = {}) => new Function(...Object.keys(bindings), strip(read(file)) + ';return {' + names.join(',') + '};')(...Object.values(bindings));
const I18n = {t: (key, ...args) => key === 'share_generated_comment' ? '# Synthetic fixture' : key === 'share_group_name' ? 'Fixture' : key + args.join(',')};
const util = {TextDecoder: {create: () => ({decodeToString: value => new TextDecoder().decode(value)})}};
const input = run('service/ProfileInput.ets', ['inspectSubscriptionUrl', 'inspectConfigContentAsync', 'subscriptionResponseIssue', 'checkDownloadSize', 'parseContentLength'], {I18n, parseYaml: JSON.parse, taskpool: {execute: async (fn, ...args) => fn(...args)}});
const model = run('service/ShareLinkModel.ets', ['shareGroupName', 'JsonNode', 'NameRegistry', 'SHARE_SCHEMES', 'decodeBase64Text', 'isTruthy', 'parseQuery', 'parseShareLink', 'quote', 'safeDecode', 'splitAlpn', 'toPort'], {I18n, util});
const parser = run('service/ShareLinkParser.ets', ['convertShareLinks', 'isShareLinkPayload', 'ShareLinkConvertError'], {I18n, ...model});
const {ProfileOperationQueue, parseSubscriptionQuota} = run('service/SubscriptionPolicy.ets', ['ProfileOperationQueue', 'parseSubscriptionQuota']);

const ANYTLS = 'anytls://fixture-password@node.example.invalid:34102?insecure=1&sni=example.invalid#Fixture AnyTLS';
const ANYTLS_OPTS = 'anytls://fixture-password@node2.example.invalid:443?' +
  'sni=example.invalid&alpn=h2,http/1.1&hpkp=fixture-pin&fp=chrome&idle-session-check-interval=30&idle-session-timeout=60&min-idle-session=2&disable-reuse=1#Options';
const VALID_CLASH = JSON.stringify({proxies: [{name: 'fallback', type: 'anytls', server: 'node.example.invalid', port: 443, password: 'fallback-password'}]});

function fixture(handler) {
  const requests = [];
  const http = {
    RequestMethod: {GET: 'GET'},
    createHttp: () => {
      const events = new Map();
      return {
        on: (name, fn) => events.set(name, fn),
        destroy: () => {},
        requestInStream: async (url, options) => {
          const ua = options.header['User-Agent'];
          requests.push(ua);
          const spec = handler(ua, requests.length);
          if (spec.networkError) throw spec.networkError;
          const info = spec.total === undefined ? 'upload=0;download=0;total=1024;expire=2000000000'
            : `upload=0;download=0;total=${spec.total};expire=2000000000`;
          events.get('headersReceive')?.({'subscription-userinfo': info});
          const bytes = new TextEncoder().encode(spec.body ?? '');
          events.get('dataReceive')?.(bytes.buffer);
          return spec.status ?? 200;
        }
      };
    }
  };
  const {ProfileRepository} = run('service/ProfileRepository.ets', ['ProfileRepository'], {
    I18n, util, http, ProfileOperationQueue, parseSubscriptionQuota, ...input, ...parser,
    ProfileType: {Remote: 'remote'}, sanitizeLogPayload: () => 'safe network failure'
  });
  const repo = new ProfileRepository({filesDir: '/fixture'});
  let saved;
  repo.newUid = () => 'fixture';
  repo.saveNewProfile = async (profile, yaml) => { saved = {profile, yaml}; };
  return {repo, requests, saved: () => saved};
}

function base64Wrapped(text) {
  return Buffer.from(text).toString('base64').match(/.{1,48}/g).join('\n');
}

test('anytls share links and wrapped base64 subscriptions convert to mihomo nodes', async () => {
  for (const payload of [ANYTLS, base64Wrapped(ANYTLS + '\n' + ANYTLS_OPTS)]) {
    const f = fixture(() => ({body: payload}));
    const profile = await f.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic');
    assert.equal(profile.type, 'remote');
    const proxies = f.saved().yaml.split('proxy-groups:')[0].split('\n')
      .filter(line => line.startsWith('  - {')).map(line => JSON.parse(line.slice(4)));
    assert.equal(proxies.length, payload === ANYTLS ? 1 : 2);
    assert.equal(proxies[0].type, 'anytls');
    assert.equal(proxies[0].server, 'node.example.invalid');
    assert.equal(proxies[0].port, 34102);
    assert.equal(proxies[0].password, 'fixture-password');
    assert.equal(proxies[0].udp, true);
    assert.equal(proxies[0].sni, 'example.invalid');
    assert.equal(proxies[0]['skip-cert-verify'], true);
    assert.equal(f.requests[0], 'clash.meta');
    if (proxies.length > 1) {
      assert.deepEqual(proxies[1].alpn, ['h2', 'http/1.1']);
      assert.equal(proxies[1].fingerprint, 'fixture-pin');
      assert.equal(proxies[1]['client-fingerprint'], 'chrome');
      assert.equal(proxies[1]['idle-session-check-interval'], 30);
      assert.equal(proxies[1]['idle-session-timeout'], 60);
      assert.equal(proxies[1]['min-idle-session'], 2);
      assert.equal(proxies[1]['disable-reuse'], true);
    }
  }
});

test('anytls link without password is rejected without leaking credentials', () => {
  assert.throws(() => parser.convertShareLinks('anytls://node.example.invalid:443#broken'),
    error => error instanceof parser.ShareLinkConvertError && error.errors[0].scheme === 'anytls' &&
      error.errors[0].reason.includes('share_missing_password'));
  assert.throws(() => parser.convertShareLinks('anytls://secret-password@node.example.invalid:99999#x'),
    error => !error.message.includes('secret-password'));
});

test('empty Clash YAML shell retries the next common User-Agent and keeps final quota', async () => {
  const f = fixture((ua, n) => {
    if (ua === 'clash.meta') return {body: JSON.stringify({proxies: []}), total: 1024};
    if (ua === 'ClashMetaForAndroid/2.11.0.Meta') return {body: VALID_CLASH, total: 2048};
    return {body: 'unexpected', total: 4096};
  });
  const profile = await f.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic');
  assert.deepEqual(f.requests, ['clash.meta', 'ClashMetaForAndroid/2.11.0.Meta']);
  assert.equal(profile.extra.total, 2048);
  assert.match(f.saved().yaml, /fallback/);
});

test('legacy ClashH UA-only subscription remains compatible', async () => {
  const f = fixture(ua => ({body: ua === 'ClashH/0.2.0' ? VALID_CLASH : JSON.stringify({proxies: []})}));
  const profile = await f.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic');
  assert.equal(profile.type, 'remote');
  assert.deepEqual(f.requests, ['clash.meta', 'ClashMetaForAndroid/2.11.0.Meta',
    'clash-verge/v1.7.7', 'Clash/1.10.0', 'ClashH/0.2.0']);
  assert.match(f.saved().yaml, /fallback/);
});

test('base64 share links are accepted from the final v2ray User-Agent fallback', async () => {
  const f = fixture(ua => {
    if (ua === 'clash.meta' || ua === 'ClashMetaForAndroid/2.11.0.Meta' ||
      ua === 'clash-verge/v1.7.7' || ua === 'Clash/1.10.0' || ua === 'ClashH/0.2.0') {
      return {body: JSON.stringify({proxies: []})};
    }
    return {body: base64Wrapped(ANYTLS + '\n' + ANYTLS_OPTS)};
  });
  const profile = await f.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic');
  assert.deepEqual(f.requests, ['clash.meta', 'ClashMetaForAndroid/2.11.0.Meta',
    'clash-verge/v1.7.7', 'Clash/1.10.0', 'ClashH/0.2.0', 'v2rayNG/1.9.0']);
  assert.equal(profile.type, 'remote');
  const proxies = f.saved().yaml.split('proxy-groups:')[0].split('\n').filter(line => line.startsWith('  - {'));
  assert.equal(proxies.length, 2);
});

test('all fallback UAs with invalid content fail with the first content error and save nothing', async () => {
  const f = fixture(() => ({body: '<!DOCTYPE html><html><body>login</body></html>'}));
  await assert.rejects(f.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic'), /profile_response_html/);
  assert.equal(f.requests.length, 6);
  assert.equal(f.saved(), undefined);
});

test('network and HTTP status errors are not retried across User-Agents', async () => {
  const status = fixture(() => ({status: 404, body: ''}));
  await assert.rejects(status.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic'), /profile_repo_download_failed/);
  assert.equal(status.requests.length, 1);
  const network = fixture(() => ({networkError: new Error('timeout https://fixture.invalid/private-token')}));
  await assert.rejects(network.repo.importFromUrlInternal('https://fixture.invalid/sub/synthetic'),
    error => error.message === 'profile_repo_download_timeout' && !error.message.includes('private-token'));
  assert.equal(network.requests.length, 1);
});
