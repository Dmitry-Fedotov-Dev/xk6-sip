package xk6sip

import (
	"io"
	"net/http/httptest"
	"runtime/debug"
	"strings"
	"testing"
)

func TestModuleVersion(t *testing.T) {
	bi := &debug.BuildInfo{
		Main: debug.Module{Path: "k6"},
		Deps: []*debug.Module{
			{Path: k6Module, Version: "v2.3.0"},
			{Path: sipModule, Version: "v0.4.0"},
			{Path: "example.com/local", Version: "v0.0.0", Replace: &debug.Module{Path: "../local"}},
			{Path: "example.com/xk6", Version: "v0.0.0-00010101000000-000000000000", Replace: &debug.Module{Path: ".", Version: "(devel)"}},
			{Path: "example.com/fork", Version: "v1.0.0", Replace: &debug.Module{Path: "example.com/x", Version: "v1.0.1"}},
		},
	}
	for path, want := range map[string]string{
		k6Module:            "v2.3.0",
		sipModule:           "v0.4.0",
		"example.com/local": "devel",
		"example.com/xk6":   "devel",
		"example.com/fork":  "v1.0.1",
		"example.com/none":  "unknown",
	} {
		if got := moduleVersion(bi, path); got != want {
			t.Errorf("moduleVersion(%s) = %q, want %q", path, got, want)
		}
	}

	bi = &debug.BuildInfo{Main: debug.Module{Path: sipModule, Version: "(devel)"}}
	if got := moduleVersion(bi, sipModule); got != "devel" {
		t.Errorf("main module: got %q, want devel", got)
	}
}

func TestExporterBuildInfo(t *testing.T) {
	rec := httptest.NewRecorder()
	exporterHandler(New()).ServeHTTP(rec, httptest.NewRequest("GET", "/metrics", nil))
	body, _ := io.ReadAll(rec.Body)
	var line string
	for _, l := range strings.Split(string(body), "\n") {
		if strings.HasPrefix(l, "xk6sip_build_info{") {
			line = l
		}
	}
	if line == "" {
		t.Fatalf("xk6sip_build_info not exported:\n%s", body)
	}
	for _, want := range []string{`go_version="go`, `k6_version="v2.`, `,version="`, "} 1"} {
		if !strings.Contains(line, want) {
			t.Errorf("%s: missing %s", line, want)
		}
	}
}
