<#
.SYNOPSIS
Sincroniza os backups de uma pasta local especifica para o Mega S4, permitindo a exclusao de multiplas pastas via Array, e notifica o Zabbix via SNMP Trap.

.DESCRIPTION
Versao 3.2. Implementa a limpeza de tela total a cada atualização para garantir que apenas a linha mais recente seja exibida, resolvendo o problema de buffering do console no PS 5.1.

Autor: DPTI - Prefeitura de Alto Paraiso RO
Versao: 3.2 - Limpeza de Tela Total
#>

# ------------------------------------------------------------------------------------------------------
# INICIO: DECLARACAO DE PARAMETROS
# ------------------------------------------------------------------------------------------------------

param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDirectoryPath # Caminho completo da pasta a ser sincronizada (ex: 'D:\Arquivos\SEMA').
)

$ScriptStartTime = Get-Date

# ------------------------------------------------------------------------------------------------------
# 1. CONFIGURACOES FIXAS E CONSTRUCAO DINAMICA DE CAMINHOS
# ------------------------------------------------------------------------------------------------------

# Define a codificacao da console/saida para UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding = [System.Text.Encoding]::UTF8 
$LogEncoding = 'UTF8' 

# --- Caminhos de Origem e Destino (CONSTRUÍDOS COM O PARÂMETRO) ---

if (-not (Test-Path $SourceDirectoryPath)) {
    $FolderName = "DIRETORIO_NAO_ENCONTRADO"
}
else {
    $FolderName = (Get-Item $SourceDirectoryPath).Name
}

$MegaFolderName = "Arquivos_$FolderName"
$SourcePath = $SourceDirectoryPath
$S3Destination = "s3://pmap/$MegaFolderName/" 
$S3Endpoint = 'https://s3.ca-west-1.s4.mega.io'
$AWSCLIPath = 'C:\Program Files\Amazon\AWSCLIV2\aws.exe'
$SNMPTrapPath = 'C:\usr\bin\snmptrap.exe'

# --- Configurações de Log ---
$LogDir = 'C:\Logs'
$Timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$LogFileName = 'sync_' + $FolderName + '_' + $Timestamp + '.log'
$LogFilePath = Join-Path -Path $LogDir -ChildPath $LogFileName

# --- Configurações do SNMP Trap (Constantes) ---
$ZabbixIP = '192.168.130.10'
$SNMPCommunity = 'PMAP'
$OIDEnterprise = '.1.3.6.1.4.1.99999'
$GenericTypeSuccess = 6
$SpecificTypeSuccess = 1
$SpecificTypeFailure = 2
$OIDVarbind = '.1.3.6.1.4.1.99999.1.1.1'

# --- Opções de Sincronização e EXCLUSÃO ---
$EnableDelete = $true 
$DeleteOption = @()    
if ($EnableDelete) {
    $DeleteOption += '--delete' 
}

$ExclusionPatterns = @(
    '*/Thumbs.db',
    '*/desktop.ini',
    '*~*',         
    '*/.*'         
)
$ExcludeOption = @() 

foreach ($pattern in $ExclusionPatterns) {
    $ExcludeOption += @('--exclude', $pattern)
}

# ------------------------------------------------------------------------------------------------------
# 2. INICIALIZACAO E PREPARACAO DO AMBIENTE
# ------------------------------------------------------------------------------------------------------

if (-not (Test-Path $LogDir)) {
    New-Item -Path $LogDir -ItemType Directory | Out-Null
}

# ------------------------------------------------------------------------------------------------------
# 2.1. LIMPEZA DE LOGS ANTIGOS
# ------------------------------------------------------------------------------------------------------

"Iniciando rotina de limpeza de logs. Removendo logs mais antigos que 15 dias..." | Out-File $LogFilePath -Encoding $LogEncoding -Append

try {
    Get-ChildItem -Path $LogDir -Filter "*.log" | 
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-15) } | 
    Remove-Item -Force -ErrorAction Stop
    
    "Limpeza de logs concluida com sucesso." | Out-File $LogFilePath -Encoding $LogEncoding -Append

}
catch {
    "ATENCAO: Falha na limpeza de logs antigos. $($_.Exception.Message)" | Out-File $LogFilePath -Encoding $LogEncoding -Append
}

