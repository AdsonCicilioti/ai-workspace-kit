# Instala o ai-workspace nas ferramentas de IA desta maquina (Windows).
# Uso: powershell -ExecutionPolicy Bypass -File scripts\install.ps1 [-Force]   (pode rodar de novo sempre que quiser)
#
# Convive com outras ferramentas:
# - Em CLAUDE.md / AGENTS.md so mexe no bloco <!-- ai-workspace:begin/end -->; o resto do arquivo e preservado.
# - Se o bloco tiver sido editado fora do repositorio, para e mostra a diferenca em vez de sobrescrever.
#   -Force sobrescreve mesmo assim (com backup).
# - Em ~/.claude/{skills,agents,commands} so cria links para os itens do repositorio; o que for de terceiros fica intacto.
# Pastas usam junction (sem administrador). Arquivos soltos em agents/commands pedem o Modo de Desenvolvedor.

param([switch]$Force)

$ErrorActionPreference = 'Stop'
$script:Drift = $false

$RepoDir  = Split-Path -Parent $PSScriptRoot
$Stamp    = Get-Date -Format 'yyyyMMdd-HHmmss'
$Begin    = '<!-- ai-workspace:begin -->'
$End      = '<!-- ai-workspace:end -->'
$V1Marker = '<!-- gerado por ai-workspace/scripts/install -->'
$Utf8 = New-Object Text.UTF8Encoding $false

