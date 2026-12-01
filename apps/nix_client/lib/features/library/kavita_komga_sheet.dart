import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/media/kavita_komga_client.dart';
import '../../core/models/cultural_item.dart';
import '../../state/nix_state.dart';

/// Painel e Guia Interativo Completo de Integração **Kavita & Komga** (Seção 09).
///
/// Inclui:
/// - Configuração real de URL, API Key ou Usuário/Senha (cifrados via SQLCipher `PreferencesRepository`).
/// - Estados reais de conexão (`conectado`, `desconectado`, `configurando`, `sincronizando`, `erro`).
/// - Seleção de bibliotecas, teste de conexão real, disparo de scan remoto, sincronização de capas/metadados/progresso
///   e abertura da obra ou painel no navegador externo.
/// - Guia interativo completo em 7 seções práticas.
class KavitaKomgaIntegrationSheet extends StatefulWidget {
  final BookServerKind initialKind;
  final CulturalItem? relatedItem;

  const KavitaKomgaIntegrationSheet({
    super.key,
    this.initialKind = BookServerKind.kavita,
    this.relatedItem,
  });

  static Future<void> show(
    BuildContext context, {
    BookServerKind initialKind = BookServerKind.kavita,
    CulturalItem? relatedItem,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => KavitaKomgaIntegrationSheet(
        initialKind: initialKind,
        relatedItem: relatedItem,
      ),
    );
  }

  @override
  State<KavitaKomgaIntegrationSheet> createState() =>
      _KavitaKomgaIntegrationSheetState();
}

