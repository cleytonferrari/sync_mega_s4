# README - Scripts de Backup S3 (Mega S4)

## Objetivo

Este diretório contém os scripts de automação responsáveis por sincronizar arquivos para o armazenamento em nuvem S3 (Mega S4).

A solução é universal: utiliza um único script PowerShell parametrizado para lidar com diretorios, simplificando a implementação e a manutenção.

## Requisitos e Componentes

A execução dos scripts depende da existência e configuração dos seguintes itens no servidor onde o script será executado:

| Componente           | Localização Padrão                           | Função                                                                               |
| -------------------- | -------------------------------------------- | ------------------------------------------------------------------------------------ |
| backup_server.bat    | C:\\ScriptsBackup\\                          | Script de chamada principal. Recebe o nome do servidor como argumento.               |
| backup_server.ps1    | C:\\ScriptsBackup\\                          | Script PowerShell universal que contém toda a lógica de sincronização e notificação. |
| AWS CLI v2           | C:\\Program Files\\Amazon\\AWSCLIV2\\aws.exe | Ferramenta essencial para realizar a sincronização S3.                               |
| SNMP Trap (Net-SNMP) | C:\\usr\\bin\\snmptrap.exe                   | Usado para enviar notificações de SUCESSO/FALHA para o Zabbix.                       |
| Logs                 | C:\\Logs\\                                   | Local onde todos os detalhes de execução são salvos.                                 |

## Instalação e Configuração do AWS CLI

O script depende do executável AWS CLI para interagir com o Mega S4 (que usa o protocolo S3).

### 1. Instalação

-   **Download e Instalação:** Baixe o instalador MSI do site oficial da AWS e siga as instruções para instalar a versão 2 do CLI.
    -   **Referência:** <https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html>

### 2. Configuração (Credenciais)

Após a instalação, é necessário configurar as credenciais para que o AWS CLI possa acessar o Mega S4. O script usa o perfil padrão (default) do AWS CLI.

Execute o comando no prompt de comando:

    aws configure

O sistema solicitará quatro informações:

1.  **AWS Access Key ID:** A chave de acesso do usuário com permissão de S3 (deve ser a chave configurada para o Mega S4).
2.  **AWS Secret Access Key:** A chave secreta correspondente.
3.  **Default region name:** Coloque um valor fictício ou o da AWS (ex: `us-east-1`). **OBS:** O script PowerShell sobrescreve este valor com o endpoint do Mega S4.
4.  **Default output format [None]&#x3A;** `json` (Pode deixar `None` se preferir, mas `json` é o padrão).

## Como Utilizar (Execução)

A execução deve ser feita através do arquivo .bat, passando o nome do servidor alvo como o primeiro (e único) argumento.

### Sintaxe de Execução

backup_server [NOME_DO_DIRETORIO]

### Exemplos de Chamada

| Servidor       | Comando                  | Ações do Script (Caminho Dinâmico)                    |
| -------------- | ------------------------ | ----------------------------------------------------- |
| Servidor SRV06 | backup_server d:\\SEMA   | Sincroniza d:\\SEMA para s3://pmap/Arquivos_SEMA/     |
| Servidor SRV05 | backup_server c:\\SEMSAU | Sincroniza c:\\SEMSAU para s3://pmap/Arquivos_SEMSAU/ |

## Configurações Principais (backup_server.ps1)

O arquivo backup_server.ps1 contém variáveis de configuração globais na Seção 1.

Em caso de alterações na infraestrutura ou nas políticas de backup, ajuste as seguintes variáveis diretamente no script PowerShell:

| Variável            | Descrição                                                                                                                    | Valor Atual                       |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------------- | --------------------------------- |
| $S3Endpoint         | URL do Provedor S3 (Mega S4).                                                                                                | <https://s3.ca-west-1.s4.mega.io> |
| $ZabbixIP           | Endereço IP do Servidor Zabbix para notificação.                                                                             | 192.168.130.10                    |
| $EnableDelete       | Mirroring/Espelhamento. Se true, deleta no S3 o que for deletado na origem.                                                  | true                              |
| $ExcludeDirectories | **Array de Diretórios Ignorados.** Lista de pastas que NÃO devem ser sincronizadas. Para adicionar mais, separe por vírgula. | @('Replica')                      |

## Monitoramento e Logs

### Logs de Execução

-   Todos os detalhes do processo, incluindo arquivos copiados, erros e o comando exato do AWS CLI, são salvos em: C:\\Logs.
-   O nome do arquivo de log inclui o timestamp e o nome do diretorio: sync_[Diretorio]_[AAAA_MM_DD_HH_MM_SS].log

### Notificação Zabbix (SNMP Trap)

-   O script envia um SNMP Trap V1 para o Zabbix ao final de cada execução.
-   **Versão Utilizada:** O executável snmptrap.exe faz parte do pacote **net-snmp-5.5.0-2.x64**. O instalador pode ser encontrado em: <https://sourceforge.net/projects/net-snmp/files/net-snmp%20binaries/5.5-binaries/>
-   Sucesso: Envia o Trap com o código específico 1.
-   Falha (Erro no Sync): Envia o Trap com o código específico 2.

O Zabbix deve estar configurado para receber e processar esses traps, garantindo que a equipe de TI seja notificada sobre o status de cada backup.

Autor: DPTI - Prefeitura de Alto Paraíso RO

Versão: 3.3 (Array de Exclusão Implementado)
