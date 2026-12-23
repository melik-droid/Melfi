#!/usr/bin/env bash
# Tests for check_sync_server.sh, with a server on this machine that answers
# what the path says.
set -uo pipefail

tool="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
python3 - "$work/port" <<'PY' &
import http.server, sys
class Answer(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        status, body = {
            "ready": (401, '{"code":"42501","message":"permission denied for function sync_pull"}'),
            "empty": (404, '{"code":"PGRST202","message":"Could not find the function"}'),
            "key": (401, '{"message":"Invalid API key"}'),
            "open": (200, '{"error": "signed_out"}'),
            "paused": (540, ""),
        }[self.path.split("/")[1]]
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body.encode())
    def log_message(self, *args): pass
server = http.server.HTTPServer(("127.0.0.1", 0), Answer)
open(sys.argv[1], "w").write(str(server.server_port))
server.serve_forever()
PY
server=$!
trap 'kill "$server"; wait "$server" 2>/dev/null; rm -rf "$work"' EXIT
for _ in $(seq 100); do [ -s "$work/port" ] && break; sleep 0.1; done
base="http://127.0.0.1:$(cat "$work/port")"
failures=0

# run <address> <exit status> <words in the output>
run() {
  local output status=0
  output="$(RETRIES=0 SUPABASE_URL="$1" SUPABASE_PUBLISHABLE_KEY=sb_publishable_x \
    bash "$tool/check_sync_server.sh" 2>&1)" || status=$?
  if [ "$status" != "$2" ] || [[ "$output" != *"$3"* ]] || [[ "$output" == *sb_publishable_x* ]]; then
    echo "FAIL: $1: exit $status, output: $output"
    failures=$((failures + 1))
  fi
}

run "$base/ready" 0 "ready"
run "$base/empty" 1 "Push the migrations"
run "$base/key" 1 "refuses the key"
run "$base/open" 1 "Do not release"
run "$base/paused" 1 "answers 540"
run "http://127.0.0.1:1" 1 "cannot be reached"

[ "$failures" = 0 ] || exit 1
echo "check_sync_server: all tests passed"
