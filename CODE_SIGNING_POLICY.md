# Política de assinatura de código / Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

## O que é assinado / What is signed

Só o `LimpaPC.exe` publicado nas [Releases](../../releases) deste repositório. Ele é gerado pelo GitHub Actions (`.github/workflows/release.yml`) a partir do código deste repositório, sem nenhum passo manual, e leva dentro dele apenas os arquivos deste repositório (`LimpezaPC.ps1`, `LimpezaPC-Core.ps1`, `LimpezaPC-Admin.ps1`, `LimpezaPC-Wpd.cs` e o ícone em `assets/`).

Only `LimpaPC.exe` published in this repository's Releases is signed. It is built by GitHub Actions from this repository's source with no manual steps, and it only contains files from this repository.

## Papéis / Roles

- Autores e revisores / Committers and reviewers: [mkrosz](https://github.com/mkrosz)
- Aprovadores / Approvers: [mkrosz](https://github.com/mkrosz)

Cada pedido de assinatura é aprovado manualmente na SignPath. Todos os membros usam autenticação em dois fatores no GitHub e na SignPath.

Every signing request is approved manually in SignPath. All members use multi-factor authentication on GitHub and SignPath.

## Privacidade / Privacy

Este programa não envia nenhuma informação para outros computadores ou serviços na internet, a menos que o usuário peça. Ele só lê e apaga arquivos no próprio computador e nos dispositivos conectados a ele (pendrive, HD externo, pasta de rede, celular), e só o que o usuário escolher.

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.
