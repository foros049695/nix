# 🤝 Guia de Contribuição — Projeto NIX

Obrigado pelo seu interesse em contribuir com o **Projeto Nix**! Nosso objetivo é construir um sistema robusto, auditável e soberano de comunicação e conhecimento.

---

## 🔒 Princípios Não-Negociáveis

Ao submeter código ou documentação, esteja ciente de que qualquer alteração que fira os princípios abaixo será **rejeitada imediatamente**:

1. **Zero Telemetria:** É estritamente proibida a adição de analytics, rastreadores, SDKs comerciais ou relatórios de crash automatizados para terceiros.
2. **Sem Identificação Civil:** O cliente jamais deve exigir ou sugerir telefone, SMS, e-mail, CPF ou leitura de contatos.
3. **Criptografia Padrão:** Não implemente primitivas criptográficas próprias. Toda operação deve usar bibliotecas consolidadas e auditadas (libsodium, SQLCipher).
4. **Isolamento de Seeds:** A chave do mensageiro (**Seed A**) jamais deve se comunicar ou derivar chaves financeiras (Monero/Bitcoin — **Seed B**).
5. **Fail-Closed:** Conexões de rede privadas não devem recorrer a fallback desprotegido caso o Tor ou proxy falhe.

---

## 🌿 Estratégia de Branches & Segurança

1. **`main`** — Branch estável de produção/release. Aceita apenas PRs com todas as **6 suítes de CI** aprovadas.
2. **`develop`** — Branch de integração contínua para novas funcionalidades e melhorias antes de subir para `main`.
3. **`security/*`** (ex.: `security/hardening`) — Branches dedicadas para correções de vulnerabilidades, hardening criptográfico, isolamento de rede Tor/BitTorrent e auditorias.
   - ⚠️ **Vulnerabilidades confidenciais não devem ser abertas em issues públicas ou PRs abertos:** utilize o [GitHub Private Vulnerability Reporting](https://github.com/foros049695/nix/security/advisories/new) conforme [`SECURITY.md`](SECURITY.md).
4. **`feature/*`**, **`fix/*`**, **`docs/*`** — Branches de trabalho criadas a partir de `develop`.

> **Recomendação de Proteção no GitHub (`Settings → Branches`):** proteja `main` e `security/*` exigindo Pull Request, revisão de código (`CODEOWNERS`), bloqueio de *force-push* e aprovação obrigatória dos 6 checks de `CI Pipeline`.

---

## 🛠️ Fluxo de Trabalho e Git

1. **Escolha uma tarefa aberta** no [`ROADMAP.md`](ROADMAP.md#quadro-de-organiza%C3%A7%C3%A3o-para-contribuidores-o-que-fazer-agora) e crie sua branch a partir de `develop`:
   ```bash
   git checkout develop && git pull
   git checkout -b feature/minha-melhoria
   ```
2. **Escreva Testes:**
   Toda nova funcionalidade deve vir acompanhada de testes unitários ou de integração que validem os gates de segurança da fase atual.
3. **Valide Localmente Antes do PR:**
   ```bash
   ./scripts/verify_privacy_matrix.sh
   ./scripts/verify_automation_policy.sh
   (cd modules/core_crypto && dart analyze && dart test)
   (cd modules/transport && dart analyze && dart test)
   (cd services/nix_relay && go vet ./... && go test -race ./...)
   cargo check --workspace && cargo test --workspace
   (cd apps/nix_client && flutter analyze --no-fatal-infos --no-fatal-warnings && flutter test)
   ```
4. **Convenção de Commits:**
   Utilize commits convencionais e claros:
   - `feat(messenger): adiciona temporizador de mensagens efêmeras`
   - `fix(relay): corrige histerese no AutoPruner ao atingir 85% de disco`
   - `security(crypto): endurece verificação de integridade no KeyVault`
   - `docs(privacy): documenta procedimento de auditoria da célula L-U`

---

## 📋 Checklist de Pull Request (PR)

Antes de abrir o PR, verifique:
- [ ] Código formatado de acordo com `.editorconfig`.
- [ ] Nenhum segredo, chave, token ou caminho local específico (ex.: `/home/<usuario>`) em código ou testes.
- [ ] Nenhuma dependência externa adicionada sem registro prévio em ADR (`docs/adr/`).
- [ ] Todos os testes passando localmente (`flutter test`, `dart test`, `go test -race`, `cargo test --workspace`).
- [ ] Execução bem-sucedida de `./scripts/verify_privacy_matrix.sh` e `./scripts/verify_automation_policy.sh`.
