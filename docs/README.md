# 📚 Índice da Documentação — Projeto NIX

Guia central de documentação técnica para contribuidores e auditores do **Projeto Nix**.

---

## 1. Arquitetura & Decisões (ADRs)
- [`ARCHITECTURE.md`](ARCHITECTURE.md) — Visão geral C4, fronteiras de compartimentação (`Seed A` vs `Seed B`), Archive e Media.
- [`spec/README_NIX_SPEC.md`](spec/README_NIX_SPEC.md) — Especificação técnica modular completa do ecossistema Nix.
- [`adr/`](adr/) — Registros formais de decisões de arquitetura (incluindo [`0003-seed-isolation-architecture.md`](adr/0003-seed-isolation-architecture.md)).
- [`PROTOCOL.md`](PROTOCOL.md) · [`TRANSPORTS.md`](TRANSPORTS.md) · [`OFFGRID.md`](OFFGRID.md) — Protocolos de mensageria, Tor Onion v3 e rádio BLE/LoRa.

## 2. Privacidade & Segurança
- [`../SECURITY.md`](../SECURITY.md) — Política de divulgação responsável e canal **Private Vulnerability Reporting**.
- [`PRIVACY.md`](PRIVACY.md) · [`PRIVACY_MATRIX.md`](PRIVACY_MATRIX.md) — Declaração de privacidade e matriz de 21 critérios validados no CI.
- [`KEY_MANAGEMENT.md`](KEY_MANAGEMENT.md) · [`POST_QUANTUM.md`](POST_QUANTUM.md) — `KeyVault`, Argon2id, SQLCipher, PIN de coação e PQXDH.
- [`INCIDENT_RESPONSE.md`](INCIDENT_RESPONSE.md) · [`RETENTION.md`](RETENTION.md) — Resposta a incidentes e política de retenção mínima.

## 3. Finanças Soberanas (Monero & Bitcoin)
- [`WALLET.md`](WALLET.md) — Arquitetura não custodial de **Monero (XMR)** e **Bitcoin (BTC On-Chain BIP21 + Lightning BOLT11)**, isolamento de seeds e salas privadas.
- [`UNIFIED_P2P_MARKETPLACE.md`](UNIFIED_P2P_MARKETPLACE.md) — Mercado P2P cifrado e estado da integração Bitcoin/Lightning.
- [`ROBOSATS_INTEGRATION.md`](ROBOSATS_INTEGRATION.md) — Análise de protocolo e dependências para integração RoboSats sobre Tor.

## 4. Mídia, Library, Torlink & Downloads
- [`NIX_MEDIA_INDEX_ARCHITECTURE.md`](NIX_MEDIA_INDEX_ARCHITECTURE.md) · [`METADATA_BUILD_PIPELINE.md`](METADATA_BUILD_PIPELINE.md) — Catálogo FTS5 offline assinado Ed25519 e pipeline MusicBrainz/AOD/Wikidata.
- [`NIX_TORRENT_INDEX_ARCHITECTURE.md`](NIX_TORRENT_INDEX_ARCHITECTURE.md) · [`INDEX.md`](INDEX.md) — Torlink, separação busca/magnet/transferência e proteção contra vazamento BitTorrent/Tor.
- [`NIX_DOWNLOADS_ARIA2.md`](NIX_DOWNLOADS_ARIA2.md) — Gerenciador de downloads (`aria2c`, `yt-dlp`, `spotDL`, `ffmpeg`) e streaming progressivo isolado.

## 5. Relay, Infraestrutura & Plataformas
- [`DEPLOYMENT.md`](DEPLOYMENT.md) · [`DEPLOYMENT_ONION_V3.md`](DEPLOYMENT_ONION_V3.md) · [`INFRASTRUCTURE.md`](INFRASTRUCTURE.md) — Provisionamento do `nix_relay` (Go + PostgreSQL 17) em Tor Onion v3.
- [`REPLICATION.md`](REPLICATION.md) · [`ARCHIVE.md`](ARCHIVE.md) — Publicação assinada Nix Archive e replicação S3/IPFS.
- [`TESTING.md`](TESTING.md) · [`WINDOWS_DESKTOP_IMPLEMENTATION.md`](WINDOWS_DESKTOP_IMPLEMENTATION.md) — Suítes de teste e notas multiplataforma.

## 6. Relatórios Históricos de Auditoria & Marcos
- [`../ROADMAP.md`](../ROADMAP.md) — Estado atual, entregas concluídas e **quadro de tarefas abertas para contribuidores**.
- [`../CHANGELOG.md`](../CHANGELOG.md) — Histórico de versões e mudanças.
- [`AUDIT_REPORT_V4.md`](AUDIT_REPORT_V4.md) · [`FINAL_ACCEPTANCE_REPORT.md`](FINAL_ACCEPTANCE_REPORT.md) · [`IMPLEMENTATION_PROGRESS.md`](IMPLEMENTATION_PROGRESS.md) — Relatórios históricos das fases anteriores.