# ------------------------------------------------------------------------------------------------------
# 2.2. DIAGNOSTICO E VERIFICACOES PRE-SINCRONIZACAO
# ------------------------------------------------------------------------------------------------------

$CurrentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$IsAdmin = ([System.Security.Principal.WindowsPrincipal][System.Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)

if ($IsAdmin) {
    $ElevationStatus = 'SIM (Administrador)'
}
else {
    $ElevationStatus = 'NAO (Usuario Padrao)'
}


$ScriptStartMessage = @"
------------------------------------------------------------
Iniciando sincronizacao para o Mega S4
Data/Hora: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
EXECUTOR: $CurrentUser
ELEVACAO: $ElevationStatus
Origem: $SourcePath
Destino S3: $S3Destination
Pasta no Mega: $MegaFolderName
Opcao --delete ativada: $EnableDelete
Padroes de Exclusao (Arquivos/Diretorios): $($ExclusionPatterns -join ', ')
------------------------------------------------------------
"@
$ScriptStartMessage | Out-File $LogFilePath -Encoding $LogEncoding -Append


if (-not (Test-Path -Path $SourceDirectoryPath -PathType Container)) {
    $ErrorMessage = "ERRO 1000: O caminho de origem '$SourceDirectoryPath' NAO foi encontrado ou NAO e uma pasta. Interrompendo."
    $ErrorMessage | Out-File $LogFilePath -Encoding $LogEncoding -Append
    $SyncExitCode = 1000
    exit $SyncExitCode
}

# ------------------------------------------------------------------------------------------------------
# 3. EXECUCAO DA SINCRONIZACAO COM AWS CLI - VERSAO LIMPEZA DE TELA
# ------------------------------------------------------------------------------------------------------

$env:PYTHONUTF8 = 1

Clear-Host # Limpa a tela antes de iniciar o loop de feedback

# 💥 Exibe a mensagem de inicio após a limpeza de tela
Write-Host "=================================================================" -ForegroundColor Yellow
Write-Host " INICIANDO SINCRONIZACAO - $FolderName" -ForegroundColor Yellow
Write-Host "=================================================================" -ForegroundColor Yellow
Write-Host ""
Write-Host " Processando..."

try {
    $AWSArgs = @(
        's3',
        'sync',
        $SourcePath,
        $S3Destination,
        '--endpoint-url',
        $S3Endpoint,
        '--no-progress',
        '--cli-read-timeout', '0',
        '--cli-connect-timeout', '0'
    )
    
    $AWSArgs += $DeleteOption
    $AWSArgs += $ExcludeOption 
    
    "--- INICIO DA SINCRONIZACAO EM TEMPO REAL ---" | Out-File $LogFilePath -Encoding $LogEncoding -Append

    # Processa a saída do AWS CLI
    & $AWSCLIPath @AWSArgs 2>&1 | Out-String -Stream | ForEach-Object {
        
        $Line = $_.ToString().Trim()
        $Line | Out-File $LogFilePath -Encoding $LogEncoding -Append 
        
        if ($Line -match '^(?<Action>(copy|delete|upload)):(?: \d+\s*)?(?<FileName>.*) to s3') {
            
            $Action = $Matches.Action.ToUpper()
            $FilePath = $Matches.FileName.Trim()
            
            # 💥 Nova lógica: Limpa a tela e exibe o status atual.
            Clear-Host
            Write-Host "=================================================================" -ForegroundColor Yellow
            Write-Host " INICIANDO SINCRONIZACAO - $FolderName" -ForegroundColor Yellow
            Write-Host "=================================================================" -ForegroundColor Yellow
            Write-Host ""
            Write-Host " [ $(Get-Date -Format 'HH:mm:ss') ] Ação: $Action" -ForegroundColor Cyan
            Write-Host " Arquivo: $FilePath" -ForegroundColor Gray
            Write-Host "-----------------------------------------------------------------" -ForegroundColor Gray
        
        }
        elseif ($Line -match '^(download|copy|delete|upload):') {
            # Logica de fallback, apenas limpa e exibe a linha
            Clear-Host
            Write-Host "=================================================================" -ForegroundColor Yellow
            Write-Host " SINCRONIZACAO - $FolderName" -ForegroundColor Yellow
            Write-Host "=================================================================" -ForegroundColor Yellow
            Write-Host ""
            Write-Host " [ $(Get-Date -Format 'HH:mm:ss') ] $Line" -ForegroundColor Gray
        }
    }
    
    $SyncExitCode = $LASTEXITCODE
    
    "--- FIM DA SINCRONIZACAO ---" | Out-File $LogFilePath -Encoding $LogEncoding -Append
    
    # 💥 Limpa a tela no final para mostrar apenas o status final
    Clear-Host

}
catch {
    "ERRO CRITICO NA EXECUCAO DO AWS CLI: $($_.Exception.Message)" | Out-File $LogFilePath -Encoding $LogEncoding -Append
    $SyncExitCode = 9999 
    Clear-Host
}

# ------------------------------------------------------------------------------------------------------
# 4. VERIFICACAO DO RESULTADO E ENVIO DO SNMP TRAP
# ------------------------------------------------------------------------------------------------------

# 4.1. Determina o status e a mensagem de notificação.
if ($SyncExitCode -eq 0) {
    $Message = "SYNC $FolderName ($MegaFolderName) CONCLUIDO no Mega S4"
    $SpecificTypeToSend = $SpecificTypeSuccess
    $StatusMessage = "CONCLUIDA com SUCESSO"
    $Color = "Green"
    "`nSincronizacao da pasta '$FolderName' CONCLUIDA com SUCESSO!" | Out-File $LogFilePath -Encoding $LogEncoding -Append
}
else {
    $Message = "ERRO no SYNC $FolderName (Cod: $SyncExitCode)."
    $SpecificTypeToSend = $SpecificTypeFailure
    $StatusMessage = "FALHA/AVISOS"
    $Color = "Red"
    "`nERRO na sincronizacao da pasta '$FolderName'. Codigo de saida: $SyncExitCode" | Out-File $LogFilePath -Encoding $LogEncoding -Append
}

# 4.2. Envia o Trap SNMP para o monitoramento no Zabbix.
"Enviando SNMP Trap V1 para $ZabbixIP com Community $SNMPCommunity..." | Out-File $LogFilePath -Encoding $LogEncoding -Append

try {
    # Sintaxe do Trap V1 (validada para o cenário de sucesso)
    $SNMPArgs = @(
        '-v', '1',
        '-c', $SNMPCommunity,
        $ZabbixIP,
        $OIDEnterprise,
        '0.0.0.0',              
        $GenericTypeSuccess,
        $SpecificTypeToSend,
        '0',                    
        $OIDVarbind,
        's',                    
        "`"$Message`""          
    )

    & $SNMPTrapPath @SNMPArgs 2>&1 | Out-File $LogFilePath -Encoding $LogEncoding -Append

}
catch {
    "ERRO no envio do SNMP Trap: $($_.Exception.Message)" | Out-File $LogFilePath -Encoding $LogEncoding -Append
}

# ------------------------------------------------------------------------------------------------------
# 5. FINALIZACAO DO SCRIPT
# ------------------------------------------------------------------------------------------------------

$ScriptEndTime = Get-Date
$Duration = $ScriptEndTime - $ScriptStartTime
$DurationFormatted = "Duracao Total: $($Duration.Hours)h $($Duration.Minutes)m $($Duration.Seconds)s"

Remove-Item Env:\PYTHONUTF8 -ErrorAction SilentlyContinue

"`n$DurationFormatted" | Out-File $LogFilePath -Encoding $LogEncoding -Append
"`nFim do script." | Out-File $LogFilePath -Encoding $LogEncoding -Append
"Log gravado em: $LogFilePath" | Out-File $LogFilePath -Encoding $LogEncoding -Append

# 💥 Exibe a mensagem final
Write-Host "=================================================================" -ForegroundColor Yellow
Write-Host " PROCESSAMENTO CONCLUIDO" -ForegroundColor Yellow
Write-Host " Codigo de Saida (ERRORLEVEL): $SyncExitCode" -ForegroundColor Yellow
Write-Host "-----------------------------------------------------------------" -ForegroundColor Gray
Write-Host " STATUS: $StatusMessage. Log gravado em C:\Logs." -ForegroundColor $Color
Write-Host "=================================================================" -ForegroundColor Yellow

exit $SyncExitCode