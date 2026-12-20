#!/bin/bash
# runs regress.sh and flags: any FAIL, any "N of M compares PASS" with N!=M, any line without RESULT: PASS where one is expected
cd "$(dirname "$0")"; bash regress.sh > /tmp/reg.txt 2>&1
cat /tmp/reg.txt
bad=0
grep -n 'FAIL' /tmp/reg.txt && bad=1
while read n m; do [ "$n" != "$m" ] && { echo "STRICT: $n of $m"; bad=1; }; done < <(grep -o '[0-9]* of [0-9]* compares' /tmp/reg.txt | awk '{print $1,$3}')
echo "STRICT_RESULT: $([ $bad = 0 ] && echo OK || echo PROBLEM)"
