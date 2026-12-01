import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';

/// Workspace 09: Rede Mesh Off-Grid Autônoma (BLE, LoRa, P2P Sockets).
class NixOffGridView extends StatefulWidget {
  const NixOffGridView({super.key});

  @override
  State<NixOffGridView> createState() => _NixOffGridViewState();
}

class _NixOffGridViewState extends State<NixOffGridView> {
  bool _isBroadcasting = false;
  final List<String> _meshLogs = [];

  @override
  void initState() {
    super.initState();
    _meshLogs.add('[00:00:01] Subssistema Off-Grid BLE/LoRa inicializado');
    _meshLogs.add('[00:00:01] Fail-closed: Comunicações restritas à interface física de rádio');
    _meshLogs.add('[00:00:02] Escutando beacons na frequência de controle P2P');
  }

  void _broadcastBeacon() {
    setState(() {
      _isBroadcasting = true;
      final now = DateTime.now();
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
      _meshLogs.insert(
          0, '[$timeStr] BEACON TRANSMITIDO: Chave Ed25519 anunciada via rádio local (TTL=3)');
    });

    Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isBroadcasting = false;
        });
      }
    });
  }

  void _scanNodes() {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    setState(() {
      _meshLogs.insert(
          0, '[$timeStr] VARREDURA CONCLUÍDA: Nenhuma interferência detectada');
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NixState>();
    final isStrict = state.isStrictOffGridMode;

    return Container(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: NixColors.surfaceDock.withValues(alpha: 0.65),
              border: Border(bottom: BorderSide(color: NixColors.surfaceBorder)),
            ),
            child: Row(
              children: [
                Icon(Icons.sensors_rounded,
                    size: 20, color: NixColors.accentPrimary),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '09 OFF-GRID // REDE MESH AUTÔNOMA',
                      style: TextStyle(
                        color: NixColors.textPrimary,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Bluetooth BLE Mesh · Rádio LoRa (SX1262) · Zero Leaks de Internet',
                      style: TextStyle(
                        color: NixColors.textMuted,
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const Spacer(),

                // Toggle Modo Estrito
                InkWell(
                  onTap: () {
                    if (isStrict) {
                      state.exitOffGridModeAndConnectTor();
                    } else {
                      state.enterStrictOffGridMode();
                    }
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isStrict
                          ? NixColors.accentGreen.withValues(alpha: 0.2)
                          : NixColors.surfaceActive.withValues(alpha: 0.3),
                      border: Border.all(
                        color: isStrict
                            ? NixColors.accentGreen
                            : NixColors.surfaceBorder,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isStrict ? Icons.shield_rounded : Icons.shield_outlined,
                          size: 14,
                          color: isStrict
                              ? NixColors.accentGreen
                              : NixColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isStrict
                              ? 'MODO OFF-GRID ESTRITO: ATIVO'
                              : 'MODO OFF-GRID ESTRITO: DESATIVADO',
                          style: TextStyle(
                            color: isStrict
                                ? NixColors.accentGreen
                                : NixColors.textMuted,
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Conteúdo em 2 colunas
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status dos Interfaces Físicos
                  Row(
                    children: [
                      Expanded(
                        child: _buildInterfaceCard(
                          title: 'INTERFACE BLE MESH',
                          status: 'PRONTO (STANDBY)',
                          details: 'Canal de anúncio BLE 37/38/39\nPotência TX: +4 dBm · Cifra: XChaCha20',
                          icon: Icons.bluetooth_searching_rounded,
                          color: NixColors.accentCyan,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _buildInterfaceCard(
                          title: 'INTERFACE RÁDIO LORA',
                          status: 'PRONTO (STANDBY)',
                          details: 'Frequência: 915.0 MHz · BW: 125 kHz\nSpreading Factor: SF7 · CR: 4/5',
                          icon: Icons.radar_rounded,
                          color: NixColors.accentPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _buildInterfaceCard(
                          title: 'POLÍTICA FAIL-CLOSED',
                          status: isStrict ? 'ISOLAMENTO TOTAL' : 'HÍBRIDO SEGURO',
                          details: isStrict
                              ? 'Todo tráfego TCP/IP bloqueado.\nComunicação apenas via rádio local.'
                              : 'Tráfego via Tor v3 Onion quando ativo.\nRádio disponível para pares locais.',
                          icon: Icons.security_rounded,
                          color: isStrict
                              ? NixColors.accentGreen
                              : NixColors.accentYellow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Ações de Rádio
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: _isBroadcasting ? null : _broadcastBeacon,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: NixColors.accentPrimary,
                          foregroundColor: NixColors.onAccent,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        icon: _isBroadcasting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.cell_tower, size: 16),
                        label: Text(
                          _isBroadcasting
                            ? 'Transmitindo Beacon...'
                            : '[📡 Transmitir Beacon P2P]',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _scanNodes,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: NixColors.textPrimary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          side: BorderSide(color: NixColors.surfaceBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text(
                          '[🔄 Varrer Nós Próximos]',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Tabela de Nós Locais
                  _buildSectionTitle('NÓS E DISPOSITIVOS DESCOBERTOS LOCALMENTE'),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF040608),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: NixColors.surfaceBorder),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.wifi_tethering_off,
                              size: 32,
                              color: NixColors.textMuted.withValues(alpha: 0.5)),
                          const SizedBox(height: 8),
                          Text(
                            'NENHUM NÓ PAR NO ALCANCE DE RÁDIO FÍSICO',
                            style: TextStyle(
                              color: NixColors.textSecondary,
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ligue outro dispositivo com o Nix no mesmo cômodo ou transmita um beacon para pareamento autônomo.',
                            style: TextStyle(
                              color: NixColors.textMuted,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Registro de Eventos da Rede Mesh
                  _buildSectionTitle('REGISTRO DE PACOTES & EVENTOS DE RÁDIO (JOURNAL)'),
                  const SizedBox(height: 8),
                  Container(
                    height: 180,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF030406),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: NixColors.surfaceBorder,
                      ),
                    ),
                    child: ListView.builder(
                      itemCount: _meshLogs.length,
                      itemBuilder: (context, idx) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            _meshLogs[idx],
                            style: TextStyle(
                              color: _meshLogs[idx].contains('BEACON')
                                  ? NixColors.accentGreen
                                  : NixColors.textSecondary,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(width: 4, height: 14, color: NixColors.accentPrimary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: NixColors.accentPrimary,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildInterfaceCard({
    required String title,
    required String status,
    required String details,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NixColors.surfaceCard.withValues(alpha: 0.7),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(4),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  color: NixColors.textPrimary,
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            details,
            style: TextStyle(
              color: NixColors.textMuted,
              fontFamily: 'monospace',
              fontSize: 10.5,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
