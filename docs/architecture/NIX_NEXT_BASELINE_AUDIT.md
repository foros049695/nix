# Nix Next Generation — Relatório de Auditoria e Linha de Base (Fase 0)

## 1. Visão Geral e Escopo
Este documento estabelece a auditoria formal e a linha de base técnica para a iniciativa **Nix Project — Next Generation**, realizada a partir do commit base `32a7da5` na branch `main`.

O objetivo é catalogar o estado real de implementação, mapear módulos ativos e pendentes, verificar a suíte de testes de ponta a ponta e guiar a refatoração para a arquitetura híbrida TUI/GUI baseada em Rust.

---

## 2. Inventário de Módulos e Código

| Módulo / Pacote | Localização | Tecnologia | Estado Atual | Cobertura de Testes |
|---|---|---|---|---|
| **Nix Client** | `apps/nix_client` | Flutter 3.27 / Dart 3.6 | Funcional (Desktop Linux/Windows/macOS & Android). Suporte a temas, catálogo cultural, canais, fóruns, cofre SQLCipher/KeyVault. | 400+ testes automatizados (unitários, widgets, integração). |
| **Core Crypto** | `modules/core_crypto` | Dart 3.6 (`cryptography`) | Funcional e auditado. Ed25519, X25519, XChaCha20-Poly1305, Argon2id, DoubleRatchet transacional, SignedRecord canônico, ReplayGuard, PQXDH experimental. | 13 testes unitários rigorosos (passando 100%). |
| **Transport** | `modules/transport` | Dart 3.6 | Funcional. Tor Onion v3 isolado, cliente SOCKS5 remoto, mesh Bluetooth local, rádio offgrid emulado. | 25 testes automatizados (passando 100%). |
| **Nix Relay** | `services/nix_relay` | Go 1.23 | Funcional. Relay cego de envelopes criptografados, buffer em memória e PostgreSQL, sem retenção de IPs. | Testes Go com flag `-race` (passando 100%). |
| **Acervo / Library** | `apps/nix_client/lib/src/features/cultural/` | Flutter / SQLite | Funcional. Gerenciador de volumes de mangás/livros estilo BookManager, capas com efeito 2.5D, persistência local. | Testes de integração em `acervo_privacy_migration_test.dart` e `book_manager_showcase_test.dart`. |
| **Mídia e Streaming** | `modules/media` | Placeholder | Diretório reservado com README. | A ser implementado em Rust (`crates/nix-media`). |
| **Downloads** | Documentado | aria2 / scripts | Scripts e especificações existentes. | A ser consolidado no orquestrador `crates/nix-downloads`. |
| **Carteira / Crypto** | `modules/wallet` | Placeholder / Client UI | Telas funcionais no client com P2P mock seguro e isolamento de chaves. | A ser preservado e desacoplado. |
| **Archive** | `modules/archive` | Placeholder / Client UI | Editor Markdown com preview, histórico e verificação de integridade no client. | A ser preservado. |
| **Offgrid** | `modules/offgrid` | Placeholder / Transport | Transporte local com limites estritos de payload (<= 240B em rádio). | Testes no módulo de transporte. |

---

## 3. Resultados da Execução da Linha de Base (Baseline Tests)

Todos os testes automatizados existentes foram executados no ambiente do sistema:

1. **Portão Estático da Matriz de Privacidade (`./scripts/verify_privacy_matrix.sh`):**
   - Varredura de SDKs de rastreamento: **APROVADO (0 violações)**.
   - Logs do Relay sem registro de IP: **APROVADO**.
   - Permissões restritas em manifests Android: **APROVADO**.
2. **Conformidade da Política de Automação (`./scripts/verify_automation_policy.sh`):**
   - Barramento de workflows recorrentes de 4 horas: **APROVADO**.
3. **Módulo Criptográfico (`modules/core_crypto`):**
   - 13 testes executados e aprovados: Ed25519, XChaCha20-Poly1305, Argon2id, Double Ratchet candidato, ReplayGuard purge, PQXDH KEM transcript.
4. **Módulo de Transporte (`modules/transport`):**
   - 25 testes executados e aprovados: isolamento Tor, DNS remoto via SOCKS5, parsing de ADD_ONION/GETINFO, mesh Bluetooth, limites offgrid.
5. **Serviço de Relay (`services/nix_relay`):**
   - Testes de concorrência com detecção de data races (`go test -race ./...`): **APROVADO**.
6. **Cliente Nix (`apps/nix_client`):**
   - Análise estática (`flutter analyze`): **Zero issues**.
   - Testes com ambiente isolado e `libsqlite3.so` linkado: **409 testes aprovados**.

---

## 4. Análise de Desvios (Drift entre Documentação e Código)

- **Pager 3D:** A documentação antiga e o código legava menções ao Pager 3D e Card ID. Conforme as novas instruções, eles são removidos da navegação principal e isolados para garantir leveza e foco no TUI.
- **Ecossistema Rust:** O repositório até então dependia estritamente de Flutter/Dart para clientes desktop e mobile. A introdução do workspace Rust Cargo permitirá gerar binários portáteis e leves sem runtime Flutter para uso via terminal/TUI.
- **Provedores de Mídia:** A funcionalidade de busca e reprodução de vídeos estava fragmentada em protótipos de tela; a arquitetura `crates/nix-providers` e `crates/nix-media` unificará esse fluxo sob o padrão estabelecido pelas referências `mov-cli`, `MovieBox-TUI` e `STRM`.

---

## 5. Próximos Passos Imediatos
Com a baseline estabelecida e a auditoria documentada, o projeto avança diretamente para a **Fase 1 (Design System Terminal)** e **Fase 2 (Workspace Rust Inicial)**.