class _KavitaKomgaIntegrationSheetState
    extends State<KavitaKomgaIntegrationSheet> {
  final KavitaKomgaManager _manager = KavitaKomgaManager.instance;
  late BookServerKind _selectedKind;
  int _activeTab = 0; // 0: Conexão & Sincronização, 1: Guia Completo (7 Seções)

  late TextEditingController _urlCtrl;
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _userCtrl;
  late TextEditingController _passCtrl;
  String? _selectedLibraryId;
  bool _obscureSecrets = true;

  @override
  void initState() {
    super.initState();
    _selectedKind = widget.initialKind;
    _urlCtrl = TextEditingController();
    _apiKeyCtrl = TextEditingController();
    _userCtrl = TextEditingController();
    _passCtrl = TextEditingController();
    _manager.addListener(_onManagerUpdate);
    _initFromVault();
  }

  Future<void> _initFromVault() async {
    final repo = context.read<NixState>().preferencesRepo;
    await _manager.loadFromRepository(repo);
    _loadFieldsForKind(_selectedKind);
  }

  void _loadFieldsForKind(BookServerKind kind) {
    final p = _manager.profileFor(kind);
    _urlCtrl.text = p.baseUrl.isNotEmpty
        ? p.baseUrl
        : 'http://127.0.0.1:${kind.defaultPort}';
    _apiKeyCtrl.text = p.apiKey;
    _userCtrl.text = p.username;
    _passCtrl.text = p.password;
    _selectedLibraryId = p.selectedLibraryId;
    if (mounted) setState(() {});
  }

  void _onManagerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _manager.removeListener(_onManagerUpdate);
    _urlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  BookServerProfile _draftProfile() {
    return BookServerProfile(
      kind: _selectedKind,
      baseUrl: _urlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      username: _userCtrl.text.trim(),
      password: _passCtrl.text,
      selectedLibraryId: _selectedLibraryId,
    );
  }

  Future<void> _saveCredentials() async {
    final nixState = context.read<NixState>();
    await _manager.saveProfile(
      _draftProfile(),
      repo: nixState.preferencesRepo,
    );
  }

  Future<void> _testConnection() async {
    await _saveCredentials();
    final ok = await _manager.testConnectionAndLoadLibraries(_selectedKind);
    if (!mounted) return;
    final libs = _manager.librariesFor(_selectedKind);
    if (ok && _selectedLibraryId == null && libs.isNotEmpty) {
      setState(() => _selectedLibraryId = libs.first.id);
      await _saveCredentials();
    }
  }

  Future<void> _syncNow() async {
    final nixState = context.read<NixState>();
    await _saveCredentials();
    try {
      final items = await _manager.syncLibrarySeries(
        _selectedKind,
        libraryId: _selectedLibraryId,
      );
      for (final item in items) {
        nixState.addCulturalItem(item);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${items.length} série(s) sincronizada(s) de ${_selectedKind.label} para a Library & Media!',
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao sincronizar: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _triggerScan() async {
    await _saveCredentials();
    final ok = await _manager.triggerServerLibraryScan(
      _selectedKind,
      libraryId: _selectedLibraryId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Escaneamento remoto iniciado em ${_selectedKind.label}!'
              : (_manager.messageFor(_selectedKind) ?? 'Falha ao iniciar scan.'),
        ),
      ),
    );
  }

  Future<void> _openInBrowser() async {
    final profile = _draftProfile();
    if (profile.normalizedBaseUrl.isEmpty) return;
    String targetUrl = profile.normalizedBaseUrl;
    final rel = widget.relatedItem;
    if (rel != null) {
      if (_selectedKind == BookServerKind.kavita && rel.kavitaSeriesId != null) {
        targetUrl = _manager.webUrlForSeries(
          BookServerKind.kavita,
          rel.kavitaSeriesId!,
        );
      } else if (_selectedKind == BookServerKind.komga &&
          rel.komgaSeriesId != null) {
        targetUrl = _manager.webUrlForSeries(
          BookServerKind.komga,
          rel.komgaSeriesId!,
        );
      }
    }
    try {
      if (Platform.isLinux) {
        await Process.start('xdg-open', [targetUrl], mode: ProcessStartMode.detached);
      } else if (Platform.isMacOS) {
        await Process.start('open', [targetUrl], mode: ProcessStartMode.detached);
      } else if (Platform.isWindows) {
        await Process.start(
          'cmd',
          ['/c', 'start', '', targetUrl],
          mode: ProcessStartMode.detached,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir navegador: $e')),
      );
    }
  }

  Color _statusBadgeColor(BookServerConnectionStatus st) => switch (st) {
        BookServerConnectionStatus.connected => const Color(0xFF34D399),
        BookServerConnectionStatus.configuring => const Color(0xFF38BDF8),
        BookServerConnectionStatus.syncing => const Color(0xFFA78BFA),
        BookServerConnectionStatus.error => const Color(0xFFF87171),
        BookServerConnectionStatus.disconnected => const Color(0xFF94A3B8),
      };

  @override
  Widget build(BuildContext context) {
    final status = _manager.statusFor(_selectedKind);
    final statusMsg = _manager.messageFor(_selectedKind);
    final statusColor = _statusBadgeColor(status);
    final libraries = _manager.librariesFor(_selectedKind);

    return Dialog(
      backgroundColor: const Color(0xFF0B0A14),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF6D28D9)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho com Estado Real de Conexão
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF121022),
                border: Border(bottom: BorderSide(color: Color(0xFF2E2248))),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.dns_rounded,
                    color: Color(0xFFA78BFA),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'INTEGRAÇÃO REAL KAVITA & KOMGA // SERVIDORES DE LEITURA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontFamily: 'NixMono',
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    key: Key('server_status_badge_${_selectedKind.slug}'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      '${_selectedKind.label.toUpperCase()}: ${status.code.toUpperCase()}',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10.5,
                        fontFamily: 'NixMono',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF94A3B8),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Abas: Configuração & Sync vs Guia Prático em 7 Seções
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              color: const Color(0xFF100E1B),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    key: const Key('kavita_komga_tab_config'),
                    label: const Text('Configurar, Testar & Sincronizar'),
                    selected: _activeTab == 0,
                    selectedColor: const Color(0xFF7C3AED),
                    onSelected: (_) => setState(() => _activeTab = 0),
                  ),
                  ChoiceChip(
                    key: const Key('kavita_komga_tab_guide'),
                    label: const Text('Guia Passo a Passo (7 Seções)'),
                    selected: _activeTab == 1,
                    selectedColor: const Color(0xFF0891B2),
                    onSelected: (_) => setState(() => _activeTab = 1),
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    key: const Key('select_server_kavita'),
                    label: const Text('Kavita (:5000)'),
                    selected: _selectedKind == BookServerKind.kavita,
                    selectedColor: const Color(0xFF059669),
                    onSelected: (_) {
                      _selectedKind = BookServerKind.kavita;
                      _loadFieldsForKind(BookServerKind.kavita);
                    },
                  ),
                  ChoiceChip(
                    key: const Key('select_server_komga'),
                    label: const Text('Komga (:25600)'),
                    selected: _selectedKind == BookServerKind.komga,
                    selectedColor: const Color(0xFF059669),
                    onSelected: (_) {
                      _selectedKind = BookServerKind.komga;
                      _loadFieldsForKind(BookServerKind.komga);
                    },
                  ),
                ],
              ),
            ),

            Expanded(
              child: _activeTab == 0
                  ? _buildConfigurationTab(libraries, statusMsg, statusColor)
                  : _buildSevenSectionGuideTab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigurationTab(
    List<RemoteBookLibrary> libraries,
    String? statusMsg,
    Color statusColor,
  ) {
    final isSyncing =
        _manager.statusFor(_selectedKind) == BookServerConnectionStatus.syncing;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (statusMsg != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: statusColor.withValues(alpha: 0.45)),
              ),
              child: Text(
                statusMsg,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontFamily: 'NixMono',
                ),
              ),
            ),

          TextField(
            key: const Key('book_server_url_field'),
            controller: _urlCtrl,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontFamily: 'NixMono',
            ),
            decoration: InputDecoration(
              labelText:
                  'URL do Servidor ${_selectedKind.label} (ex: http://127.0.0.1:${_selectedKind.defaultPort})',
              labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            key: const Key('book_server_apikey_field'),
            controller: _apiKeyCtrl,
            obscureText: _obscureSecrets,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontFamily: 'NixMono',
            ),
            decoration: InputDecoration(
              labelText: _selectedKind == BookServerKind.kavita
                  ? 'API Key / OPDS Key do Kavita (Recomendado)'
                  : 'X-API-Key do Komga (Recomendado)',
              labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
              border: const OutlineInputBorder(),
              isDense: true,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureSecrets
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: const Color(0xFF94A3B8),
                ),
                onPressed: () =>
                    setState(() => _obscureSecrets = !_obscureSecrets),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _userCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Usuário / E-mail (alternativo à API Key)',
                    labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _passCtrl,
                  obscureText: _obscureSecrets,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Senha (cifrada em SQLCipher local)',
                    labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Seletor de Biblioteca Remota carregada
          if (libraries.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              value: libraries.any((l) => l.id == _selectedLibraryId)
                  ? _selectedLibraryId
                  : null,
              dropdownColor: const Color(0xFF171628),
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
              decoration: const InputDecoration(
                labelText: 'Biblioteca Remota para Sincronizar / Escanear',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todas as bibliotecas autorizadas'),
                ),
                for (final lib in libraries)
                  DropdownMenuItem<String?>(
                    value: lib.id,
                    child: Text('${lib.name} (ID: ${lib.id})'),
                  ),
              ],
              onChanged: (v) {
                setState(() => _selectedLibraryId = v);
                _saveCredentials();
              },
            ),
            const SizedBox(height: 14),
          ],

          // Barra de Ações Reais
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                key: const Key('book_server_save_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDDD6FE),
                  side: const BorderSide(color: Color(0xFF6D28D9)),
                ),
                onPressed: _saveCredentials,
                icon: const Icon(Icons.lock_outline_rounded, size: 16),
                label: const Text('Salvar no Cofre'),
              ),
              ElevatedButton.icon(
                key: const Key('book_server_test_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0891B2),
                  foregroundColor: Colors.white,
                ),
                onPressed: _testConnection,
                icon: const Icon(Icons.network_check_rounded, size: 16),
                label: const Text('Testar Conexão & Listar Bibliotecas'),
              ),
              ElevatedButton.icon(
                key: const Key('book_server_sync_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                ),
                onPressed: isSyncing ? null : _syncNow,
                icon: const Icon(Icons.sync_rounded, size: 16),
                label: Text(
                  isSyncing
                      ? 'Sincronizando...'
                      : 'Sincronizar Capas, Metadados & Progresso',
                ),
              ),
              OutlinedButton.icon(
                key: const Key('book_server_scan_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF34D399),
                  side: const BorderSide(color: Color(0xFF059669)),
                ),
                onPressed: _triggerScan,
                icon: const Icon(Icons.radar_rounded, size: 16),
                label: const Text('Escanear Biblioteca no Servidor'),
              ),
              OutlinedButton.icon(
                key: const Key('book_server_open_web_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFBBF24),
                  side: const BorderSide(color: Color(0xFFD97706)),
                ),
                onPressed: _openInBrowser,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text('Abrir ${_selectedKind.label} no Navegador'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSevenSectionGuideTab() {
    const sections = <(String, String, String?)>[
      (
        '1. O que é Kavita e Komga',
        'Kavita e Komga são servidores auto-hospedados (self-hosted) de código aberto voltados para leitura e catalogação soberana de mangás, HQs, livros e revistas digitais (CBZ, CBR, EPUB e PDF). Ambos indexam metadados locais (ComicInfo.xml e OPF), geram miniaturas de capa e expõem APIs REST autenticadas sem depender de nuvem de terceiros.',
        null,
      ),
      (
        '2. Como instalar localmente',
        'Você pode executar o Kavita (porta padrão 5000) ou o Komga (porta padrão 25600) na própria máquina ou em um servidor doméstico via Docker ou pacote nativo:',
        'docker run -d --name kavita -p 5000:5000 -v ~/Livros:/manga jvmilazz0/kavita:latest\n'
            'docker run -d --name komga -p 25600:25600 -v ~/Livros:/data gotson/komga:latest',
      ),
      (
        '3. Como configurar bibliotecas',
        'Acesse o painel web inicial (http://127.0.0.1:5000 no Kavita ou http://127.0.0.1:25600 no Komga), crie sua conta administrativa local e adicione uma Biblioteca apontando para a pasta onde seus arquivos .cbz, .epub e .pdf estão armazenados.',
        null,
      ),
      (
        '4. Como conectar ao NIX',
        'No Kavita, abra User Settings -> 3rd Party Clients e copie sua API Key. No Komga, abra Account Settings -> API Keys e gere uma chave dedicada para o NIX. Cole a URL e a API Key na aba "Configurar, Testar & Sincronizar"; o NIX armazena o segredo localmente cifrado via SQLCipher.',
        null,
      ),
      (
        '5. Como testar conexão',
        'Clique em "Testar Conexão & Listar Bibliotecas". O NIX executa uma chamada HTTP real autenticada (/api/Library/libraries no Kavita ou /api/v1/libraries no Komga) e atualiza o indicador para CONECTADO ou exibe o diagnóstico HTTP exato em caso de falha.',
        null,
      ),
      (
        '6. Como organizar CBZ, EPUB, PDF e volumes',
        'Mantenha uma pasta por série/obra e nomeie os volumes de forma consistente para detecção automática de volumes e capítulos:',
        'Livros/\n'
            '  ├── Berserk/\n'
            '  │   ├── Berserk v01.cbz   (com ComicInfo.xml interno)\n'
            '  │   └── Berserk v02.cbz\n'
            '  └── Dom Casmurro/\n'
            '      └── Dom Casmurro - Machado de Assis.epub',
      ),
      (
        '7. Como sincronizar capas, metadados e progresso',
        'Use "Escanear Biblioteca no Servidor" após adicionar novos arquivos na pasta e clique em "Sincronizar Capas, Metadados & Progresso". O NIX baixa as capas reais para o cache local de capas e unifica todas as obras entre os ambientes Library e Media.',
        null,
      ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(18),
      itemCount: sections.length,
      itemBuilder: (context, idx) {
        final s = sections[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF131222),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF2B2644)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.$1,
                style: const TextStyle(
                  color: Color(0xFFDDD6FE),
                  fontSize: 13,
                  fontFamily: 'NixMono',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.$2,
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (s.$3 != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF080810),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SelectableText(
                          s.$3!,
                          style: const TextStyle(
                            color: Color(0xFF67E8F9),
                            fontSize: 11,
                            fontFamily: 'NixMono',
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Copiar exemplo',
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 15,
                          color: Color(0xFFA78BFA),
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: s.$3!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Bloco copiado para a área de transferência!'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
