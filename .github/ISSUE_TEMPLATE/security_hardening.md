---
name: Security Hardening / Auditoria
about: Sugerir melhorias de segurança, testes de fuzzing ou hardening sem expor vulnerabilidades ativas
title: 'security(scope): '
labels: security
assignees: ''
---

> ⚠️ **ATENÇÃO:** Se você encontrou uma **vulnerabilidade ativa** (vazamento de IP/DNS, quebra criptográfica, bypass *fail-closed* ou exposição de seeds), **NÃO abra uma issue pública**. Utilize o [GitHub Private Vulnerability Reporting](https://github.com/foros049695/nix/security/advisories/new).

## 🛡️ Objetivo de Hardening
Descreva o componente e o aprimoramento de segurança ou auditoria proposto.

## 🎯 Área Afetada
- [ ] `modules/core_crypto` / `KeyVault` / `SQLCipher`
- [ ] `modules/transport` (Tor / SOCKS5 / BLE / LoRa)
- [ ] `services/nix_relay`
- [ ] `apps/nix_client` (UI / Parsers / Isolamento BitTorrent vs Tor)
- [ ] `crates/` (Workspace Rust)

## ✅ Critérios de Aceite
- [ ] Testes automatizados adicionados
- [ ] `./scripts/verify_privacy_matrix.sh` aprovado
