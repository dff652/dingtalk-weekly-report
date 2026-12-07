# SPDX-License-Identifier: Apache-2.0
# Windows: 安装技能到 Claude / Codex / Agents / Antigravity 目录
# 用法:
#   .\install.ps1
#   .\install.ps1 -Link -Force
#   .\install.ps1 -CodexOnly
#   .\install.ps1 -AntigravityOnly
param(
  [switch]$Link,
  [switch]$Force,
  [switch]$ClaudeOnly,
  [switch]$CodexOnly,
  [switch]$AgentsOnly,
  [switch]$AntigravityOnly
)

$ErrorActionPreference = "Stop"
$Src = $PSScriptRoot
$Name = "dingtalk-weekly-report"
$OldName = "weekly-report"

if (-not (Test-Path (Join-Path $Src "SKILL.md"))) {
  Write-Error "找不到 SKILL.md，请在技能包目录运行本脚本"
}

$DoClaude = $true; $DoCodex = $true; $DoAgents = $true; $DoAntigravity = $true
if ($ClaudeOnly)      { $DoCodex = $false; $DoAgents = $false; $DoAntigravity = $false }
if ($CodexOnly)       { $DoClaude = $false; $DoAgents = $false; $DoAntigravity = $false }
if ($AgentsOnly)      { $DoClaude = $false; $DoCodex = $false; $DoAntigravity = $false }
if ($AntigravityOnly) { $DoClaude = $false; $DoCodex = $false; $DoAgents = $false }

function Remove-Old($Path) {
  if (Test-Path $Path) {
    Write-Host "⚠ 移除旧技能名: $Path"
    Remove-Item -Recurse -Force $Path
  }
}

function Install-To($Dest, $Label) {
  $Parent = Split-Path $Dest -Parent
  New-Item -ItemType Directory -Force -Path $Parent | Out-Null

  $SrcFull = (Resolve-Path $Src).Path
  if ((Test-Path $Dest) -and -not (Get-Item $Dest).LinkType) {
    $DestFull = (Resolve-Path $Dest).Path
    if ($DestFull -eq $SrcFull) {
      Write-Host "✅ [$Label] 已在安装位置: $Dest"
      return
    }
  }

  if (Test-Path $Dest) {
    $item = Get-Item $Dest -Force
    if ($item.LinkType) {
      $target = $item.Target
      if ($target -is [array]) { $target = $target[0] }
      if ($Link -and ($target -eq $SrcFull -or $target -eq $Src)) {
        Write-Host "✅ [$Label] 软链已对齐: $Dest"
        return
      }
      if (-not $Force) {
        Write-Error "[$Label] 已存在: $Dest 。加 -Force 覆盖，或 -Link -Force"
      }
      Remove-Item -Force $Dest
    } else {
      if (-not $Force) {
        Write-Error "[$Label] 已存在目录: $Dest 。加 -Force 升级"
      }
      Remove-Item -Recurse -Force $Dest
    }
  }

  if ($Link) {
    New-Item -ItemType SymbolicLink -Path $Dest -Target $SrcFull | Out-Null
    Write-Host "✅ [$Label] 已软链: $Dest -> $SrcFull"
  } else {
    Copy-Item -Recurse $Src $Dest
    Write-Host "✅ [$Label] 已安装: $Dest"
  }
}

if ($DoClaude) {
  Remove-Old (Join-Path $env:USERPROFILE ".claude\skills\$OldName")
  Install-To (Join-Path $env:USERPROFILE ".claude\skills\$Name") "Claude"
}

if ($DoCodex) {
  $CodexHome = Join-Path $env:USERPROFILE ".codex"
  if ((Test-Path $CodexHome) -or $CodexOnly) {
    New-Item -ItemType Directory -Force -Path (Join-Path $CodexHome "skills") | Out-Null
    Remove-Old (Join-Path $CodexHome "skills\$OldName")
    $PromptOld = Join-Path $CodexHome "prompts\$OldName.md"
    $PromptNew = Join-Path $CodexHome "prompts\$Name.md"
    if (Test-Path $PromptOld) { Remove-Item -Force $PromptOld; Write-Host "⚠ 移除旧 Codex prompt: $PromptOld" }
    if (Test-Path $PromptNew) { Remove-Item -Force $PromptNew; Write-Host "⚠ 移除过时 Codex prompt 桥接: $PromptNew" }
    Install-To (Join-Path $CodexHome "skills\$Name") "Codex"
  } else {
    Write-Host "ℹ 未检测到 ~/.codex，跳过 Codex skills"
  }
}

if ($DoAgents) {
  $Agents = Join-Path $env:USERPROFILE ".agents"
  if (Test-Path $Agents) {
    New-Item -ItemType Directory -Force -Path (Join-Path $Agents "skills") | Out-Null
    Remove-Old (Join-Path $Agents "skills\$OldName")
    Install-To (Join-Path $Agents "skills\$Name") "Agents"
  }
}

if ($DoAntigravity) {
  $GeminiConfig = Join-Path $env:USERPROFILE ".gemini\config"
  if ((Test-Path $GeminiConfig) -or $AntigravityOnly) {
    $PluginRoot = Join-Path $GeminiConfig "plugins\$Name"
    New-Item -ItemType Directory -Force -Path (Join-Path $PluginRoot "skills") | Out-Null
    Remove-Old (Join-Path $PluginRoot "skills\$OldName")
    Install-To (Join-Path $PluginRoot "skills\$Name") "Antigravity"
    $Version = "0.0.0"
    $VersionFile = Join-Path $Src "VERSION"
    if (Test-Path $VersionFile) { $Version = (Get-Content -Raw $VersionFile).Trim() }
    $Manifest = [ordered]@{
      name = $Name
      displayName = "钉钉报工周报"
      version = $Version
      description = "每周钉钉报工周报半自动流程：从项目工作日志抽取并审核周报内容，生成 Excel 附件并写入氚云草稿（只落草稿、不自动提交）。"
      repository = "https://github.com/dff652/dingtalk-weekly-report"
      suggestedPrompts = @(
        "检查本周钉钉报工周报的配置、登录态和准备进度",
        "整理本周项目工作日志并生成钉钉报工周报审核稿",
        "按已审核的周报 JSON 生成附件并暂存到氚云草稿"
      )
    } | ConvertTo-Json -Depth 4
    Set-Content -Path (Join-Path $PluginRoot "plugin.json") -Value $Manifest -Encoding UTF8
    Write-Host "✅ [Antigravity] 已写入插件清单: $(Join-Path $PluginRoot 'plugin.json')"
  } else {
    Write-Host "ℹ 未检测到 ~/.gemini/config，跳过 Antigravity 插件（需要时: .\install.ps1 -AntigravityOnly -Force）"
  }
}

Write-Host ""
Write-Host "下一步:"
Write-Host "  1) 首次安装才运行 .\bootstrap.ps1"
Write-Host "     更新 Skill 不重装环境；排查运行 .\bootstrap.ps1 -Diagnose"
Write-Host "  2) 配置: AI 首次调用会主动询问；本机可运行 & `$WORK\.venv\Scripts\python.exe .\scripts\configure.py --guided"
Write-Host "  3) Claude 运行 /dingtalk-weekly-report；Codex 运行 `$dingtalk-weekly-report 或从 /skills 选择；Antigravity 在插件页确认已启用后直接调用"
Write-Host "     首次登录首选 --login-web（127.0.0.1；远程使用端口转发），只能看文件时用 --login"
