#!/bin/bash
# Hosts one automatic dig game for another computer to join: net_host.sh flat|round PORT DIGS
cd "$(dirname "$0")/.."
. tools/engine.sh
limit 240 "$G" --headless --path engine/godot -s tests/net_peer.gd -- role=host name=linux kind=$1 port=$2 digs=$3
