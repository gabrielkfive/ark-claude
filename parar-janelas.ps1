# Para as abas de cmd que pipocam enquanto o Claude Code trabalha (caso de 04/12/2026 no notebook).
# Causa: Windows Terminal como terminal padrao ignora o windowsHide dos hooks (ruflo, ECC, claude-mem)
# e abre uma aba a cada chamada de ferramenta. Correcao principal: terminal padrao = Console classico.
# Uso (PowerShell normal, nao precisa admin):
#   powershell -ExecutionPolicy Bypass -File parar-janelas.ps1 -Verificar   so mostra o estado
#   powershell -ExecutionPolicy Bypass -File parar-janelas.ps1              aplica
# Desfazer o terminal: Configuracoes do Windows Terminal > Aplicativo de terminal padrao.
param([switch]$Verificar)
$ErrorActionPreference = 'Stop'
function Ok($m) { Write-Host "  [ok] $m" -ForegroundColor Green }
function Ruim($m) { Write-Host "  [!!] $m" -ForegroundColor Red }

$conhost = '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}'
$chave = 'HKCU:\Console\%%Startup'
$settings = Join-Path $env:USERPROFILE '.claude\settings.json'
$homunculus = Join-Path $env:USERPROFILE '.local\share\ecc-homunculus'

function Estado {
  $t = (Get-ItemProperty $chave -ErrorAction SilentlyContinue).DelegationTerminal
  if ($t -eq $conhost) { Ok 'terminal padrao = Console classico' } else { Ruim "terminal padrao = $(if ($t) { $t } else { 'Windows decide (Terminal)' })" }
  if (Test-Path $settings) {
    $j = Get-Content $settings -Raw | ConvertFrom-Json
    if ($j.statusLine -and $j.statusLine.refreshInterval) { Ruim "statusLine refreshInterval = $($j.statusLine.refreshInterval)s" } else { Ok 'statusLine sem refreshInterval' }
    if ($j.env -and $j.env.ECC_DISABLED_HOOKS -match 'observe') { Ok 'ECC observe desligado' } else { Ruim 'ECC observe ligado' }
  } else { Ruim "sem $settings (Claude Code nao instalado?)" }
  if (Test-Path (Join-Path $homunculus 'disabled')) { Ok 'ecc-homunculus\disabled existe' } else { Ruim 'ecc-homunculus\disabled falta' }
}

Write-Host "`n== Antes" -ForegroundColor Yellow
Estado
if ($Verificar) { return }

# 1. Terminal padrao = Console classico (resolve a causa raiz)
New-Item -Path $chave -Force | Out-Null
Set-ItemProperty $chave DelegationConsole $conhost
Set-ItemProperty $chave DelegationTerminal $conhost

# 2. settings.json do Claude Code: barra de status sem refresh de 5s e hook observe do ECC desligado
if (Test-Path $settings) {
  Copy-Item $settings "$settings.bak-parar-janelas-$(Get-Date -Format yyyyMMdd-HHmmss)"
  $j = Get-Content $settings -Raw | ConvertFrom-Json
  if ($j.statusLine -and $j.statusLine.PSObject.Properties['refreshInterval']) { $j.statusLine.PSObject.Properties.Remove('refreshInterval') }
  if (-not $j.PSObject.Properties['env']) { $j | Add-Member -NotePropertyName env -NotePropertyValue ([pscustomobject]@{}) }
  $j.env | Add-Member -NotePropertyName ECC_DISABLED_HOOKS -NotePropertyValue 'pre:observe,post:observe' -Force
  [IO.File]::WriteAllText($settings, ($j | ConvertTo-Json -Depth 50), (New-Object Text.UTF8Encoding $false))
  Get-Content $settings -Raw | ConvertFrom-Json | Out-Null  # falha aqui se o JSON ficou invalido
}

# 3. Chave de desligar do continuous-learning do ECC (vale na hora, sem reiniciar sessao)
New-Item -ItemType Directory -Force $homunculus | Out-Null
Set-Content (Join-Path $homunculus 'disabled') 'desligado pelo parar-janelas.ps1' -Encoding utf8

Write-Host "`n== Depois" -ForegroundColor Yellow
Estado
Write-Host "`nFeche e abra as sessoes do Claude Code que ja estavam abertas." -ForegroundColor Cyan
