package main

import (
	"errors"
	"fmt"
	"testing"

	"github.com/metacubex/mihomo/adapter/outboundgroup"
	"github.com/metacubex/mihomo/config"
	"github.com/metacubex/mihomo/hub/executor"
	"github.com/metacubex/mihomo/tunnel"
)

// Loopback proxy addresses are never dialed: these tests inspect parsed
// selectors, the kernel routing mode, and the config application transaction.
func parseGlobalExitFixture(t *testing.T, mode string) *config.Config {
	t.Helper()
	raw, err := decodeRuntimeRawConfig([]byte(fmt.Sprintf(`{"mode":%q,"proxies":[{"name":"node-a","type":"socks5","server":"127.0.0.1","port":1},{"name":"node-b","type":"socks5","server":"127.0.0.1","port":2}],"proxy-groups":[{"name":"Auto","type":"select","proxies":["node-a","node-b"]},{"name":"Rules","type":"select","proxies":["DIRECT","Auto","REJECT","node-a","node-b"]}],"rules":["MATCH,Rules"]}`, mode)))
	if err != nil {
		t.Fatal(err)
	}
	cfg, err := config.ParseRawConfig(runtimeProfileWithDNS(raw, ""))
	if err != nil {
		t.Fatal(err)
	}
	return cfg
}

func TestGlobalUnsavedInheritsCurrentRuleSelection(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "DIRECT" {
		t.Fatalf("negative control: default GLOBAL = %q, want DIRECT", got)
	}
	rules := cfg.Proxies["Rules"].Adapter().(*outboundgroup.Selector)
	if err := rules.Set("node-a"); err != nil {
		t.Fatal(err)
	}
	saved := map[string]string{"Rules": "node-a"}
	retained, err := prepareRuntimeSelections(cfg.Proxies, saved, tunnel.Global)
	if err != nil {
		t.Fatal(err)
	}
	if got := retained["GLOBAL"]; got != "node-a" {
		t.Fatalf("derived GLOBAL = %q, want node-a; retained=%v", got, retained)
	}
	if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "node-a" {
		t.Fatalf("kernel GLOBAL = %q, want node-a", got)
	}
	if _, exists := saved["GLOBAL"]; exists {
		t.Fatal("an inherited choice must not be written back as a manual selection")
	}
}

func TestGlobalKeepsExplicitSelectionOverRuleSelection(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{
		"Rules": "node-a", "GLOBAL": "node-b",
	}, tunnel.Global)
	if err != nil {
		t.Fatal(err)
	}
	if retained["GLOBAL"] != "node-b" || retained["Rules"] != "node-a" {
		t.Fatalf("unexpected retained choices: %v", retained)
	}
	if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "node-b" {
		t.Fatalf("manual GLOBAL = %q, want node-b", got)
	}
}

func TestGlobalInheritsGroupSelectionAndResolvesRealNode(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	// The current rule selection is another selector, not a leaf proxy.
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{"Rules": "Auto"}, tunnel.Global)
	if err != nil {
		t.Fatal(err)
	}
	if retained["GLOBAL"] != "Auto" {
		t.Fatalf("derived GLOBAL = %q, want Auto", retained["GLOBAL"])
	}
	global := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector)
	if global.Now() != "Auto" {
		t.Fatalf("kernel GLOBAL = %q, want Auto", global.Now())
	}
	if leaf, ok := resolveUsableExit(cfg.Proxies, "Auto", map[string]bool{}); !ok || leaf != "node-a" {
		t.Fatalf("resolved route = %q, %v; want node-a, true", leaf, ok)
	}
}

