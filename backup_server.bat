@echo off
:: Nome do Script: backup_server.bat
:: Uso: backup_server [CAMINHO_DA_PASTA] (Ex: backup_server D:\Arquivos\SEMA)
:: ---------------------------------------------------------------------

set SOURCE_PATH=%~1

:: 1. Verificacao de Argumento
if "%SOURCE_PATH%"=="" (
    echo.
    echo ERRO: O caminho da pasta de origem deve ser fornecido como argumento.
    echo Exemplo de uso: backup_server "D:\Arquivos\SEMA"
    echo.
    goto :fim
)

cls

:: 2. Mensagem de Inicio
echo =================================================================
echo        INICIANDO SCRIPT DE SINCRONIZACAO DE BACKUP (%SOURCE_PATH%)
echo =================================================================
echo.
echo      Aguarde... O processo esta sendo executado.
echo.
echo      Verifique o log para confirmacao e detalhes em:
echo      C:\Logs
echo.
echo =================================================================
echo.

:: 3. Execucao do PowerShell
:: ATENCAO: O parametro no PowerShell e -SourceDirectoryPath
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "D:\ScriptsBackup\backup_server.ps1" -SourceDirectoryPath "%SOURCE_PATH%"

:: 4. Captura e Relato do Codigo de Saida (ERRORLEVEL)
set SYNC_EXIT_CODE=%ERRORLEVEL%

echo.
echo =================================================================
echo        PROCESSAMENTO CONCLUIDO
echo        Codigo de Saida (ERRORLEVEL): %SYNC_EXIT_CODE%
echo -----------------------------------------------------------------
if "%SYNC_EXIT_CODE%"=="0" (
    echo        STATUS: SUCESSO. Arquivos sincronizados.
) else (
    echo        STATUS: FALHA/AVISOS. VERIFIQUE O LOG em C:\Logs.
)
echo =================================================================
echo.

:fim
:: Garante que o .bat retorne o codigo de saida do PowerShell
exit /b %SYNC_EXIT_CODE%