if ($RepoDir.StartsWith("$HOME\", [StringComparison]::OrdinalIgnoreCase)) {
    $RepoRef = '~/' + $RepoDir.Substring($HOME.Length + 1).Replace('\', '/')
} else {
    $RepoRef = $RepoDir.Replace('\', '/')
}

function Read-Text([string]$Path) {
    if (Test-Path -LiteralPath $Path) { return [IO.File]::ReadAllText($Path).Replace("`r`n", "`n") }
    return ''
}

# Nome livre para um backup (nunca sobrescreve um backup anterior)
function Get-BackupPath([string]$Path) {
    $P = "$Path.backup-$Stamp"
    $N = 2
    while (Test-Path -LiteralPath $P) { $P = "$Path.backup-$Stamp-$N"; $N++ }
    return $P
}

function Get-TextHash([string]$Text) {
    $Sha = [Security.Cryptography.SHA256]::Create()
    return (($Sha.ComputeHash($Utf8.GetBytes($Text)) | ForEach-Object { $_.ToString('x2') }) -join '')
}

# Linhas de dentro do bloco ai-workspace ($null se nao houver bloco)
function Get-BlockLines([string]$Text) {
    $Lines = New-Object System.Collections.Generic.List[string]
    $Inside = $false
    $Found = $false
    foreach ($Line in $Text.Split("`n")) {
        $T = $Line.TrimEnd()
        if ($T -ceq $End) { $Inside = $false; continue }
        if ($Inside) { $Lines.Add($Line.TrimEnd("`r")) }
        if ($T -ceq $Begin) { $Inside = $true; $Found = $true }
    }
    if (-not $Found) { return $null }
    return ,$Lines.ToArray()
}

# Remove um bloco <!-- nome:begin --> ... <!-- nome:end --> do texto
function Remove-Block([string]$Text, [string]$Name) {
    $B = "<!-- ${Name}:begin -->"
    $E = "<!-- ${Name}:end -->"
    $Out = New-Object System.Collections.Generic.List[string]
    $Skip = $false
    foreach ($Line in $Text.Split("`n")) {
        $T = $Line.TrimEnd()
        if ($T -ceq $B) { $Skip = $true; continue }
        if ($T -ceq $E) { $Skip = $false; continue }
        if (-not $Skip) { $Out.Add($Line) }
    }
    return ($Out -join "`n")
}

# Grava o bloco ai-workspace no topo de um arquivo de instrucoes, preservando o resto
function Write-Instructions([string]$File, [string]$Body, [string[]]$AlsoRemove = @()) {
    $Item = Get-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue
    $Current = ''
    if ($Item -and $Item.LinkType) {
        # Instalacao antiga: o arquivo era um link para o repositorio. Remove so o link.
        $Item.Delete()
        Write-Host "removido  link antigo $File"
        $Item = $null
    } elseif ($Item) {
        $Current = Read-Text $File
    }

    $Body = $Body.Trim()

    # Protecao: se alguem editou o bloco depois da ultima instalacao, nao sobrescreve
    $OldLines = Get-BlockLines $Current
    if ($OldLines -and $OldLines.Count -gt 0 -and -not $Force -and
        $OldLines[0] -match '^<!-- ai-workspace:hash=([0-9a-f]+) -->$') {
        $Recorded = $Matches[1]
        $EditedLines = @($OldLines | Select-Object -Skip 1)
        $EditedBody = $EditedLines -join "`n"
        if ((Get-TextHash ($EditedBody + "`n")) -ne $Recorded) {
            Write-Host "PARADO    $File" -ForegroundColor Yellow
            Write-Host "          O bloco ai-workspace foi editado fora do repositorio (por voce ou por outra ferramenta)."
            Write-Host "          Nada foi sobrescrito. Diferencas (- repositorio / + editado no arquivo):"
            Compare-Object -CaseSensitive @($Body.Split("`n")) $EditedLines | ForEach-Object {
                $Mark = if ($_.SideIndicator -eq '=>') { '+' } else { '-' }
                Write-Host "          $Mark $($_.InputObject)"
            }
            Write-Host "          Leve o que vale a pena para o repositorio e rode de novo com -Force."
            $script:Drift = $true
            return
        }
    }

    $Rest = $Current
    if ($Rest.StartsWith($V1Marker)) { $Rest = '' }
    foreach ($Name in (@('ai-workspace') + $AlsoRemove)) { $Rest = Remove-Block $Rest $Name }
    $Rest = $Rest.Trim()

    $Hash = Get-TextHash ($Body + "`n")
    $New = "$Begin`n<!-- ai-workspace:hash=$Hash -->`n$Body`n$End`n"
    if ($Rest) { $New += "`n$Rest`n" }

    if ($Current -ceq $New) {
        Write-Host "ok        $File"
        return
    }
    if ($Item) {
        $Bk = Get-BackupPath $File
        Copy-Item -LiteralPath $File $Bk
        Write-Host "backup    $File -> $(Split-Path -Leaf $Bk)"
    }
    [IO.File]::WriteAllText($File, $New, $Utf8)
    Write-Host "atualizado $File"
}

function Remove-Link([string]$Path) {
    # Apaga so o link, nunca o conteudo para onde ele aponta
    $Item = Get-Item -LiteralPath $Path -Force
    if ($Item.PSIsContainer) { cmd /c rmdir "$Path" | Out-Null } else { $Item.Delete() }
}

function Link-Item([string]$Src, [string]$Dst) {
    $IsDir = (Get-Item -LiteralPath $Src).PSIsContainer
    $Existing = Get-Item -LiteralPath $Dst -Force -ErrorAction SilentlyContinue

    if ($Existing -and $Existing.LinkType -and (@($Existing.Target) -contains $Src)) {
        Write-Host "ok        $Dst"
        return
    }
    $Backup = $null
    if ($Existing) {
        $Backup = Get-BackupPath $Dst
        Rename-Item -LiteralPath $Dst -NewName (Split-Path -Leaf $Backup)
        Write-Host "backup    $Dst -> $(Split-Path -Leaf $Backup)"
    }

    try {
        if ($IsDir) {
            New-Item -ItemType Junction -Path $Dst -Target $Src | Out-Null
        } else {
            New-Item -ItemType SymbolicLink -Path $Dst -Target $Src | Out-Null
        }
    } catch {
        Write-Host "AVISO: nao foi possivel criar o link $Dst." -ForegroundColor Yellow
        Write-Host "       Ative o Modo de Desenvolvedor (Configuracoes > Sistema > Para desenvolvedores) e rode de novo."
        if ($Backup) {
            Rename-Item -LiteralPath $Backup -NewName (Split-Path -Leaf $Dst)
            Write-Host "       O original foi restaurado."
        }
        return
    }
    Write-Host "ligado    $Dst"
}

# Liga cada item de SrcDir dentro de ~/.claude/<nome>, que continua uma pasta normal
function Setup-Dir([string]$Name, [string]$SrcDir) {
    $Dst = Join-Path $ClaudeDir $Name
    $Item = Get-Item -LiteralPath $Dst -Force -ErrorAction SilentlyContinue

    if ($Item -and $Item.LinkType) {
        # Instalacao antiga: a pasta inteira era um link. Remove o link e devolve o backup mais recente.
        Remove-Link $Dst
        Write-Host "removido  link antigo $Dst"
        $Latest = Get-ChildItem -LiteralPath $ClaudeDir -Directory -Force |
            Where-Object { $_.Name -like "$Name.backup-*" } |
            Sort-Object Name | Select-Object -Last 1
        if ($Latest) {
            Rename-Item -LiteralPath $Latest.FullName -NewName $Name
            Write-Host "restaurado $Dst (de $($Latest.Name))"
        }
    }
    New-Item -ItemType Directory -Force -Path $Dst | Out-Null

    # Limpa links que apontavam para itens apagados do repositorio
    foreach ($Child in (Get-ChildItem -LiteralPath $Dst -Force)) {
        if (-not $Child.LinkType) { continue }
        $Target = @($Child.Target)[0]
        if ($Target -and $Target.StartsWith($RepoDir, [StringComparison]::OrdinalIgnoreCase) -and -not (Test-Path -LiteralPath $Target)) {
            Remove-Link $Child.FullName
            Write-Host "removido  $($Child.FullName) (nao existe mais no repositorio)"
        }
    }

    foreach ($Src in (Get-ChildItem -LiteralPath $SrcDir -Force)) {
        if (@('README.md', '.gitkeep') -contains $Src.Name) { continue }
        Link-Item $Src.FullName (Join-Path $Dst $Src.Name)
    }
}

function Get-SkillsIndex {
    $Lines = New-Object System.Collections.Generic.List[string]
    foreach ($Dir in (Get-ChildItem -LiteralPath (Join-Path $RepoDir 'skills') -Directory)) {
        $File = Join-Path $Dir.FullName 'SKILL.md'
        if (-not (Test-Path -LiteralPath $File)) { continue }
        $Desc = ''
        foreach ($Line in (Read-Text $File).Split("`n")) {
            if ($Line -match '^description:\s*(.+)$') { $Desc = $Matches[1].Trim(); break }
        }
        $Lines.Add("- ``$($Dir.Name)``: $Desc")
        $Lines.Add("  Arquivo: $File")
    }
    return ($Lines -join "`n")
}

# ---------- Claude Code ----------
$ClaudeDir = Join-Path $HOME '.claude'
New-Item -ItemType Directory -Force -Path $ClaudeDir | Out-Null

$ClaudeBody = @(
    "<!-- Nao edite este bloco: edite os arquivos do repositorio $RepoRef -->"
    "@$RepoRef/AGENTS.md"
    "@$RepoRef/context/sobre-mim.md"
    "@$RepoRef/adapters/claude/CLAUDE.md"
    "@~/.claude/local.md"
) -join "`n"
Write-Instructions (Join-Path $ClaudeDir 'CLAUDE.md') $ClaudeBody

Setup-Dir 'agents'   (Join-Path $RepoDir 'adapters\claude\agents')
Setup-Dir 'commands' (Join-Path $RepoDir 'adapters\claude\commands')
Setup-Dir 'skills'   (Join-Path $RepoDir 'skills')
# Skills de terceiros no estado "ativa" (geradas por scripts/terceiros.mjs; ver terceiros/README.md)
$Ativas = Join-Path $RepoDir 'terceiros\ativas'
if (Test-Path -LiteralPath $Ativas) { Setup-Dir 'skills' $Ativas }

$LocalMd = Join-Path $ClaudeDir 'local.md'
if (-not (Test-Path -LiteralPath $LocalMd)) {
    Copy-Item (Join-Path $RepoDir 'local.md.example') $LocalMd
    Write-Host "criado    $LocalMd (edite com os dados desta maquina)"
}

# Plugins (adapters/claude/plugins.json) e MCPs (mcp/servers.json): instala o que falta, nunca remove nada.
# Cada sistema baixa a propria copia pelo CLI, com os caminhos certos. Segredos vem de variaveis de ambiente
# e vao pelo stdin do `claude mcp add-json` (nunca por argumento).
function Sync-ClaudeExtras {
    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
        Write-Host "pulado    plugins/MCPs (claude nao esta no PATH)"
        return
    }
    $Wanted = Read-Text (Join-Path $RepoDir 'adapters\claude\plugins.json') | ConvertFrom-Json
    $WantedIds = @($Wanted.plugins)
    $Known = @(claude plugin marketplace list --json | Out-String | ConvertFrom-Json | ForEach-Object { $_.name })
    $Installed = @(claude plugin list --json | Out-String | ConvertFrom-Json | ForEach-Object { $_.id })
    if ($LASTEXITCODE -ne 0) {
        Write-Host "pulado    plugins (falha ao listar pelo CLI)"
    } else {
        foreach ($M in $Wanted.marketplaces.PSObject.Properties) {
            if ($Known -contains $M.Name) { Write-Host "ok        marketplace $($M.Name)"; continue }
            claude plugin marketplace add $M.Value | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-Host "adicionado marketplace $($M.Name)" } else { Write-Host "FALHOU    marketplace $($M.Name)" -ForegroundColor Yellow }
        }
        foreach ($Id in $WantedIds) {
            if ($Installed -contains $Id) { Write-Host "ok        plugin $Id"; continue }
            claude plugin install $Id --scope user | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-Host "instalado plugin $Id" } else { Write-Host "FALHOU    plugin $Id" -ForegroundColor Yellow }
        }
        # @builtin vem do app e @synced da conta claude.ai: aparecem sozinhos nos dois lados
        foreach ($Id in ($Installed | Where-Object { $WantedIds -notcontains $_ -and $_ -notmatch '@(builtin|synced)$' } | Sort-Object)) {
            Write-Host "fora do repo  plugin $Id (adicione em adapters/claude/plugins.json se quiser nos dois lados)"
        }
    }

    $Servers = Read-Text (Join-Path $RepoDir 'mcp\servers.json') | ConvertFrom-Json
    $ServerNames = @($Servers.PSObject.Properties | ForEach-Object { $_.Name })
    $Registered = @()
    $ClaudeJson = Join-Path $HOME '.claude.json'
    if (Test-Path -LiteralPath $ClaudeJson) {
        $Cfg = Read-Text $ClaudeJson | ConvertFrom-Json
        if ($Cfg.mcpServers) { $Registered = @($Cfg.mcpServers.PSObject.Properties | ForEach-Object { $_.Name }) }
    }
    foreach ($S in $Servers.PSObject.Properties) {
        if ($Registered -contains $S.Name) { Write-Host "ok        mcp $($S.Name)"; continue }
        # O CLI recusa `add-json -` dentro de uma sessao do Claude Code (o prompt de permissao nao mostraria o servidor)
        if ($env:CLAUDECODE) { Write-Host "pulado    mcp $($S.Name) (rode o instalador num terminal, fora do Claude Code)"; continue }
        $Text = $S.Value | ConvertTo-Json -Depth 10 -Compress
        $Vars = @([regex]::Matches($Text, '\$\{(\w+)\}') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        $Missing = @($Vars | Where-Object { -not [Environment]::GetEnvironmentVariable($_) })
        if ($Missing.Count -gt 0) { Write-Host "pulado    mcp $($S.Name) (defina $($Missing -join ', ') e rode de novo)"; continue }
        foreach ($V in $Vars) {
            $Json = ConvertTo-Json ([Environment]::GetEnvironmentVariable($V))
            $Escaped = $Json.Substring(1, $Json.Length - 2)
            $Text = $Text.Replace("`${$V}", $Escaped)
        }
        $Text | claude mcp add-json --scope user $S.Name - | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Host "cadastrado mcp $($S.Name)" } else { Write-Host "FALHOU    mcp $($S.Name)" -ForegroundColor Yellow }
    }
    foreach ($N in ($Registered | Where-Object { $ServerNames -notcontains $_ } | Sort-Object)) {
        Write-Host "fora do repo  mcp $N (adicione em mcp/servers.json se quiser nos dois lados)"
    }
}
try { Sync-ClaudeExtras } catch {
    Write-Host "AVISO     a sincronizacao de plugins/MCPs falhou: $($_.Exception.Message); o resto continua" -ForegroundColor Yellow
}

