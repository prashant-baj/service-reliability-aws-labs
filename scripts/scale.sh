#!/usr/bin/env bash
# Lab team: stop or start the app between sessions.  Usage: scripts/scale.sh G1 down|up
set -euo pipefail
G=${1^^}; MODE=$2
if [ "$MODE" = "down" ]; then N=0; LOAD=off; else N=2; LOAD=normal; fi
aws autoscaling set-desired-capacity --auto-scaling-group-name "${G}-refapp-app-asg" --desired-capacity $N
aws ssm put-parameter --name "/refapp/${G}/load" --value $LOAD --overwrite >/dev/null
aws ssm put-parameter --name "/refapp/${G}/month-end" --value off --overwrite >/dev/null
echo "${G}: app servers -> $N, load -> $LOAD"
