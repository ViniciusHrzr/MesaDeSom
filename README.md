<p align="center"><img src="media/logo.png" width="160" alt="Mesa de Som"></p>

# Mesa de Som

Addon de World of Warcraft (WoW Forever, interface `16001`) que dá a cada jogador uma mesa de som com botões. Quando alguém aperta um botão, o som toca para todo mundo da party/raid que também tem o addon.

## Uso

- Clique no ícone da Mesa de Som no minimapa (ou digite `/mesa`) para abrir a mesa.
- **Adicionar sons** abre o navegador com todos os ~240 mil sons do jogo. Busque por palavras (`peon yes`, `troll`, `murloc`), clique numa linha para ouvir, ajuste o nome e clique em **Adicionar à mesa**.
- Na mesa: clique para tocar para a party; botão direito para renomear ou remover.
- **Mutar a party** silencia os sons enviados pelos outros jogadores.

### Sons próprios

Coloque o `.mp3`/`.ogg` em `Interface\AddOns\MesaDeSom\sounds\`, reinicie o jogo (o WoW só enxerga arquivos novos ao abrir) e adicione pelo campo **Arquivo** no navegador. Os outros jogadores precisam ter o mesmo arquivo, com o mesmo nome, na mesma pasta.

## Como funciona

- Sons do jogo são referenciados pelo FileDataID, que todo cliente já tem. Cada jogador ouve a versão do idioma do próprio cliente (o "Numa boa" do peão em ptBR vira "Okie dokie" para quem joga em inglês).
- O botão envia o FileDataID (ou o nome do arquivo próprio) por `C_ChatInfo.SendAddonMessage` no canal da party/raid/instância. Quem recebe só aceita números ou nomes de arquivo simples da pasta `sounds`, e ignora um mesmo jogador por 2 segundos depois de cada som.
- O índice de sons fica no addon `MesaDeSom_Sounds`, marcado como *LoadOnDemand*: só é carregado na memória quando o navegador é aberto pela primeira vez.

## Estrutura

| Caminho | Conteúdo |
|---|---|
| `MesaDeSom/` | O addon: mesa, botão do minimapa, comunicação e navegador de sons |
| `MesaDeSom_Sounds/` | Índice de sons gerado (não editar à mão) |
| `tools/casc.py` | Leitor mínimo do armazenamento CASC do jogo |
| `tools/gen_sounds.py` | Gera `MesaDeSom_Sounds/` a partir da instalação do jogo |
| `tools/test_addon.py` | Teste do addon num Lua 5.1 real com a API do WoW simulada |

## Desenvolvimento

Para testar no jogo sem copiar arquivos, ligue as pastas do repositório à pasta de addons (PowerShell, ajuste os caminhos):

```powershell
New-Item -ItemType Junction -Path "E:\World of Warcraft\_forever_\Interface\AddOns\MesaDeSom" -Target "$PWD\MesaDeSom"
New-Item -ItemType Junction -Path "E:\World of Warcraft\_forever_\Interface\AddOns\MesaDeSom_Sounds" -Target "$PWD\MesaDeSom_Sounds"
```

Rodar o teste (precisa de `pip install lupa`):

```bash
python tools/test_addon.py
```

### Atualizar o índice depois de um patch

1. Baixe o listfile da comunidade para `tools/listfile.csv`:
   ```bash
   curl -L -o tools/listfile.csv https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv
   ```
2. Gere o índice (o jogo precisa estar instalado e atualizado):
   ```bash
   python tools/gen_sounds.py "E:\World of Warcraft" tools/listfile.csv
   ```

Se a versão da interface mudar, passe `--interface <número>` e atualize também `MesaDeSom/MesaDeSom.toc`.

## Publicar no CurseForge

O empacotamento usa o [BigWigsMods/packager](https://github.com/BigWigsMods/packager) via GitHub Actions (`.github/workflows/release.yml` e `.pkgmeta`). O pacote gera as duas pastas de addon e ignora `tools/`.

1. Crie o projeto no CurseForge e anote o Project ID.
2. Adicione `## X-Curse-Project-ID: <id>` nos dois `.toc`.
3. Crie um token em <https://legacy.curseforge.com/account/api-tokens> e salve como secret `CF_API_KEY` no repositório do GitHub.
4. Todo push na `main` é empacotado e enviado ao CurseForge como **alpha** (só aparece para quem escolhe receber versões alpha).
5. Para uma versão estável, crie uma tag (`git tag v1.0.0 && git push --tags`). A Action empacota, cria o release no GitHub e envia para o CurseForge como **release**. `@project-version@` nos `.toc` vira o nome da tag. Tags com `alpha` ou `beta` no nome saem com esse tipo.

## Licença

MIT
