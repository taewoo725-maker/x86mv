param($upto, $dest, $root)
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
New-Item -ItemType Directory $dest | Out-Null
$list = @()
foreach ($d in Get-ChildItem $root -Directory) {
    $m = [regex]::Match($d.Name, '^V(\d+)\.(\d+)\.(\d+)$')
    if (-not $m.Success) { continue }
    $n = [int]$m.Groups[1].Value * 1000000 + [int]$m.Groups[2].Value * 1000 + [int]$m.Groups[3].Value
    if ($n -le [int]$upto) { $list += [pscustomobject]@{ N = $n; Dir = $d } }
}
foreach ($v in ($list | Sort-Object N)) {
    $base = $v.Dir.FullName
    foreach ($f in Get-ChildItem $base -Recurse -File) {
        $rel = $f.FullName.Substring($base.Length + 1)
        if ($rel -match '^(test|시험|실행파일)\\') { continue }
        if ($f.Extension -in '.OVL', '.COM', '.EXE', '.md', '.png') { continue }
        $t = Join-Path $dest $rel
        New-Item -ItemType Directory (Split-Path $t) -Force | Out-Null
        Copy-Item $f.FullName $t -Force
    }
}
"merged $($list.Count) folders into $dest"