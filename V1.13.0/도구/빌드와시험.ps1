# X86MV 병합 + 빌드 + 기계어 시험 (V1.13.0 도구)
# 사용법: PowerShell 에서  .\빌드와시험.ps1        (사용자용 빌드 + 시험)
#                         .\빌드와시험.ps1 -Both  (사용자용 + 점검용 두 벌을 out\ 에 만들고, 시험은 점검용 직전 상태가 아니라 사용자용 기준으로 다시 하려면 이 옵션 없이 한 번 더)
# 필요: pasmo(H:\공용\도구\pasmo), python + Pillow, WSL 의 gcc.  작업 폴더: %LOCALAPPDATA%\Temp\x86mv_work\b (없으면 만듦)
param([switch]$Both, [int]$Upto = 1013000)
$here = Split-Path -Parent $MyInvocation.MyCommand.Path          # ...\X86MV\V1.13.0\도구
$root = Split-Path -Parent (Split-Path -Parent $here)            # ...\X86MV
$work = Join-Path $env:LOCALAPPDATA 'Temp\x86mv_work'
$b = Join-Path $work 'b'
$enc = New-Object Text.UTF8Encoding $false
$env:PATH = 'H:\공용\도구\pasmo;' + $env:PATH
New-Item -ItemType Directory $work -Force | Out-Null
& "$here\merge.ps1" $Upto $b $root | Out-Null                    # 모든 V1.x.y 폴더를 합친 전체 트리
$d = [IO.File]::ReadAllText("$b\diag.inc", $enc)
$d = [regex]::Replace($d, 'DIAG\s+equ\s+\d', 'DIAG    equ     0')
[IO.File]::WriteAllText("$b\diag.inc", $d, $enc)
Push-Location $b
if ($Both) { python build_both.py 2>&1 | Select-Object -Last 4 } else { python build.py 2>&1 | Select-Object -Last 4 }
Pop-Location
if ($Both) {   # build_both 는 마지막에 점검용을 빌드하므로 시험용으로 사용자용을 다시 빌드한다
    $d = [regex]::Replace([IO.File]::ReadAllText("$b\diag.inc", $enc), 'DIAG\s+equ\s+\d', 'DIAG    equ     0')
    [IO.File]::WriteAllText("$b\diag.inc", $d, $enc)
    Push-Location $b; python build.py 2>&1 | Select-Object -Last 1; Pop-Location
}
if (-not (Test-Path "$work\mv")) {
    New-Item -ItemType Directory "$work\mv" | Out-Null
    python "$root\V1.13.0\시험\genmv.py" "$work\mv"
}
Copy-Item "$work\mv" "$b\mv" -Recurse -Force
Copy-Item "$root\V1.13.27\시험\drv.c", "$root\V1.13.0\시험\render.c", "$root\V1.12.0\시험\nosnd.c", "$root\V1.12.0\시험\ovl1.c", "$root\V1.13.28\시험\tcart.c" $b -Force
Copy-Item "$here\z80.c", "$here\z80.h" $b -Force
$wb = ($b -replace '\\', '/')
$wb = '/mnt/' + $wb.Substring(0, 1).ToLower() + $wb.Substring(2)
$lines = @(
    '#!/bin/bash',
    "cd '$wb'",
    'for t in drv nosnd ovl1 render tcart; do gcc -O2 -w -I. -o $t $t.c z80.c || echo COMPILE FAIL $t; done',
    'echo == drv; ./drv X86MV.OVL 0 2>&1 | grep -E "실패|all passed|runaway"',
    'echo == nosnd; ./nosnd 2>&1 | tail -1',
    'echo == ovl1; ./ovl1 2>&1 | tail -1',
    'echo == tcart; ./tcart X86MV.OVL 2>&1 | grep -E "실패|all passed|runaway|사이클"',
    'echo "dg_ 개수 (사용자용은 0 이어야 함): $(grep -c dg_ x86mv.sym)"',
    './render X86MV.OVL shot.ppm 0 0 3 2>/dev/null | tail -1',
    './render X86MV.OVL drv.ppm 0 3 2>/dev/null | tail -1',
    './render X86MV.OVL part.ppm 0 4 2>/dev/null | tail -1',
    './render X86MV.OVL full.ppm 0 5 2>/dev/null | tail -1',
    'cmp part.ppm full.ppm && echo SAME_PART_FULL'
)
[IO.File]::WriteAllText("$b\runtests.sh", (($lines -join "`n") + "`n"), $enc)
wsl bash "$wb/runtests.sh"
foreach ($nm in 'shot', 'drv') { python "$here\ppm2png.py" "$b\$nm.ppm" "$b\$nm.png" "$b\${nm}_43.png" }
Write-Host "그림: $b\shot_43.png (목록)   $b\drv_43.png (드라이브 목록)   빌드 결과: $b\out\ (-Both 일 때)"
