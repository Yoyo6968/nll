#!/usr/bin/env bash
set -euo pipefail
cat src-00.b64 src-01.b64 src-02.b64 src-03a.b64 src-03b.b64 src-03c.b64 src-03d.b64 src-04.b64 src-05.b64 > /tmp/naam-jap-seva-source.b64
base64 -d /tmp/naam-jap-seva-source.b64 > /tmp/naam-jap-seva-source.tar.gz
tar -xzf /tmp/naam-jap-seva-source.tar.gz -C .
bash ./postinstall.sh
npm install --no-audit --no-fund
