#!/usr/bin/env bash
# Build the release archives into dist/: k6 with xk6-sip, the test PBX, examples and monitoring.
#
#   scripts/release-build.sh v0.5.0   # the published module at that tag, as `k6 version` then shows it
#   scripts/release-build.sh dev      # the working tree
#
# PLATFORMS="linux/amd64" limits the build. K6 and XK6 set the versions.
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:?usage: release-build.sh vX.Y.Z|dev}
module=github.com/Dmitry-Fedotov-Dev/xk6-sip
k6=${K6:-$(go list -m -f '{{.Version}}' go.k6.io/k6/v2)}
xk6=${XK6:-v1.4.14}
platforms=${PLATFORMS:-linux/amd64 linux/arm64 windows/amd64 darwin/amd64 darwin/arm64}

if [ "$version" = dev ]; then with="$module=."; else with="$module@$version"; fi

tools=$(mktemp -d)
work=$(mktemp -d)
trap 'rm -rf "$tools" "$work"' EXIT
GOBIN=$tools go install "go.k6.io/xk6@$xk6"
go mod download go.k6.io/k6/v2
k6_license=$(go list -m -f '{{.Dir}}' go.k6.io/k6/v2)/LICENSE.md

rm -rf dist
mkdir dist
for p in $platforms; do
  os=${p%/*} arch=${p#*/} ext=
  [ "$os" = windows ] && ext=.exe
  name=xk6-sip_${version#v}_${os}_${arch}
  d=$work/$name
  mkdir -p "$d"
  echo "== $name"
  CGO_ENABLED=0 GOOS=$os GOARCH=$arch "$tools/xk6" build "$k6" --with "$with" --output "$d/k6$ext"
  CGO_ENABLED=0 GOOS=$os GOARCH=$arch go build -trimpath -ldflags "-s -w" -o "$d/testpbx$ext" ./cmd/testpbx
  cp -r README.md LICENSE examples monitoring "$d/"
  cp "$k6_license" "$d/LICENSE-k6.md"
  cat > "$d/NOTICE" <<NOTICE
k6$ext is Grafana k6 $k6 built with the xk6-sip extension.
k6 is licensed under AGPL-3.0 (LICENSE-k6.md), source: https://github.com/grafana/k6/tree/$k6
xk6-sip and testpbx are licensed under Apache-2.0 (LICENSE), source: https://$module
NOTICE
  if [ "$os" = windows ]; then
    (cd "$work" && zip -qr "$OLDPWD/dist/$name.zip" "$name")
  else
    tar -czf "dist/$name.tar.gz" -C "$work" "$name"
  fi
done
(cd dist && shopt -s nullglob && sha256sum -- *.tar.gz *.zip > checksums.txt)
cat dist/checksums.txt
