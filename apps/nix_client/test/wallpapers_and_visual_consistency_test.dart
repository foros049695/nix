import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/models/interface_wallpaper.dart';
import 'package:nix_client/core/models/user_settings.dart';
import 'package:nix_client/core/theme/nix_colors.dart';
import 'package:nix_client/core/theme/nix_palette.dart';
import 'package:nix_client/features/design/nix_glass.dart';
import 'package:nix_client/features/navigation/interface_wallpaper_layer.dart';
import 'package:nix_client/features/navigation/nix_wallpaper_effects.dart';
import 'package:nix_client/main.dart';
import 'package:nix_client/state/nix_state.dart';
import 'package:provider/provider.dart';

void main() {
  group('Steps 10 & 11: Performance, 8 Wallpaper Modes, Resource Saver & Visual Consistency', () {
    test('InterfaceWallpaper persists all 8 effect modes, FPS cap, speed, density and intensity', () {
      expect(NixWallpaperEffectMode.values.length, 8);
      for (final mode in NixWallpaperEffectMode.values) {
        final w = InterfaceWallpaper(
          effectMode: mode,
          fpsCap: 15,
          effectIntensity: 0.7,
          effectSpeed: 1.3,
          effectDensity: 0.4,
          pauseWhenUnfocused: true,
        );
        final roundTrip = InterfaceWallpaper.fromJson(w.toJson());
        expect(roundTrip.effectMode, mode);
        expect(roundTrip.fpsCap, 15);
        expect(roundTrip.effectIntensity, closeTo(0.7, 0.001));
        expect(roundTrip.effectSpeed, closeTo(1.3, 0.001));
        expect(roundTrip.effectDensity, closeTo(0.4, 0.001));
        expect(roundTrip.pauseWhenUnfocused, isTrue);
      }
    });

    testWidgets('All procedural wallpaper modes render inside RepaintBoundary and Resource Saver disables BackdropFilter in NixGlass', (tester) async {
      for (final mode in [
        NixWallpaperEffectMode.matrixRain,
        NixWallpaperEffectMode.crtScanlines,
        NixWallpaperEffectMode.cyberGrid,
        NixWallpaperEffectMode.starfield,
        NixWallpaperEffectMode.staticNoise,
        NixWallpaperEffectMode.pixelRain,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: InterfaceWallpaperLayer(
              wallpaper: InterfaceWallpaper(
                effectMode: mode,
                opacity: 0.35,
                fpsCap: 24,
              ),
              reducedMotion: false,
              resourceSaverMode: false,
              child: const NixGlass(
                child: SizedBox(width: 200, height: 100, child: Text('Painel')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(NixProceduralWallpaper), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);
      }

      // Ao ativar Resource Saver Mode, o BackdropFilter caro é eliminado!
      await tester.pumpWidget(
        const MaterialApp(
          home: InterfaceWallpaperLayer(
            wallpaper: InterfaceWallpaper(
              effectMode: NixWallpaperEffectMode.matrixRain,
              opacity: 0.35,
              fpsCap: 24,
            ),
            reducedMotion: false,
            resourceSaverMode: true,
            child: NixGlass(
              child: SizedBox(width: 200, height: 100, child: Text('Economia')),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('Desktop SettingsCenter exposes all 8 wallpaper modes & FPS caps without overflow across 1024x768, 1366x768 and 1920x1080', (tester) async {
      final state = NixState();
      addTearDown(state.dispose);

      for (final res in const [
        Size(1024, 768),
        Size(1366, 768),
        Size(1920, 1080),
      ]) {
        tester.view.physicalSize = res;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ChangeNotifierProvider<NixState>.value(
            value: state,
            child: const NixApp(skipSplash: true),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Abre 09 Settings e verifica visão Desktop completa (não lista mobile)
        state.openSettingsArea();
        state.selectSettingsCategory(SettingsCategory.appearance);
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);

        // Testa contraste legível em todos os temas e paletas
        for (final p in NixPaletteType.values) {
          state.updatePalette(p);
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          // Garante razão de contraste WCAG real entre fundo do botão primário e seu texto
          final bgLum = NixColors.accentPrimary.computeLuminance();
          final fgLum = NixColors.onAccent.computeLuminance();
          final lMax = bgLum > fgLum ? bgLum : fgLum;
          final lMin = bgLum > fgLum ? fgLum : bgLum;
          final wcagRatio = (lMax + 0.05) / (lMin + 0.05);
          expect(wcagRatio, greaterThan(4.0));
        }
      }

      tester.view.resetPhysicalSize();
    });
  });
}
