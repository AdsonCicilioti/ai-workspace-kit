# MCPs

Lista dos servidores MCP, sem chaves. As chaves ficam em variáveis de ambiente, nunca aqui.

| Nome | URL | Para quê | Chave (variável) |
|---|---|---|---|
| `context7` | `https://mcp.context7.com/mcp` | Documentação de bibliotecas | `CONTEXT7_API_KEY` |

O instalador cadastra no Claude Code, em escopo user, os servidores de `servers.json`. `${VAR}` é trocado pelo valor
da variável de ambiente na hora da instalação; se ela não estiver definida, o servidor é pulado.

Defina as chaves só na sessão do terminal e rode o instalador fora do Claude Code:

- bash: `read -rs CONTEXT7_API_KEY && export CONTEXT7_API_KEY && bash scripts/install.sh`
- fish: `read -s -x CONTEXT7_API_KEY; bash scripts/install.sh`
- PowerShell: `$env:CONTEXT7_API_KEY = [Net.NetworkCredential]::new('', (Read-Host -AsSecureString)).Password` e depois `scripts\install.ps1`

Servidores que só existem num sistema (por exemplo, um executável do Windows) ficam fora do `servers.json`.
