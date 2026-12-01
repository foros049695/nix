import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/models/channel.dart';
import 'package:nix_client/core/models/cultural_item.dart';
import 'package:nix_client/core/models/direct_message.dart';
import 'package:nix_client/main.dart';
import 'package:nix_client/state/nix_state.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'Home unifies Chats + Dashboard + Embedded Pager and preserves conversation state on return',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final state = NixState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const NixApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    // Abre Home (01 Home unificado)
    await tester.tap(find.byKey(const Key('workspace_tab_home')));
    await tester.pumpAndSettle();

    // Não existe mais workspace duplicado 02 Chats separado no Dock
    expect(find.byKey(const Key('workspace_tab_chats')), findsNothing);
    // Lista lateral de conversas + Dashboard central + Pager interativo aparecem juntos
    expect(find.byKey(const Key('home_sidebar_navigation')), findsOneWidget);
    expect(find.byKey(const Key('embedded_dashboard_pager')), findsOneWidget);

    // Seleciona Mensagens Salvas: substitui o Dashboard central pelo chat
    await tester.tap(find.byKey(const Key('home_tile_saved_messages')));
    await tester.pumpAndSettle();
    expect(state.homeSubTab, equals(HomeSubTab.directChat));
    expect(find.byKey(const Key('embedded_dashboard_pager')), findsNothing);

    state.sendDirectMessage('Mensagem persistida no estado da Home 🚀🇧🇷');
    await tester.pumpAndSettle();
    expect(find.textContaining('Mensagem persistida no estado da Home'), findsWidgets);

    // Retorna ao Dashboard sem perder a conversa selecionada nem mensagens
    await tester.tap(find.byKey(const Key('dm_back_to_dashboard_button')));
    await tester.pumpAndSettle();
    expect(state.homeSubTab, equals(HomeSubTab.dashboard));
    expect(state.selectedDm?.isSavedMessages, isTrue);
    expect(find.byKey(const Key('embedded_dashboard_pager')), findsOneWidget);
    expect(
      state.savedMessagesThread.messages
          .any((m) => m.text.contains('Mensagem persistida no estado da Home')),
      isTrue,
    );
  });

  testWidgets(
      'Groups horizontal scrolling, 35 groups + 35 channels navigation, and stale CulturalWorkSheet auto-closing',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final state = NixState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const NixApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    // Abre uma ficha cultural em Media
    state.openMediaIndexArea();
    await tester.pumpAndSettle();
    state.openWorkDetail(
      const CulturalItem(
        id: 'test_work_stale',
        title: 'Ficha Temporaria Teste',
        creatorOrYear: '2026',
        category: CulturalCategory.manga,
        monogram: 'F',
      ),
    );
    await tester.pumpAndSettle();
    expect(state.activeWorkDetail, isNotNull);

    // Ao trocar para Groups, a ficha cultural da obra fecha automaticamente!
    state.openSpacesArea();
    await tester.pumpAndSettle();
    expect(state.activeWorkDetail, isNull);
    expect(find.text('Ficha Temporaria Teste'), findsNothing);

    // Cria 32 novos grupos e 32 canais adicionais
    for (var i = 1; i <= 32; i++) {
      state.createSpace(
        name: 'Grupo Soberano $i',
        description: 'Grupo de teste $i',
        emoji: '🛡️',
      );
    }
    for (var c = 1; c <= 32; c++) {
      state.createChannel(
        name: 'canal-tatico-$c',
        type: ChannelType.text,
        topic: 'Tópico $c',
        category: 'OPERAÇÕES',
      );
    }
    await tester.pumpAndSettle();

    expect(state.spaces.length, greaterThanOrEqualTo(32));
    expect(state.currentSpace.channels.length, greaterThanOrEqualTo(33));

    // Verifica que a faixa horizontal de grupos e os botões de navegação e grade completa existem
    expect(find.byKey(const Key('horizontal_spaces_strip')), findsOneWidget);
    expect(find.byKey(const Key('spaces_all_dialog_button')), findsOneWidget);

    // Abre modal de todos os grupos, filtra pelo Grupo Soberano 1 e seleciona
    await tester.tap(find.byKey(const Key('spaces_all_dialog_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('all_spaces_search_input')),
      'Grupo Soberano 17',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grupo Soberano 17').last);
    await tester.pumpAndSettle();
    expect(state.currentSpace.name, equals('Grupo Soberano 17'));
  });
}
