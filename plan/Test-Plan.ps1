# PowerShell 7+. Read-only validation of the plan, not of UE build results.
[CmdletBinding()]
param([string]$Task = '')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$index = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'README.md') -Raw -Encoding utf8

# 固定任务数可发现误删或漏号。05 的提交保护必须先于真实输出接入。
$layout = [ordered]@{
    '00' = 'A5 B3 C4 D3'
    '01' = 'A6 B3 C3 D3'
    '02' = 'A4 B4 C3 D5'
    '03' = 'A4 B4 C5 D3'
    '04' = 'A4 B3 C4 D3'
    '05' = 'A6 D5 B5 C7 E3'
    '06' = 'A2 B3 C3 D4'
    '07' = 'A4 B4 C3 D6'
    '08' = 'A6 B4 C3 D5'
    '09' = 'A5 B8 C3 D4'
    '10' = 'A5 B4 C4 D4 E4'
}
$groups = [ordered]@{}
$next = $null
$checked = 0
$total = 0
$files = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter '*.md')
foreach ($stage in $layout.Keys) {
    $docs = @($files | Where-Object { $_.Name.StartsWith("$stage-") })
    if ($docs.Count -ne 1) { throw "阶段 $stage 必须对应一份计划文档" }
    $doc = $docs[0]
    $row = [regex]::Matches($index, "(?m)^\| \[$stage [^\r\n]+\]\($([regex]::Escape($doc.Name))\) \|[^\r\n]*\| ([^|\r\n]+) \|\r?$")
    if ($row.Count -ne 1) { throw "请核对 README 的 $stage 链接与进度行" }
    $state = $row[0].Groups[1].Value.Trim()
    $allowed = @('待实施','进行中','阻塞','已验收')
    if ($stage -eq '10') { $allowed += '按需' }
    if ($state -notin $allowed) { throw "$stage 状态无效 $state" }

    $content = Get-Content -LiteralPath $doc.FullName -Raw -Encoding utf8
    $sections = [regex]::Split($content, '(?m)(?=^## \d{2}-[A-Z]\s)')
    $expected = $layout[$stage].Split(' ')
    if ($sections.Count -ne $expected.Count + 1 -or $sections[0] -match '(?m)^- \[') {
        throw "$stage 小节缺失、多余或出现无归属的任务"
    }
    $count = 0
    $done = 0
    foreach ($i in 0..($expected.Count - 1)) {
        $section = $sections[$i + 1]
        $name = "$stage-" + $expected[$i].Substring(0,1)
        $size = [int]$expected[$i].Substring(1)
        if ($section -cnotmatch "^## $name\s") { throw "小节顺序有误，应为 $name" }
        foreach ($label in '范围','禁止','验收') {
            if ($section -notmatch "(?m)^> \*\*$label\*\*[ \t　]+\S") { throw "$name 缺少 $label" }
        }

        $evidence = @{}
        foreach ($entry in [regex]::Matches($section, '(?m)^> 验证[^\r\n]*')) {
            $parts = @($entry.Value.Split('|') | ForEach-Object { $_.Trim() })
            if ($parts.Count -ne 5 -or $parts[0] -ne '> 验证' -or
                ($parts -match '^(|[-?…]+|TODO|TBD|待补|未测|未验证|同上|示例)$')) {
                throw "$name 验证记录须包含编号、操作、实测结果和证据位置"
            }
            foreach ($key in $parts[1].Split(',')) {
                $id = $key.Trim()
                if ($evidence.ContainsKey($id)) { throw "$id 验证记录重复" }
                $evidence[$id] = $true
            }
        }
        $items = [regex]::Matches($section, '(?m)^- \[( |x)\] \*\*(\d{2}-[A-Z]\d{2})\*\* [^\r\n]+')
        if ($items.Count -ne $size -or [regex]::Matches($section, '(?m)^\s*[-*] \[').Count -ne $size) {
            throw "$name 应有 $size 个带编号的任务，请核对复选框和编号"
        }
        $pending = @()
        foreach ($j in 0..($size - 1)) {
            $id = $items[$j].Groups[2].Value
            if ($id -cne ('{0}{1:D2}' -f $name, ($j + 1))) { throw "$name 存在错号或重号 $id" }
            $count++
            if ($items[$j].Groups[1].Value -eq 'x') {
                if (-not $evidence.ContainsKey($id)) { throw "$id 已勾选但缺少本节验证记录" }
                $evidence.Remove($id)
                if ($stage -ne '10' -and $next) { throw "$id 提前勾选，前置小节 $next 仍未完成" }
                $done++
            } else { $pending += $id }
        }
        if ($evidence.Count) { throw "$name 记录引用未勾选或不存在的任务 $($evidence.Keys -join ', ')" }
        if ($stage -ne '10' -and !$next -and $pending.Count) { $next = $name }
        $groups[$name] = @{ File = $doc.Name; Pending = $pending; State = $state }
    }
    if (($state -eq '已验收') -ne ($done -eq $count)) { throw "阶段 $stage 的状态与勾选不符 $done/$count" }
    if ($done -gt 0 -and $state -in '待实施','按需') { throw "请同步 $stage 进度状态" }
    if ($stage -ne '10') { $checked += $done; $total += $count }
}

Write-Output "结构与证据引用检查通过。首轮已勾选 $checked/$total，10 专项不自动排入。"
if ($Task) {
    if ($Task -cnotmatch '^(\d{2}-[A-Z])(\d{2})?$') { throw '编号格式应为 00-A 或 00-A01' }
    $groupId = $Matches[1]
    if (!$groups.Contains($groupId)) { throw "未知小节 $groupId" }
    if ($groupId -notlike '10-*' -and $groupId -ne $next) {
        throw "指定小节 $groupId 不在当前进度。首轮下一小节为 $next"
    }
    if ($Task.Length -gt 4 -and $Task -notin $groups[$groupId].Pending) {
        throw "$Task 已勾选或编号不存在"
    }
    if ($groupId -like '10-*') { Write-Output '专项需单独核实用户指定范围及启动条件。' }
} else { $groupId = $next }
if ($groupId) {
    $group = $groups[$groupId]
    $scope = if ($Task.Length -gt 4) { "仅核对 $Task" } else { "未勾选 $($group.Pending -join ', ')" }
    Write-Output "$groupId ($($group.State))  plan/$($group.File)  $scope"
    if ($group.State -eq '阻塞') { Write-Output '先读索引中的阻塞记录，验证恢复条件。' }
} else { Write-Output '首轮勾选已完成。请独立核实实际验收证据。' }
