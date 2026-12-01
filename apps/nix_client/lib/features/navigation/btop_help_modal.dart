import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';

/// Modal de Ajuda e Documentação estilo BTOP com Logo NIX em Pixel Art.
/// Acionado globalmente via Shift + ? ou [?] Ajuda.
class BtopHelpModal extends StatelessWidget {
  const BtopHelpModal({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => const BtopHelpModal(),
    );
  }

  static const String _pixelArtLogo = '''
███╗   ██╗██╗██╗  ██╗
████╗  ██║██║╚██╗██╔╝
██╔██╗ ██║██║ ╚███╔╝ 
██║╚██╗██║██║ ██╔██╗ 
██║ ╚████║██║██╔╝ ██╗
╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝''';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompact = size.width < 760;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.of(context).pop();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: isCompact ? size.width * 0.94 : 760,
              maxHeight: size.height * 0.88,
            ),
          decoration: BoxDecoration(
            color: const Color(0xFF000000),
            borderRadius: BorderRadius.circular(NixTokens.radiusSm),
            border: Border.all(
              color: NixColors.accentPrimary.withValues(alpha: 0.9),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: NixColors.accentPrimary.withValues(alpha: 0.25),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header estilo TUI/BTOP
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: NixColors.accentPrimary.withValues(alpha: 0.18),
                  border: Border(
                    bottom: BorderSide(
                      color: NixColors.accentPrimary.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '┌─ NIX // AJUDA DO SISTEMA (BTOP STYLE) ──────────────────────────',
                      style: TextStyle(
                        color: NixColors.accentPrimary,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.2),
                          border: Border.all(color: Colors.redAccent, width: 0.8),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          '[X] Fechar (Esc)',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Conteúdo rolável
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Banner Superior: Pixel Art Logo + Resumo Soberano
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF050508),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: NixColors.surfaceBorder,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              _pixelArtLogo,
                              style: TextStyle(
                                color: NixColors.accentPrimary,
                                fontFamily: 'monospace',
                                fontSize: 13,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'NIX SOVEREIGN ECOSYSTEM',
                                    style: TextStyle(
                                      color: NixColors.textPrimary,
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Terminal Nativo Retrofuturista · AMOLED · Fail-Closed\n'
                                    'Zero Mocks · Zero Telemetria · 100% Criptografia Soberana\n'
                                    'Privacidade Absoluta em Tor Onion v3 e Redes Mesh Off-Grid',
                                    style: TextStyle(
                                      color: NixColors.textSecondary,
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Tabela 1: Navegação dos 10 Workspaces
                      _buildSectionHeader('WORKSPACES & ATALHOS DIRETOS (1-0)'),
                      const SizedBox(height: 8),
                      _buildShortcutTable([
                        ('1', '01 Home', 'Dashboard de hardware, nó soberano e logs do sistema'),
                        ('2', '02 Chats', 'Conversas E2EE estilo Telegram (mensagens salvas e privadas)'),
                        ('3', '03 Groups', 'Espaços comunitários, canais de discussão e fóruns'),
                        ('4', '04 Library', 'Acervo de livros, mangás, ComicInfo.xml e leitores'),
                        ('5', '05 Media', 'Indexador de mídia, fontes FMHY/MovieBox e MPD'),
                        ('6', '06 Downloads', 'Gerenciador com Torlink, Aria2, SpotDL e Torrent FTS5'),
                        ('7', '07 Archive', 'Cofre cifrado pessoal com SQLCipher e Argon2id'),
                        ('8', '08 Crypto', 'Carteira e mercado P2P Monero (XMR) e Bitcoin testnet'),
                        ('9', '09 Off-grid', 'Comunicação mesh via Bluetooth BLE e rádio LoRa'),
                        ('0', '10 Settings', 'Configurações de tema, wallpapers, Tor e chaves'),
                      ]),
                      const SizedBox(height: 18),

                      // Tabela 2: Comandos Rápidos Globais
                      _buildSectionHeader('COMANDOS & INTERAÇÃO (TECLADO & MOUSE)'),
                      const SizedBox(height: 8),
                      _buildShortcutTable([
                        ('Shift + ?', 'Ajuda Global', 'Abre este painel de atalhos e documentação'),
                        ('w', 'Wall: MatrixRain', 'Alterna fundo dinâmico Matrix rain / Wallpaper'),
                        ('t', 'Tema Visual', 'Alterna tema de alto contraste (AMOLED, Violet, Cyan)'),
                        ('Ctrl + K', 'Comandos', 'Abre a Paleta de Comandos Soberana unificada'),
                        ('Clique / Scroll', 'Mouse Ativo', 'Interação fluida com todas as abas, botões e listas'),
                        ('Enter', 'Enviar / Ação', 'Envia mensagem cifrada ou confirma ação pendente'),
                        ('c / 📎', 'Anexar Arquivo', 'Seletor de arquivos locais cifrados com hash SHA-256'),
                        ('v / 🎙️', 'Gravar Voz', 'Grava e cifra notas de áudio diretamente para o par'),
                        ('Esc', 'Cancelar / Voltar', 'Fecha modais, menus suspensos ou cancela edição'),
                      ]),
                      const SizedBox(height: 18),

                      // Tabela 3: Auditoria Criptográfica
                      _buildSectionHeader('AUDITORIA DE SEGURANÇA & PARÂMETROS CRIPTOGRÁFICOS'),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF040608),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: NixColors.surfaceBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildAuditRow('Identidade:', 'Ed25519 (256-bit) + Kyber-1024 pós-quântico'),
                            _buildAuditRow('Cifra de Trânsito:', 'XChaCha20-Poly1305 + Double Ratchet E2EE'),
                            _buildAuditRow('Cofre Local:', 'SQLCipher (AES-256-CBC) derivado com Argon2id'),
                            _buildAuditRow('Transporte:', 'Tor Onion v3 fail-closed (SOCKS5 127.0.0.1:9050)'),
                            _buildAuditRow('Mesh Off-Grid:', 'Sockets diretos BLE / LoRa (sem dependência de nuvem)'),
                            _buildAuditRow('Telemetria:', 'ZERO pacotes externos · Provedores domésticos bloqueados'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Rodapé com botão de fechar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: NixColors.surfaceDock,
                  border: Border(
                    top: BorderSide(color: NixColors.surfaceBorder),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pressione [Esc] para fechar ou clique fora do diálogo',
                      style: TextStyle(
                        color: NixColors.textMuted,
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: NixColors.accentPrimary,
                        foregroundColor: NixColors.onAccent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      icon: const Icon(Icons.check, size: 14),
                      label: const Text(
                        'Entendido (Esc)',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 14,
          color: NixColors.accentPrimary,
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: NixColors.accentPrimary,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            fontSize: 11.5,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }

  Widget _buildShortcutTable(List<(String, String, String)> items) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF040608),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: i.isEven
                  ? Colors.transparent
                  : NixColors.surfaceActive.withValues(alpha: 0.15),
              child: Row(
                children: [
                  Container(
                    width: 80,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: NixColors.surfaceActive.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: NixColors.accentPrimary.withValues(alpha: 0.4),
                        width: 0.7,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        items[i].$1,
                        style: TextStyle(
                          color: NixColors.accentPrimary,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 130,
                    child: Text(
                      items[i].$2,
                      style: TextStyle(
                        color: NixColors.textPrimary,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      items[i].$3,
                      style: TextStyle(
                        color: NixColors.textSecondary,
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i < items.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: NixColors.surfaceBorder.withValues(alpha: 0.4),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAuditRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: NixColors.textSecondary,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: NixColors.accentGreen,
                fontFamily: 'monospace',
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
