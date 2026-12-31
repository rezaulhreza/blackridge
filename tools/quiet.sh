#!/bin/sh
# quiet.sh MAXWAIT command...   Waits until the Mac's shader compiler and processors are free, then runs the command.
M=$1; shift; E=$(($(date +%s)+M))
while [ $(date +%s) -lt $E ]; do b=$(ps -Ao pcpu,comm | awk '{s+=$1} /MTLCompilerService/{m+=$1} END{print (s<420 && m<60)?1:0}'); [ "$b" = 1 ] && break; sleep 3; done
"$@"