func TestGlobalRejectsMissingOrBuiltinInheritedExit(t *testing.T) {
	for _, tc := range []struct{ name, choice string }{
		{"default-direct", ""},
		{"manual-reject", "REJECT"},
		{"stale-member", "removed-node"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			cfg := parseGlobalExitFixture(t, "global")
			saved := map[string]string{}
			if tc.choice != "" {
				saved["Rules"] = tc.choice
			}
			retained, err := prepareRuntimeSelections(cfg.Proxies, saved, tunnel.Global)
			if !errors.Is(err, errNoUsableGlobalExit) {
				t.Fatalf("err = %v, want %v; retained=%v", err, errNoUsableGlobalExit, retained)
			}
			if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "DIRECT" {
				t.Fatalf("failed resolution changed GLOBAL to %q", got)
			}
		})
	}
}

func TestGlobalRejectsInvalidSavedChoiceWithoutFallback(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{
		"Rules": "node-a", "GLOBAL": "removed-node",
	}, tunnel.Global)
	if !errors.Is(err, errSavedGlobalExitInvalid) {
		t.Fatalf("err = %v, want %v; retained=%v", err, errSavedGlobalExitInvalid, retained)
	}
	if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "DIRECT" {
		t.Fatalf("invalid manual choice unexpectedly fell back to %q", got)
	}
}

func TestGlobalExplicitDirectIsPreserved(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{"GLOBAL": "DIRECT"}, tunnel.Global)
	if err != nil {
		t.Fatal(err)
	}
	if retained["GLOBAL"] != "DIRECT" || cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now() != "DIRECT" {
		t.Fatalf("explicit DIRECT was not preserved: %v", retained)
	}
}

func TestRuleModeDoesNotInheritIntoGlobal(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "rule")
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{"Rules": "node-a"}, tunnel.Rule)
	if err != nil {
		t.Fatal(err)
	}
	if _, exists := retained["GLOBAL"]; exists {
		t.Fatalf("rule mode derived GLOBAL: %v", retained)
	}
	if got := cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now(); got != "DIRECT" {
		t.Fatalf("rule mode changed GLOBAL to %q", got)
	}
	if got := cfg.Proxies["Rules"].Adapter().(*outboundgroup.Selector).Now(); got != "node-a" {
		t.Fatalf("rule selection = %q, want node-a", got)
	}
}

func TestGlobalRejectsNoNodesAtAll(t *testing.T) {
	raw, err := decodeRuntimeRawConfig([]byte(`{"mode":"global","rules":["MATCH,DIRECT"]}`))
	if err != nil {
		t.Fatal(err)
	}
	cfg, err := config.ParseRawConfig(runtimeProfileWithDNS(raw, ""))
	if err != nil {
		t.Fatal(err)
	}
	if _, err := prepareRuntimeSelections(cfg.Proxies, nil, tunnel.Global); !errors.Is(err, errNoUsableGlobalExit) {
		t.Fatalf("err = %v, want %v", err, errNoUsableGlobalExit)
	}
}

// Exercise the real executor and tunnel after deriving the choice.
func TestExecutorUsesInheritedGlobalExit(t *testing.T) {
	cfg := parseGlobalExitFixture(t, "global")
	retained, err := prepareRuntimeSelections(cfg.Proxies, map[string]string{"Rules": "node-a"}, tunnel.Global)
	if err != nil {
		t.Fatal(err)
	}
	if retained["GLOBAL"] != "node-a" || cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now() != "node-a" {
		t.Fatalf("derived choice not applied: %v / %q", retained, cfg.Proxies["GLOBAL"].Adapter().(*outboundgroup.Selector).Now())
	}
	t.Cleanup(executor.Shutdown)
	executor.ApplyConfig(cfg, true)
	if tunnel.Mode() != tunnel.Global {
		t.Fatalf("tunnel mode = %v, want global", tunnel.Mode())
	}
	global := tunnel.Proxies()["GLOBAL"].Adapter().(*outboundgroup.Selector)
	if global.Now() != "node-a" {
		t.Fatalf("active GLOBAL = %q, want node-a", global.Now())
	}
	if leaf, ok := resolveUsableExit(tunnel.Proxies(), global.Now(), map[string]bool{}); !ok || leaf != "node-a" {
		t.Fatalf("active GLOBAL resolves to %q, %v; want node-a, true", leaf, ok)
	}
}
