#!/bin/bash
# usage: genref.sh OUTDIR [MODSUF]   (run with cwd = module dir). 7 formats x 4 states
out=$1; mkdir -p $out
for L in 5 6 7 8 A B C; do
  i=0
  for st in "0 0 1 1 600" "150 1 1 3 600" "300 0 0 5 600" "30 1 1 0 36"; do
    set -- $st
    if [ -n "$2MODSUF" ] ; then :; fi
    /home/claude/mvtest/h5u $L /home/claude/mvtest/t$L.mv 0 $1 $2 $out/${L}_$i $5 $3 $4 2>$out/${L}_$i.log
    i=$((i+1))
  done
done
ls $out/*.bin | wc -l
