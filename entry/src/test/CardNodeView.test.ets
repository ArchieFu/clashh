import { describe, expect, it } from '@ohos/hypium';
import { parseConfigNodeView, parseNodeView, ProxyStatus } from '../main/ets/service/CardNodeView';

const CONFIG = `
mixed-port: 7890
proxies:
  - name: "香港 01"
    type: ss
    server: hk1.example.com
    port: 443
  - name: "新加坡 01"
    type: ss
    server: sg1.example.com
    port: 443
  - name: "日本 01"
    type: ss
    server: jp1.example.com
    port: 443
  - name: "美国 01"
    type: ss
    server: us1.example.com
    port: 443
proxy-groups:
  - name: 节点选择
    type: select
    proxies:
      - 香港 01
      - 新加坡 01
      - 日本 01
      - 美国 01
rules:
  - MATCH,节点选择
`;

const NESTED_CONFIG = `
proxies:
  - name: 香港 01
    type: ss
    server: hk1.example.com
    port: 443
  - name: 新加坡 01
    type: ss
    server: sg1.example.com
    port: 443
  - name: 日本 01
    type: ss
    server: jp1.example.com
    port: 443
proxy-groups:
  - name: 自动选择
    type: url-test
    proxies:
      - 香港 01
      - 新加坡 01
      - 日本 01
  - name: 节点选择
    type: select
    proxies:
      - 自动选择
      - 香港 01
      - 新加坡 01
      - 日本 01
`;

export default function cardNodeViewTests(): void {
  describe('CardNodeView', () => {
    it('offlineShowsNodesWithoutSavedSelection', 0, () => {
      // 刚导入配置、还没点过连接或手动切节点：按内核默认取根组第一个成员。
      const view = parseConfigNodeView(CONFIG, {}, 3);
      expect(view.current).assertEqual('香港 01');
      expect(view.nodes.length).assertEqual(3);
      expect(view.nodes[0].name).assertEqual('香港 01');
      expect(view.nodes[0].current).assertTrue();
      expect(view.nodes[0].delay).assertEqual(-1);
      expect(view.nodes[1].name).assertEqual('新加坡 01');
      expect(view.nodes[2].name).assertEqual('日本 01');
      expect(view.total).assertEqual(4);
    });

    it('offlinePutsSavedSelectionFirst', 0, () => {
      const view = parseConfigNodeView(CONFIG, { '节点选择': '日本 01' }, 3);
      expect(view.current).assertEqual('日本 01');
      expect(view.nodes[0].name).assertEqual('日本 01');
      expect(view.nodes[0].current).assertTrue();
      expect(view.nodes[1].name).assertEqual('香港 01');
      expect(view.nodes[2].name).assertEqual('新加坡 01');
      expect(view.nodes[0].current).assertTrue();
      expect(view.nodes[1].current).assertFalse();
    });

    it('offlineFollowsNestedGroupSelection', 0, () => {
      const view = parseConfigNodeView(NESTED_CONFIG, { '自动选择': '新加坡 01' }, 3);
      expect(view.current).assertEqual('新加坡 01');
      expect(view.nodes[0].name).assertEqual('新加坡 01');
    });

    it('offlineIgnoresStaleSavedSelection', 0, () => {
      const view = parseConfigNodeView(CONFIG, { '节点选择': '已删除的节点' }, 3);
      expect(view.current).assertEqual('香港 01');
      expect(view.nodes.length).assertEqual(3);
    });

    it('offlineFallsBackToProxiesForProviderOnlyGroup', 0, () => {
      const providerConfig = `
proxy-providers:
  airport:
    type: http
    url: https://example.com/sub.yaml
    path: ./airport.yaml
proxies:
  - name: 香港 01
    type: ss
    server: hk1.example.com
    port: 443
  - name: 新加坡 01
    type: ss
    server: sg1.example.com
    port: 443
proxy-groups:
  - name: 节点选择
    type: select
    use:
      - airport
`;
      const view = parseConfigNodeView(providerConfig, {}, 3);
      expect(view.current).assertEqual('香港 01');
      expect(view.nodes.length).assertEqual(2);
      expect(view.nodes[1].name).assertEqual('新加坡 01');
    });

    it('offlineReturnsEmptyWhenNoNodes', 0, () => {
      const view = parseConfigNodeView('mixed-port: 7890\n', {}, 3);
      expect(view.current).assertEqual('--');
      expect(view.nodes.length).assertEqual(0);
      expect(view.total).assertEqual(0);
    });

    it('onlineKeepsRpcDelaysAndCurrentFirst', 0, () => {
    const proxies: Record<string, ProxyStatus> = {
        '节点选择': { name: '节点选择', type: 'Selector', now: '日本 01', all: ['香港 01', '日本 01', '新加坡 01'] },
        '香港 01': { name: '香港 01', type: 'Shadowsocks', history: [{ time: 1, delay: 40 }] },
        '日本 01': { name: '日本 01', type: 'Shadowsocks', history: [{ time: 1, delay: 88 }] },
          '新加坡 01': { name: '新加坡 01', type: 'Shadowsocks', history: [{ time: 1, delay: 60 }] }
      };
      const view = parseNodeView(JSON.stringify({ proxies }), 3);
      expect(view.current).assertEqual('日本 01');
      expect(view.nodes[0].name).assertEqual('日本 01');
      expect(view.nodes[0].delay).assertEqual(88);
      expect(view.nodes[1].name).assertEqual('香港 01');
      expect(view.nodes[2].name).assertEqual('新加坡 01');
      expect(view.total).assertEqual(3);
    });
  });
}
