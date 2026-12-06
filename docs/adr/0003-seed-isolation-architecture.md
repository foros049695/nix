# ADR 0003: Isolamento Absoluto entre Seed A e Chaves Financeiras (Seed B — Monero & Bitcoin)

## Status
Aceito (Novembro/2026 · Atualizado Dezembro/2026 para abarcar Bitcoin)

## Contexto
O ecossistema Nix integra comunicação privada com transações em Monero (XMR) e Bitcoin (BTC On-Chain / Lightning). Misturar sementes mnemônicas ou chaves de identidade entre comunicação e finanças cria riscos severos de correlação e comprometimento cruzado de fundos.

## Decisão
1. **Seed A:** Exclusiva para recuperar identidades e sessões de comunicação do Nix Messenger.
2. **Seed B / Chaves Financeiras:** Geradas com gerador de números pseudoaleatórios criptograficamente seguro (CSPRNG) e mantidas exclusivamente para as carteiras Monero e Bitcoin/Lightning.
3. Proibir que a Seed B ou chaves Bitcoin sejam derivadas matematicamente da Seed A, da senha da conta ou de identificadores do chat.
4. Executar operações das carteiras em processo ou fronteira RPC isolada (via Tor Onion) com permissões restritas.

## Consequências
- Se o usuário perder ou divulgar acidentalmente a Seed A, seus fundos em Monero e Bitcoin permanecem intocados.
- Um exploit em camadas de parsing de mídia ou chat não consegue assinar transações financeiras.
