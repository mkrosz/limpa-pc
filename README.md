<p align="center">
  <img src="assets/icone.png" width="96" alt="Ícone do Limpa PC">
</p>

<h1 align="center">Limpa PC</h1>

<p align="center">
  Libera espaço no Windows, em pendrives, HDs/SSDs externos, pastas de rede e no celular.<br>
  Você vê tudo item por item e só sai o que você marcar. Feito só com código: <b>sem IA</b>.
</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇ Baixar o LimpaPC.exe</b></a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/04-itens-escuro.png">
  <img src="docs/prints/04-itens.png" alt="Lista de itens encontrados">
</picture>

> Os prints usam **dados de exemplo**: nenhum arquivo, aparelho ou app real aparece neles. No GitHub, eles seguem o tema claro ou escuro do seu navegador.

---

## Sumário

- [O que ele faz](#o-que-ele-faz)
- [Baixar e abrir](#baixar-e-abrir)
- [Como usar, passo a passo](#como-usar-passo-a-passo)
- [O que ele procura no PC](#o-que-ele-procura-no-pc)
- [Pendrive, HD externo e pasta de rede](#pendrive-hd-externo-e-pasta-de-rede)
- [Celular](#celular)
- [Aplicativos do celular (Depuração USB)](#aplicativos-do-celular-depuração-usb)
- [Leitura em segundo plano](#leitura-em-segundo-plano)
- [Data da última alteração](#data-da-última-alteração)
- [Pastas vazias](#pastas-vazias)
- [Regras de segurança](#regras-de-segurança)
- [Todas as telas](#todas-as-telas)
- [Para desenvolvedores](#para-desenvolvedores)
- [Assinatura de código](#assinatura-de-código)
- [Licença](#licença)

---

## O que ele faz

- **Avalia** o PC (ou o dispositivo escolhido) e mostra quanto espaço dá para liberar, separado por categoria.
- **Lista item por item**, com tamanho, onde está e a data da última alteração. Você marca o que quer apagar.
- **Limpa só o que você marcou**, depois de confirmar. Itens que precisam de administrador são avisados antes.
- **Funciona em outros dispositivos**: pendrive, cartão SD, HD/SSD externo, pasta de rede e celular/tablet Android ligado no cabo.
- **Desinstala apps do celular** pelo PC, mostrando o espaço de cada um e a última vez que foi usado.
- **Lê os dispositivos em segundo plano**: quando você clica em Avaliar, o resultado normalmente já está pronto.
- **Apaga as pastas que ficam vazias** depois da limpeza.
- **Guarda o histórico** de tudo que foi liberado.
- Tema **claro e escuro** (a escolha fica salva).

Não precisa instalar nada além dele: usa o PowerShell e o WPF, que já vêm no Windows 10 e 11.

---

## Baixar e abrir

1. Vá em [**Releases**](../../releases/latest) e baixe o **`LimpaPC.exe`**.
2. Abra o arquivo. Na primeira vez ele copia o app para `%LOCALAPPDATA%\LimpezaPC\app` e cria o atalho **Limpa PC** no Menu Iniciar.

Se o Windows mostrar a tela azul **"O Windows protegeu o computador"**, clique em **Mais informações → Executar assim mesmo**. Isso acontece com programas novos até eles ganharem reputação (veja [Assinatura de código](#assinatura-de-código)).

**Sem o `.exe`:** baixe o `LimpaPC.zip`, extraia, clique com o botão direito em `instalar.ps1` → **Executar com PowerShell**. Ele cria o atalho na Área de Trabalho e no Menu Iniciar. Se mudar a pasta de lugar, rode o `instalar.ps1` de novo.

A janela abre maximizada. Dá para arrastar pela barra de cima, redimensionar pelas bordas e trocar o tema no botão da lua/sol.

---

## Como usar, passo a passo

### 1. Painel

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/01-painel-escuro.png">
  <img src="docs/prints/01-painel.png" alt="Painel">
</picture>

No topo fica o **dispositivo escolhido** (clique nele para trocar). À direita aparecem:

- **Espaço livre**: quanto sobra e quanto do disco está em uso.
- **Encontrado para remover**: uma prévia rápida (temporários, caches, relatórios e Lixeira).
- **Selecionado para limpar**: o que viria marcado.
- **Liberados na última limpeza**.

### 2. Avaliar agora

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/02-avaliando-escuro.png">
  <img src="docs/prints/02-avaliando.png" alt="Avaliando">
</picture>

Uma animação mostra o que ele está olhando no momento. Enquanto avalia ou limpa, **o computador não entra em suspensão** (aviso "O computador vai ficar ligado até terminar").

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/03-avaliado-escuro.png">
  <img src="docs/prints/03-avaliado.png" alt="Avaliação concluída">
</picture>

### 3. Itens encontrados

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/04-itens-escuro.png">
  <img src="docs/prints/04-itens.png" alt="Itens encontrados">
</picture>

- Os botões do topo (**Todas**, **Arquivos temporários**...) filtram a lista por categoria.
- A **seta** de cada categoria abre a lista item por item.
- A caixinha do **cabeçalho** marca ou desmarca a categoria inteira. A de cada **item** marca só ele.
- Cada categoria diz **o que acontece** com o que for marcado: "Apaga de vez", "Manda para a Lixeira", "Abre o desinstalador" etc.
- **Selecionar tudo** / **Desmarcar tudo** e o total marcado ficam na barra de baixo.

### 4. Realizar limpeza

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/05-confirmacao-escuro.png">
  <img src="docs/prints/05-confirmacao.png" alt="Confirmação">
</picture>

Ele sempre confirma antes, resumindo quantos itens vão ser apagados de vez, quantos vão para a Lixeira, quantos apps vão ser desinstalados etc.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/06-aviso-admin-escuro.png">
  <img src="docs/prints/06-aviso-admin.png" alt="Aviso de administrador">
</picture>

Se algum item precisar de administrador (por exemplo `C:\Windows\Temp` ou as atualizações antigas do Windows), ele avisa antes. Quando o Windows perguntar, clique em **Sim**. Só os itens que você escolheu rodam como administrador.

### 5. Resultado e histórico

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/07-resultado-escuro.png">
  <img src="docs/prints/07-resultado.png" alt="Resultado da limpeza">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/08-historico-escuro.png">
  <img src="docs/prints/08-historico.png" alt="Histórico">
</picture>

O **Histórico** guarda a data, o dispositivo e quanto foi liberado em cada limpeza.

---

## O que ele procura no PC

| Categoria | O que é | O que acontece | Vem marcado | Administrador |
|---|---|---|---|---|
| Arquivos temporários | Pasta Temp do usuário | Apaga de vez | sim | não |
| Instaladores na pasta Downloads | Só arquivos `.exe` e `.msi` | Apaga de vez | sim | não |
| Caches de programação | npm, pip, pnpm, Yarn, Gradle, NuGet | Apaga de vez | sim | não |
| Caches dos navegadores | Cache do Chrome, Edge e Brave, modelo de IA local do Chrome | Apaga de vez | sim | não |
| Relatórios de erro | Crash dumps e relatórios do Windows | Apaga de vez | sim | não |
| Lixeira | Tudo o que está na Lixeira | Esvazia a Lixeira | sim | não |
| Temporários do Windows | `C:\Windows\Temp` | Apaga de vez | sim | sim |
| Atualizações antigas do Windows | Downloads do Windows Update e limpeza de componentes (DISM) | Apaga de vez | sim | sim |
| Jogos | Jogos da Steam e da Epic | Abre a desinstalação na Steam / Epic | não | depende do jogo |
| Programas instalados | Programas da lista "Aplicativos instalados" do Windows | Abre o desinstalador do próprio programa | não | depende do programa |
| Documentos, Área de Trabalho, Imagens, Vídeos | Pastas e arquivos do primeiro nível de cada pasta | Manda para a Lixeira (dá para recuperar) | não | não |

---

## Pendrive, HD externo e pasta de rede

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/10-dispositivos-escuro.png">
  <img src="docs/prints/10-dispositivos.png" alt="Escolha do dispositivo" width="420">
</picture>

Clique no nome do disco, no topo da janela, para escolher onde limpar. A lista atualiza sozinha quando você conecta ou tira um aparelho, e mostra o espaço livre de cada um.

| Dispositivo | Como aparece | O que ele encontra | Lixeira |
|---|---|---|---|
| Pendrive / cartão SD | Letra de unidade (D:, E:...) | Arquivos inúteis, pastas vazias e pastas/arquivos da raiz | não: apaga de vez |
| HD / SSD externo | Letra de unidade | Lixeira do disco, arquivos inúteis, pastas vazias e pastas/arquivos da raiz | sim |
| Celular / tablet | Ligado no cabo em "Transferir arquivos" | Veja [Celular](#celular) | não: apaga de vez |
| Outro notebook / pasta de rede | **Outra pasta ou pasta de rede...**, escolhendo a pasta compartilhada | Pastas e arquivos da pasta | não: apaga de vez |

**Arquivos inúteis** são: miniaturas que o Windows cria (`Thumbs.db`), sobras do Mac (`.DS_Store`, arquivos `._`), temporários (`.tmp`, `~$`) e fragmentos recuperados pelo Windows (`FOUND.000`, `.chk`).

**Pastas e arquivos** lista tudo o que está na raiz do dispositivo, do maior para o menor, e vem **desmarcado**.

---

## Celular

Funciona com celulares e tablets Android ligados no cabo USB.

1. Ligue o celular no cabo e **desbloqueie a tela**.
2. Na notificação do USB, escolha **Transferir arquivos** (ou "Transferência de arquivos / Android Auto").
3. No Limpa PC, clique no nome do disco no topo e escolha o celular.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/11-celular-painel-escuro.png">
  <img src="docs/prints/11-celular-painel.png" alt="Painel do celular">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/12-celular-itens-escuro.png">
  <img src="docs/prints/12-celular-itens.png" alt="Itens do celular">
</picture>

O que ele encontra no celular:

| Item | O que é | Vem marcado |
|---|---|---|
| Miniaturas do Android (`.thumbnails`) | Cópias pequenas das fotos; o Android cria de novo quando precisar | sim |
| Lixeira da Galeria (`.Trash`) | Fotos e vídeos que você já apagou | sim |
| **Backups antigos do WhatsApp** | Os backups diários de conversa (`msgstore-AAAA-MM-DD`). O **mais recente fica sempre** | sim |
| Pastas e arquivos | Câmera, capturas de tela, Downloads, pastas de apps etc., do maior para o menor | não |
| Aplicativos do celular | Veja a próxima seção | não |

Sobre o **WhatsApp**: ele **não mexe nas fotos, vídeos, áudios e documentos** do WhatsApp, só nos backups antigos de conversa.

> No celular não existe Lixeira: o que for apagado **some de vez**. Por isso, tudo que é pessoal vem desmarcado.

**Não desconecte o cabo** enquanto ele lê ou apaga, porque a conexão com o celular cai. A primeira leitura de um celular pode levar alguns minutos. Depois disso fica rápida, porque o Windows guarda o que já leu enquanto o celular continua ligado.

---

## Aplicativos do celular (Depuração USB)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/prints/13-celular-apps-escuro.png">
  <img src="docs/prints/13-celular-apps.png" alt="Aplicativos do celular">
</picture>

Ele lista os apps que **você instalou**, com o espaço que cada um ocupa (app + dados + cache) e o **último uso**. Apps sem uso há mais de 1 ano aparecem em destaque. Os apps do sistema não aparecem.

Desinstalar **apaga o app e os dados dele** do celular.

### Como ligar a Depuração USB

É preciso fazer isso uma vez só:

1. No celular, abra **Configurações → Sobre o telefone → Informações do software**.
2. Toque **7 vezes** em **Número de compilação**. Ele avisa "Você agora é um desenvolvedor" (pode pedir o PIN).
3. Volte em **Configurações**. Agora aparece **Opções do desenvolvedor** no fim da lista.
4. Entre e ligue **Depuração USB**.
5. Ligue o celular no PC. Na tela do celular aparece **"Permitir depuração USB?"**: marque **Sempre permitir deste computador** e toque em **Permitir**.
6. No Limpa PC, avalie o celular de novo. A categoria **Aplicativos do celular** aparece.

> Em outras marcas os nomes mudam um pouco. Por exemplo, em Motorola e Xiaomi, procure "Número da versão" ou "Versão do MIUI" em **Sobre o telefone**.

O Limpa PC precisa do **ADB** (Android Platform Tools, do Google). Ele procura o `adb.exe` em `%LOCALAPPDATA%\LimpezaPC\platform-tools`, no Android SDK (`%LOCALAPPDATA%\Android\Sdk\platform-tools`, `ANDROID_HOME`) e no `PATH`.

Se não tiver, baixe o [Platform Tools para Windows](https://developer.android.com/tools/releases/platform-tools) e extraia em `%LOCALAPPDATA%\LimpezaPC\platform-tools`.

Quando terminar, pode desligar a Depuração USB de novo, se quiser.

---

## Leitura em segundo plano

Assim que o app abre, ele começa a ler **todos os dispositivos conectados**, um de cada vez: o disco do PC, pendrives, HDs externos e o celular.

- Quando você clica em **Avaliar agora**, se a leitura daquele dispositivo já terminou, o resultado aparece na hora.
- Se ainda está lendo, ele espera essa mesma leitura, em vez de começar outra.
- O resultado vale por 5 minutos. Depois disso, ele lê de novo.
- Ao conectar um aparelho novo, ele entra na fila sozinho.
- Se você tentar fechar o app enquanto ele lê o celular, ele avisa antes, porque fechar no meio pode derrubar a conexão.

---

## Data da última alteração

Cada item mostra **"Última alteração: dd/mm/aaaa (há X)"**. Para uma pasta, vale a data do arquivo mais novo dentro dela.

Para os apps do celular, aparece **"Último uso"**.

O que não é mexido **há mais de 1 ano** aparece em destaque ("não mexe há muito tempo"). Isso ajuda a decidir o que apagar com mais segurança.

---

## Pastas vazias

Depois de apagar, se a pasta onde o arquivo estava **ficou vazia**, ela também é apagada. A pasta de cima é conferida do mesmo jeito, e assim por diante. Isso vale no PC, no pendrive/HD externo e no celular.

Ele para antes das pastas principais: as pastas do usuário, a raiz do disco, e `Android`, `DCIM`, `Download` etc. no celular.

No pendrive e no HD externo também existe a categoria **Pastas vazias**, com as pastas que já estavam vazias antes da limpeza.

---

## Regras de segurança

- **Nada é apagado sem você escolher.** Sempre há uma confirmação antes.
- Itens usados nas **últimas 24 horas** vêm desmarcados.
- Arquivos **em uso** por algum programa são pulados.
- **Atalhos de pasta** (links/junctions) não são seguidos.
- Jogos, programas, pastas pessoais, arquivos do celular e apps do celular vêm **desmarcados**.
- No WhatsApp, só os **backups antigos** são listados, e o mais recente sempre fica.
- A pasta do próprio Limpa PC **nunca** é apagada.
- Só roda como administrador o que precisa, depois de você aceitar.

---

## Todas as telas

| Tela | Claro | Escuro |
|---|---|---|
| Painel | [ver](docs/prints/01-painel.png) | [ver](docs/prints/01-painel-escuro.png) |
| Avaliando | [ver](docs/prints/02-avaliando.png) | [ver](docs/prints/02-avaliando-escuro.png) |
| Avaliação concluída | [ver](docs/prints/03-avaliado.png) | [ver](docs/prints/03-avaliado-escuro.png) |
| Itens encontrados | [ver](docs/prints/04-itens.png) | [ver](docs/prints/04-itens-escuro.png) |
| Confirmação | [ver](docs/prints/05-confirmacao.png) | [ver](docs/prints/05-confirmacao-escuro.png) |
| Aviso de administrador | [ver](docs/prints/06-aviso-admin.png) | [ver](docs/prints/06-aviso-admin-escuro.png) |
| Resultado | [ver](docs/prints/07-resultado.png) | [ver](docs/prints/07-resultado-escuro.png) |
| Histórico | [ver](docs/prints/08-historico.png) | [ver](docs/prints/08-historico-escuro.png) |
| Como funciona | [ver](docs/prints/09-como-funciona.png) | [ver](docs/prints/09-como-funciona-escuro.png) |
| Escolha do dispositivo | [ver](docs/prints/10-dispositivos.png) | [ver](docs/prints/10-dispositivos-escuro.png) |
| Painel do celular | [ver](docs/prints/11-celular-painel.png) | [ver](docs/prints/11-celular-painel-escuro.png) |
| Itens do celular | [ver](docs/prints/12-celular-itens.png) | [ver](docs/prints/12-celular-itens-escuro.png) |
| Aplicativos do celular | [ver](docs/prints/13-celular-apps.png) | [ver](docs/prints/13-celular-apps-escuro.png) |

---

## Para desenvolvedores

### Arquivos

| Arquivo | Para que serve |
|---|---|
| `LimpezaPC.ps1` | A janela (WPF), as telas, a leitura em segundo plano e os modos de teste |
| `LimpezaPC-Core.ps1` | Regras de avaliação e limpeza do PC, dispositivos, celular e ADB |
| `LimpezaPC-Wpd.cs` | Leitura e exclusão no celular pela API Windows Portable Devices (WPD), compilado na hora com `Add-Type` |
| `LimpezaPC-Admin.ps1` | Parte que roda como administrador, só com os itens escolhidos |
| `instalar.ps1` | Cria os atalhos (abre o PowerShell escondido, sem janela preta) |
| `build.ps1` | Gera `dist\LimpaPC.exe` e `dist\LimpaPC.zip` |
| `launcher\LimpaPC.cs` | Código do `.exe`: copia o app para `%LOCALAPPDATA%\LimpezaPC\app` e abre |
| `assets/` | Ícone |
| `docs/prints/` | Prints do README |
| `.github/workflows/release.yml` | Gera, assina e publica a Release |
| `.signpath/artifact-configuration.xml` | O que a SignPath assina |

As configurações e o histórico ficam em `%LOCALAPPDATA%\LimpezaPC`.

### Rodar direto do código

```powershell
powershell -ExecutionPolicy Bypass -STA -File .\LimpezaPC.ps1
```

### Teste sem apagar nada

Avalia o PC de verdade, monta todas as telas fora da vista e passa pelos dois temas:

```powershell
powershell -ExecutionPolicy Bypass -STA -File .\LimpezaPC.ps1 -SelfTest
```

### Gerar os prints

Usa só dados de exemplo e salva as 13 telas, no tema claro e no escuro:

```powershell
powershell -ExecutionPolicy Bypass -STA -File .\LimpezaPC.ps1 -Shots .\docs\prints
```

### Gerar o .exe

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

### Lançar uma versão

1. Crie uma tag começando com `v` (por exemplo `v2.0.0`) e envie para o GitHub.
2. O GitHub Actions gera o `.exe` e o `.zip`, assina o `.exe` (quando a SignPath estiver configurada) e cria a Release.

---

## Assinatura de código

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/). Veja a [política de assinatura](CODE_SIGNING_POLICY.md).

Nas primeiras versões, o Windows ainda pode mostrar o aviso azul ("O Windows protegeu o computador") até o arquivo ganhar reputação. Nesse caso: **Mais informações → Executar assim mesmo**.

---

## Licença

[MIT](LICENSE)