# ---------- Codex (so se estiver instalado) ----------
# O Codex nao tem import: o conteudo e copiado para o bloco. Rode o instalador de novo depois de mudar o repositorio.
$CodexDir = Join-Path $HOME '.codex'
if (Test-Path -LiteralPath $CodexDir) {
    $CodexBody = @(
        "<!-- Gerado a partir de $RepoDir. Edite o repositorio e rode o instalador de novo. -->"
        (Read-Text (Join-Path $RepoDir 'AGENTS.md')).Trim()
        (Read-Text (Join-Path $RepoDir 'context\sobre-mim.md')).Trim()
        (Read-Text (Join-Path $RepoDir 'adapters\codex\AGENTS.md')).Trim()
        "## Skills do ai-workspace`nAntes de agir num destes assuntos, leia o SKILL.md correspondente:`n$(Get-SkillsIndex)"
    ) -join "`n`n"
    Write-Instructions (Join-Path $CodexDir 'AGENTS.md') $CodexBody
} else {
    Write-Host "pulado    Codex ($CodexDir nao existe)"
}

Write-Host ""
if ($script:Drift) {
    Write-Host "ATENCAO: algum arquivo ficou PARADO (veja acima). O resto foi instalado. Repositorio: $RepoDir" -ForegroundColor Yellow
    exit 1
}
Write-Host "Pronto. Repositorio: $RepoDir"
