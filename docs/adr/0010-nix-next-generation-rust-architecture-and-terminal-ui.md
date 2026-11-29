# ADR 0010: Arquitetura Nix Next Generation, Workspace Rust e Interface Híbrida TUI/GUI

## Status
Aceito (Novembro/2026) — Marco Phase 0

## Contexto
O Projeto Nix alcançou maturidade inicial em seus componentes criptográficos (`modules/core_crypto`) e de transporte anônimo (`modules/transport`), contando com cliente gráfico em Flutter e relay cego em Go.

Para atender à visão de longo prazo do projeto — um ecossistema local-first, soberano, portátil, orientado a teclado, de baixo consumo de recursos e alta privacidade —, torna-se necessária a modernização arquitetural:
1. **Transição para Núcleo Compartilhado em Rust:** Unificar regras de negócio, bibliotecas locais, catálogo, mídia, downloads segmentados e configurações em um workspace modular Cargo, eliminando dependências pesadas de runtime para clientes desktop.
2. **Interface Inspirada em TUI (Terminal User Interface):** Implementar visual retrô-futurista de alta densidade informacional (referências Ratatui, STRM, MovieBox-TUI, Torlink, EVOXAO), com suporte completo a atalhos de teclado (incluindo perfil Vim opcional) e Command Palette (`Ctrl+K`).
3. **Desacoplamento do Pager 3D:** Remover o Pager 3D e o Card ID da navegação obrigatória do aplicativo, preservando o código existente em módulo legado isolado sem bloquear a evolução da interface principal.
4. **Arquitetura Modular de Provedores:** Adotar contrato desacoplado de provedores para metadados, streaming, legendas e indexação (inspirado no `mov-cli`), com isolamento estrito de rede e política de privacidade fail-closed.
5. **Suporte Internacional:** Internacionalização de primeira classe para inglês (padrão), português do Brasil, francês, italiano e espanhol (`en`, `pt-BR`, `fr`, `it`, `es`).

## Decisões

### 1. Estrutura do Workspace Cargo (Rust)
Adotamos uma estrutura de monorepo compartilhada para os novos crates do ecossistema:
- `crates/nix-core`: Tipos fundamentais, identificadores, manifesto de configuração e eventos de domínio.
- `crates/nix-config`: Gerenciamento e persistência de configurações locais com suporte a cofres criptografados.
- `crates/nix-i18n`: Sistema de internacionalização em tempo de execução para os 5 idiomas obrigatórios.
- `crates/nix-tui`: Camada de apresentação terminal desenvolvida sobre Ratatui e Crossterm.
- `crates/nix-library`: Motor de indexação local para livros, mangás, quadrinhos, audiolivros e documentos (inspirado no BookManager).
- `crates/nix-media`: Catálogo audiovisual, fichas culturais ricas, histórico de reprodução e integração com players externos (`mpv`, `vlc`).
- `crates/nix-providers`: Interface e adaptadores modulares para fontes de metadados, streaming e legendas.
- `crates/nix-downloads`: Orquestrador de downloads HTTP com requisições segmentadas Range, aria2c, spotDL e yt-dlp.

### 2. Migração Incremental sem Ruptura
- A migração será conduzida em fases incrementais (Fase 0 a Fase 8).
- Cada fase deve manter o Nix compilável, com suite de testes 100% verde e sem quebra das funcionalidades existentes de mensageria, criptografia e relay.
- O relay em Go (`services/nix_relay`) permanece inalterado e preservado.
- O cliente Android (`apps/nix_client`) permanece operacional e consumirá os componentes compartilhados gradualmente via FFI.

### 3. Design System Terminal e Paleta Oficial
A identidade visual padronizada do Nix Next Generation adota os tokens:
- Background: `#09070F`
- Panel: `#13101C`
- Elevated: `#1D1628`
- Border: `#443158`
- Primary: `#A786F5`
- Primary Focus: `#C5AAFF`
- Text: `#F0EBF7`
- Muted Text: `#91879F`
- Success: `#79D8A4`
- Warning: `#EAC16A`
- Error: `#F16A73`

Os temas suportados incluem: *Nix Violet*, *Nix AMOLED*, *Nix Platinum*, *Nix Amber*, *Nix CRT Green*, *Nix Blue*, *Nix Crimson*, *Nix Rose* e *Custom*.

### 4. Política Estrita de Privacidade e Segurança
- Preservar invariantes de segurança: Ed25519, X25519, XChaCha20-Poly1305, Argon2id, Double Ratchet com estado candidato, ReplayGuard com expurgo completo.
- Módulos de mídia, streaming e downloads não possuem acesso a chaves privadas, sementes de identidade, cofre de mensagens ou carteiras não-custodiais.
- Isolamento absoluto entre identidades de mensageria e finanças.
- Zero telemetria, zero rastreamento de terceiros. Verificação obrigatória contínua via `scripts/verify_privacy_matrix.sh`.

## Consequências
- Criação de executáveis desktop nativos e leves, sem exigir instalação prévia de runtimes pesados pelo usuário final.
- Redução drástica do consumo de memória RAM e CPU em repouso.
- Manutenção da compatibilidade entre clientes existentes e novos formatos de apresentação.
