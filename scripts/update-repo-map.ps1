$root = "C:\Project\okoa_sem"
$outFile = Join-Path $root ".claude\REPO_MAP.md"
$sb = New-Object System.Text.StringBuilder

[void]$sb.AppendLine("# OKOA SEM Verified Codebase Symbol Map")
[void]$sb.AppendLine("Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
[void]$sb.AppendLine("Rule: Use ONLY the exact model, class, file, and method names listed below or verified via read_file.")
[void]$sb.AppendLine("")

# 1. Prisma Schema Models & Enums
$prismaPath = Join-Path $root "apps\api\prisma\schema.prisma"
if (Test-Path $prismaPath) {
  [void]$sb.AppendLine("## Prisma Models & Enums (apps/api/prisma/schema.prisma)")
  $inBlock = $false
  foreach ($line in (Get-Content $prismaPath)) {
    if ($line -match '^\s*(model|enum)\s+(\w+)\s*\{') {
      $inBlock = $true
      [void]$sb.AppendLine("- **$($Matches[1]) $($Matches[2])**")
    } elseif ($inBlock -and $line -match '^\s*\}') {
      $inBlock = $false
    } elseif ($inBlock -and $line -match '^\s*([a-zA-Z_]\w*)\s+([^\s/]+)') {
      [void]$sb.AppendLine("  - ``$($Matches[1])``: ``$($Matches[2])``")
    }
  }
  [void]$sb.AppendLine("")
}

# 2. NestJS Backend Classes & Methods
$apiSrc = Join-Path $root "apps\api\src"
if (Test-Path $apiSrc) {
  [void]$sb.AppendLine("## NestJS Backend Classes & Methods (apps/api/src)")
  Get-ChildItem -Path $apiSrc -Recurse -Filter "*.ts" | Where-Object { $_.Name -notlike "*.spec.ts" } | ForEach-Object {
    $rel = $_.FullName.Substring($root.Length + 1)
    $hits = Select-String -Path $_.FullName -Pattern '^\s*(export\s+(class|interface|enum)|async\s+\w+\s*\(|(public|private|protected)?\s*(async\s+)?[a-zA-Z_]\w*\s*\([^)]*\)\s*(:|\{))' |
      Where-Object { $_.Line -notmatch '^\s*(if|for|while|switch|catch|constructor)\b' }
    if ($hits) {
      [void]$sb.AppendLine("### $rel")
      foreach ($h in $hits) {
        [void]$sb.AppendLine("- ``$($h.Line.Trim())``")
      }
    }
  }
  [void]$sb.AppendLine("")
}

# 3. Flutter Mobile Classes & Methods
$mobileLib = Join-Path $root "apps\mobile\lib"
if (Test-Path $mobileLib) {
  [void]$sb.AppendLine("## Flutter Mobile Classes & Methods (apps/mobile/lib)")
  Get-ChildItem -Path $mobileLib -Recurse -Filter "*.dart" | Where-Object { $_.Name -notlike "*.g.dart" -and $_.Name -notlike "*.freezed.dart" } | ForEach-Object {
    $rel = $_.FullName.Substring($root.Length + 1)
    $hits = Select-String -Path $_.FullName -Pattern '^\s*(abstract\s+class|class|enum)\s+\w+|^\s*(Future<[^>]+>|Stream<[^>]+>|void|bool|int|String)\s+[a-zA-Z_]\w*\s*\('
    if ($hits) {
      [void]$sb.AppendLine("### $rel")
      foreach ($h in $hits) {
        [void]$sb.AppendLine("- ``$($h.Line.Trim())``")
      }
    }
  }
}

$sb.ToString() | Set-Content -LiteralPath $outFile -Encoding UTF8
Write-Host "Generated $outFile ($([math]::Round((Get-Item $outFile).Length / 1KB, 1)) KB)"
