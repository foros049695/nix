# Avaliação Técnica de Referências — Nix Next Generation

Este documento cumpre a exigência da Seção 3 da especificação do Nix Next Generation, avaliando as 12 ferramentas e repositórios de referência para adoção conceitual, arquitetural ou de componentes independentes.

---

## 1. Matriz de Avaliação de Projetos

### 1.1. Ratatui
- **Repositório:** [https://github.com/ratatui/ratatui](https://github.com/ratatui/ratatui) / [https://ratatui.rs/](https://ratatui.rs/)
- **Licença:** MIT / Apache-2.0 (Compatível com GPLv3).
- **Recursos Aproveitáveis:** Modelo de buffer imediato, sistema de layouts flexíveis (`Constraint`, `Direction`, `Layout`), árvore de widgets estilizados (List, Table, Block, Paragraph, Tabs), backend Crossterm.
- **Arquitetura Relevante:** Renderização sob demanda em loop de eventos não-bloqueante; alta performance com zero alocações na renderização frame-a-frame.
- **Dependências:** `crossterm`, `unicode-width`.
- **Riscos de Segurança:** Baixo (código Rust puro, mantido ativamente pela comunidade).
- **Decisão no Nix:** **Adotar como fundação oficial do cliente TUI (`crates/nix-tui`).**

---

### 1.2. BookManager
- **Repositório:** [https://github.com/dongkkase/BookManager](https://github.com/dongkkase/BookManager)
- **Licença:** GPL-3.0 (Totalmente compatível com a GPLv3 do Nix).
- **Recursos Aproveitáveis:** Organização de bibliotecas de quadrinhos/mangás/ebooks, suporte a `ComicInfo.xml`, identificação de volumes ausentes em coleções, modal de comparação de metadados e capas externas antes de salvar.
- **Arquitetura Relevante:** Modelo de acervo desacoplado do armazenamento físico; preservação de caminhos relativos para volumes distribuídos em múltiplos discos ou NAS.
- **Riscos de Segurança:** Consultas externas a scrapers devem sempre passar por opt-in do usuário e política fail-closed.
- **Decisão no Nix:** **Inspirar a arquitetura do `crates/nix-library` e aprimorar a tela do Acervo Cultural existente.**

---

### 1.3. mov-cli
- **Repositório:** [https://github.com/mov-cli/mov-cli](https://github.com/mov-cli/mov-cli)
- **Licença:** GPL-3.0 (Compatível com GPLv3).
- **Recursos Aproveitáveis:** Contrato modular de provedores com métodos explícitos (`search`, `details`, `episodes`, `resolve_stream`, `subtitles`).
- **Arquitetura Relevante:** Total separação entre o motor de interface/reprodução e os scrapers de conteúdo, permitindo adicionar ou desativar fontes sem tocar no núcleo da aplicação.
- **Riscos de Segurança:** Scrapers de terceiros podem quebrar ou conter links maliciosos; execução deve ser isolada e sem permissão de acesso ao cofre criptográfico.
- **Decisão no Nix:** **Implementar arquitetura equivalente em Rust no `crates/nix-providers`.**

---

### 1.4. freeflix-cli
- **Repositório:** [https://github.com/freedy237/freeflix-cli](https://github.com/freedy237/freeflix-cli)
- **Licença:** GPL-3.0 (Compatível).
- **Recursos Aproveitáveis:** Interface minimalista em linha de comando para streaming direto para players externos (`mpv`, `vlc`).
- **Arquitetura Relevante:** Passagem de parâmetros e headers de streaming via argumentos sanitizados para subprocessos de players locais.
- **Decisão no Nix:** **Aproveitar o padrão de integração de players no `crates/nix-media`.**

---

### 1.5. STRM
- **Referência:** [https://dev.to/vatistasdim/i-built-strmstrm-a-terminal-ui-for-searching-movies-3fe](https://dev.to/vatistasdim/i-built-strmstrm-a-terminal-ui-for-searching-movies-3fe)
- **Licença:** MIT (Compatível).
- **Recursos Aproveitáveis:** Tela inicial limpa com barra de busca central e logotipo ASCII estilizado; tela de detalhes cinematográfica com poster, backdrop, classificação, elenco em grade e botões de ação ("Watch Now", "Trailer").
- **Decisão no Nix:** **Adotar como referência estética primária para a tela inicial do Nix Media.**

---

### 1.6. cinecli
- **Repositório:** [https://github.com/eyeblech/cinecli](https://github.com/eyeblech/cinecli)
- **Licença:** MIT (Compatível).
- **Recursos Aproveitáveis:** Busca de metadados integrada a fontes públicas, seleção interativa de qualidade (720p, 1080p, 2160p), exibição de sementes/peers e cópia de link magnet.
- **Decisão no Nix:** **Adotar a tabela de seleção de qualidades e metadados no módulo de downloads/torrents.**

---

### 1.7. MovieBox-TUI
- **Repositório:** [https://github.com/mesamirh/MovieBox-TUI](https://github.com/mesamirh/MovieBox-TUI)
- **Licença:** GPL-3.0 (Compatível).
- **Recursos Aproveitáveis:** Seletor de provedores em popup/menu suspenso (`Ctrl+P`), alternância de modos (`Streaming Mode` vs `Live TV Mode`), menu de configurações TUI e atalhos rápidos na barra inferior.
- **Decisão no Nix:** **Adotar o seletor contextual de provedores e o layout de configuração no Nix Media.**

---

### 1.8. aria2
- **Repositório:** [https://github.com/aria2/aria2](https://github.com/aria2/aria2)
- **Licença:** GPL-2.0 / GPL-3.0 (Compatível).
- **Recursos Aproveitáveis:** Requisições HTTP segmentadas (Range Requests), controle de conexões por servidor (`max-connection-per-server`), verificação de soma de integridade SHA-256 e interface RPC JSON.
- **Decisão no Nix:** **Integrar como backend de download HTTP acelerado no `crates/nix-downloads`.**

---

### 1.9. yt-dlp & spotDL
- **Repositórios:** [https://github.com/yt-dlp/yt-dlp](https://github.com/yt-dlp/yt-dlp) / spotDL
- **Licença:** Unlicense / MIT (Compatíveis).
- **Recursos Aproveitáveis:** Extração confiável de mídias e músicas com conversão para MP3/M4A, metadados embutidos e letras sincronizadas.
- **Decisão no Nix:** **Integrar como motores opcionais gerenciados pelo `crates/nix-downloads`.**

---

### 1.10. mpv
- **Repositório:** [https://github.com/mpv-player/mpv](https://github.com/mpv-player/mpv)
- **Licença:** GPL-2.0+ / LGPL-2.1+ (Compatível).
- **Recursos Aproveitáveis:** IPC via socket Unix (`--input-ipc-server`), suporte nativo a legendas externas, seleção de faixas de áudio, shaders de pós-processamento e baixo consumo de recursos.
- **Decisão no Nix:** **Player padrão recomendado para a edição desktop do Nix.**

---

### 1.11. Anime4K
- **Repositório:** [https://github.com/bloc97/Anime4K](https://github.com/bloc97/Anime4K)
- **Licença:** MIT (Compatível).
- **Recursos Aproveitáveis:** Conjunto de shaders GLSL de alta performance para upscaling e restauração de linhas em tempo real em vídeos de animação.
- **Decisão no Nix:** **Disponibilizar como perfis opcionais configuráveis no mpv (`Ctrl+1`, `Ctrl+2`, `Ctrl+0` desativado por padrão).**

---

### 1.12. EVOXAO & Torlink (Identidade Visual)
- **Referências:** Imagens fornecidas pelo usuário.
- **Recursos Aproveitáveis:** Sequência de inicialização com logotipo ASCII em estilo terminal retrô, barra de progresso em blocos, densidade informacional e paleta violeta profundo/preto puro.
- **Decisão no Nix:** **Adotar como referência da tela de splash e boot do Nix Terminal Edition.**
