#!/bin/sh
# Runs the two-instance LAN test (tools/lan_test.gd) on this PC:
# a host and a client Godot, both headless, talking over UDP 7777 / 7778.
# Usage (Git Bash, from the project folder):  sh tools/run_lan_test.sh [seconds]
# GODOT can point to the Godot console exe; default: "godot" on PATH.
GODOT="${GODOT:-godot}"
SECS="${1:-75}"   # a best-of-3 plus rematch needs about 60-70 s
mkdir -p build
"$GODOT" --headless --path . -s tools/lan_test.gd -- host "$((SECS + 20))" > build/lan_host.log 2>&1 &
HOST_PID=$!
sleep 1
"$GODOT" --headless --path . -s tools/lan_test.gd -- client "$SECS" > build/lan_client.log 2>&1
CLIENT_EXIT=$?
wait $HOST_PID
HOST_EXIT=$?
grep -E "LANTEST|ERROR|SCRIPT" build/lan_host.log build/lan_client.log
echo "host exit=$HOST_EXIT client exit=$CLIENT_EXIT"
[ "$HOST_EXIT" = 0 ] && [ "$CLIENT_EXIT" = 0 ]
