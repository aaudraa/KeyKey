import 'dart:io';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_field_border.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_menu.dart';

/// WCAG bağıl parlaklığı.
double luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

/// WCAG kontrast oranı.
double contrast(Color a, Color b) {
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Yarı saydam [fg]'nin opak [bg] üstündeki görünen rengi.
Color over(Color bg, Color fg) {
  final a = fg.a;
  double mix(double b, double f) => b * (1 - a) + f * a;
  return Color.from(
    alpha: 1,
    red: mix(bg.r, fg.r),
    green: mix(bg.g, fg.g),
    blue: mix(bg.b, fg.b),
  );
}

void main() {
  group('sabit renkler', () {
    // Faz 4 yeni tasarım: renkler tasarım belgesinin "Renkler" tablosundan.
    test('açık tema', () {
      final theme = AppTheme.light;
      final glass = theme.extension<KkGlass>()!;
      expect(theme.colorScheme.onSurface, const Color(0xFF161616));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF5E5E62));
      expect(theme.colorScheme.error, const Color(0xFFC9302C));
      expect(glass.ground, const Color(0xFFF7F6F3));
      expect(glass.fill, const Color(0xFFFFFFFF));
      expect(glass.surface2, const Color(0xFFECEBE7));
      expect(glass.muted, const Color(0xFF5E5E62));
      expect(glass.brand, const Color(0xFFF26B1D));
      expect(glass.onBrand, const Color(0xFF1A0D05));
      expect(glass.good, const Color(0xFF1E7A4C));
      expect(glass.warn, const Color(0xFF9A6400));
      expect(glass.accent, theme.colorScheme.onSurface);
    });

    test('koyu tema', () {
      final theme = AppTheme.dark;
      final glass = theme.extension<KkGlass>()!;
      expect(theme.colorScheme.onSurface, const Color(0xFFF2F2F3));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFFA6A6AD));
      expect(theme.colorScheme.error, const Color(0xFFFF7B72));
      expect(glass.ground, const Color(0xFF121214));
      expect(glass.fill, const Color(0xFF1C1C1F));
      expect(glass.surface2, const Color(0xFF26262A));
      expect(glass.muted, const Color(0xFFA6A6AD));
      expect(glass.brand, const Color(0xFFFF8A4C));
      expect(glass.onBrand, const Color(0xFF1A0D05));
      expect(glass.good, const Color(0xFF8EDDB4));
      expect(glass.warn, const Color(0xFFFFC46B));
      expect(glass.accent, theme.colorScheme.onSurface);
    });

    test('cam renkleri belgedeki gibi', () {
      final dark = AppTheme.dark.extension<KkGlass>()!;
      final light = AppTheme.light.extension<KkGlass>()!;
      expect(dark.navFill, const Color.fromRGBO(40, 40, 44, 0.58));
      expect(light.navFill, const Color.fromRGBO(255, 255, 255, 0.66));
      expect(dark.panelFill, const Color.fromRGBO(34, 34, 38, 0.72));
      expect(light.panelFill, const Color.fromRGBO(255, 255, 255, 0.74));
      expect(dark.lens, const Color.fromRGBO(255, 255, 255, 0.16));
      expect(light.lens, const Color.fromRGBO(0, 0, 0, 0.07));
      expect(dark.glow, const Color.fromRGBO(255, 138, 76, 0.30));
      expect(light.glow, const Color.fromRGBO(242, 107, 29, 0.18));
    });

    test('zemin saydam, ekranlar kendi zeminini çizer', () {
      expect(AppTheme.light.scaffoldBackgroundColor.a, 0);
      expect(AppTheme.dark.scaffoldBackgroundColor.a, 0);
    });

    test('simge turuncusu ayrı tutuluyor', () {
      expect(KkColors.brandOrange, const Color(0xFFF26B1D));
    });
  });

  for (final (name, theme) in [
    ('açık', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    group('$name tema kontrastı', () {
      final scheme = theme.colorScheme;
      final glass = theme.extension<KkGlass>()!;
      // Yazının durabileceği bütün düz yüzeyler.
      final grounds = [glass.ground, glass.fill, glass.surface2, glass.raised];

      test('açılan yüzeyler dolu, cam yalnızca alt menüde', () {
        expect(glass.raised.a, 1.0);
        if (theme.brightness == Brightness.dark) {
          // Koyu temada kartların üstünde açılan yüzey ayrı seçilsin.
          expect(glass.raised, isNot(glass.fill));
        }
      });

      for (final (role, color) in [
        ('yazı', scheme.onSurface),
        ('ikincil yazı', scheme.onSurfaceVariant),
      ]) {
        test('$role zeminin ve kartın her yerinde okunur', () {
          for (final bg in grounds) {
            expect(
              contrast(color, bg),
              greaterThanOrEqualTo(4.5),
              reason: '$bg',
            );
          }
        });
      }

      // Hata yazısı kutunun altında, zeminde ya da grup kutusunda durur;
      // yüzey 2'nin (metin kutusu) üstünde yalnızca hata çerçevesi var.
      test(
        'hata yazısı zeminde ve yüzeyde okunur, çerçevesi kutuda görünür',
        () {
          for (final bg in [glass.ground, glass.fill, glass.raised]) {
            expect(
              contrast(scheme.error, bg),
              greaterThanOrEqualTo(4.5),
              reason: '$bg',
            );
          }
          expect(
            contrast(scheme.error, glass.surface2),
            greaterThanOrEqualTo(3.0),
          );
        },
      );

      test('alt menü camı kartlardan saydam, simgeleri yine okunur', () {
        // Menü altından kayan içerik bulanık da olsa görünsün.
        expect(glass.navFill.a, lessThan(0.7));
        for (final bg in grounds) {
          final bar = over(bg, glass.navFill);
          expect(
            contrast(scheme.onSurface, bar),
            greaterThanOrEqualTo(4.5),
            reason: '$bg',
          );
          expect(
            contrast(glass.accent, over(bar, glass.lens)),
            greaterThanOrEqualTo(3.0),
            reason: '$bg',
          );
        }
      });

      test('vurgulu simge her yerde görünür', () {
        for (final bg in grounds) {
          expect(
            contrast(glass.accent, bg),
            greaterThanOrEqualTo(3.0),
            reason: '$bg',
          );
        }
      });

      test('turuncu düğmenin yazısı okunur', () {
        expect(contrast(glass.onBrand, glass.brand), greaterThanOrEqualTo(4.5));
      });

      test('ince turuncu çizgi (2FA halkası) her yerde görünür', () {
        for (final bg in grounds) {
          expect(
            contrast(glass.brandStroke, bg),
            greaterThanOrEqualTo(3.0),
            reason: '$bg',
          );
        }
      });

      test('ana düğme mürekkep renginde hap, turuncu değil', () {
        final style = theme.filledButtonTheme.style!;
        expect(style.minimumSize?.resolve({}), const Size(64, 56));
        expect(style.shape?.resolve({}), const StadiumBorder());
        final bg = style.backgroundColor!.resolve({});
        expect(bg, scheme.onSurface);
        expect(bg, isNot(glass.brand));
        expect(style.foregroundColor?.resolve({}), scheme.onPrimary);
        expect(contrast(scheme.onPrimary, scheme.onSurface), greaterThan(7));
      });

      test('ikincil düğme yüzey 2 dolgulu, çerçevesiz hap', () {
        final style = theme.outlinedButtonTheme.style!;
        expect(style.backgroundColor?.resolve({}), glass.surface2);
        expect(style.side?.resolve({}), BorderSide.none);
        expect(style.shape?.resolve({}), const StadiumBorder());
      });

      test('metin kutusu yüzey 2 dolgulu, odakta 2 px mürekkep çerçeve', () {
        final input = theme.inputDecorationTheme;
        expect(input.fillColor, glass.surface2);
        final focused = input.focusedBorder! as KkFieldBorder;
        expect(focused.borderSide.color, scheme.onSurface);
        expect(focused.borderSide.width, 2);
        expect(focused.borderRadius, BorderRadius.circular(16));
        final error = input.errorBorder! as KkFieldBorder;
        expect(error.borderSide.color, scheme.error);
      });

      test('iyi ve dikkat renkleri yüzeyde okunur', () {
        for (final bg in [glass.fill, glass.ground]) {
          expect(contrast(glass.good, bg), greaterThanOrEqualTo(4.5));
          expect(contrast(glass.warn, bg), greaterThanOrEqualTo(4.5));
        }
      });

      test('hata düğmesinin yazısı okunur', () {
        expect(
          contrast(scheme.onError, scheme.error),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('seçili anahtar siyah-beyaz', () {
        final track = theme.switchTheme.trackColor!.resolve({
          WidgetState.selected,
        });
        expect(track, scheme.onSurface);
      });
    });
  }

  test("Android'de form sayfaları tahmini geri hareketiyle kayar", () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      expect(
        theme.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<RootPredictiveBackTransitions>(),
      );
    }
  });

  test('ana etkinlik tahmini geri hareketine açık', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final main = RegExp(r'<activity\s+android:name="\.MainActivity"[^>]*>')
        .firstMatch(manifest)!
        .group(0)!;
    expect(main, contains('android:enableOnBackInvokedCallback="true"'));
  });

  test('durum çubuğu simgeleri zemine göre: açıkta koyu, koyuda açık', () {
    // Üst çubuk saydam; Flutter saydam rengi koyu sayıp simgeleri beyaz
    // yapıyordu (emülatör, Görev 9).
    expect(
      AppTheme.light.appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.dark,
    );
    expect(
      AppTheme.dark.appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.light,
    );
  });

  // Windows görünümü (resources/docs/windows-gorunumu.md): Fluent'in yazı
  // tipi, renkleri ve sıkı ölçüleri. Android teması değişmez.
  group('Windows teması', () {
    for (final (name, theme, dark) in [
      ('açık', AppTheme.fluentLight, false),
      ('koyu', AppTheme.fluentDark, true),
    ]) {
      test('$name: üst çubuk düğmeleri 32, köşe 4, dolgusuz', () {
        final glass = theme.extension<KkGlass>()!;
        final style = kkCircleButtonStyle(glass, 52);
        expect(style.fixedSize?.resolve({}), const Size.square(32));
        expect(style.backgroundColor?.resolve({}), Colors.transparent);
        expect(
          (style.shape?.resolve({}))! as RoundedRectangleBorder,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        );
        expect(style.tapTargetSize, MaterialTapTargetSize.shrinkWrap);
        // Telefonda değişmedi.
        final phone = kkCircleButtonStyle(
          AppTheme.light.extension<KkGlass>()!,
          52,
        );
        expect(phone.shape?.resolve({}), isA<CircleBorder>());
      });

      test('$name: metin kutusu köşe 4, etiket çizginin üstüne binmez', () {
        final input = theme.inputDecorationTheme;
        final enabled = input.enabledBorder! as KkFieldBorder;
        expect(enabled.borderRadius, BorderRadius.circular(4));
        expect(enabled.borderSide.width, 1);
        final focused = input.focusedBorder! as KkFieldBorder;
        expect(focused.borderSide.width, 2);
        expect(focused.borderSide.color, theme.extension<KkGlass>()!.brand);
      });

      test('$name: kart köşesi 8, kapalı anahtarın izi görünür', () {
        final glass = theme.extension<KkGlass>()!;
        expect(glass.cardRadius, 8);
        expect(AppTheme.light.extension<KkGlass>()!.cardRadius, 24);
        final outline = theme.switchTheme.trackOutlineColor!;
        expect(outline.resolve({}), isNot(Colors.transparent));
        expect(outline.resolve({WidgetState.selected}), Colors.transparent);
      });

      test('$name: Segoe UI, Mica zemini ve katmanlar', () {
        final glass = theme.extension<KkGlass>()!;
        expect(
          theme.textTheme.bodyMedium?.fontFamily,
          'Segoe UI Variable Text',
        );
        expect(
          theme.textTheme.bodyMedium?.fontFamilyFallback,
          contains('Segoe UI'),
        );
        expect(
          glass.ground,
          dark ? const Color(0xFF202020) : const Color(0xFFF3F3F3),
        );
        expect(
          glass.layer,
          dark ? const Color(0xFF272727) : const Color(0xFFF9F9F9),
        );
      });

      test('$name: düğme 32 piksel, köşe 4, ana düğme vurgu renginde', () {
        final glass = theme.extension<KkGlass>()!;
        final style = theme.filledButtonTheme.style!;
        expect(style.minimumSize?.resolve({})?.height, 32);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.shrinkWrap);
        final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(4));
        final fill = style.backgroundColor!.resolve({})!;
        expect(fill, glass.brand);
        final text = style.foregroundColor!.resolve({})!;
        expect(contrast(fill, text), greaterThanOrEqualTo(4.5));
        final outlined = theme.outlinedButtonTheme.style!;
        expect(outlined.minimumSize?.resolve({})?.height, 32);
      });

      // Flutter masaüstünde varsayılan yoğunluğu sıkı (compact) yapar ve bu
      // düğmenin en küçük yüksekliğini 8 piksel düşürür: metinli düğmeler 24
      // pikselde, yanlarındaki 32'lik simge düğmelerinden kısa kalıyordu.
      testWidgets(
        '$name: metinli düğmeler sıkı yoğunlukta da simge düğmeleriyle aynı '
        'boyda (32)',
        (tester) async {
          final windows = theme.copyWith(visualDensity: VisualDensity.compact);
          final glass = windows.extension<KkGlass>()!;
          await tester.pumpWidget(
            MaterialApp(
              theme: windows,
              home: Scaffold(
                body: Row(
                  children: [
                    FilledButton.icon(
                      key: const Key('dolu'),
                      onPressed: () {},
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Parolayı kopyala'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('cizgili'),
                      onPressed: () {},
                      icon: const Icon(Icons.person_outline_rounded),
                      label: const Text('Kullanıcı adı'),
                    ),
                    TextButton(
                      key: const Key('metin'),
                      onPressed: () {},
                      child: const Text('Vazgeç'),
                    ),
                    IconButton(
                      key: const Key('simge'),
                      onPressed: () {},
                      style: kkCircleButtonStyle(glass, 52),
                      icon: const Icon(Icons.edit_rounded),
                    ),
                  ],
                ),
              ),
            ),
          );
          final icon = tester.getSize(find.byKey(const Key('simge'))).height;
          expect(icon, 32);
          for (final key in ['dolu', 'cizgili', 'metin']) {
            expect(
              tester.getSize(find.byKey(Key(key))).height,
              icon,
              reason: key,
            );
          }
        },
      );

      test('$name: yazılar katmanlarda 4.5 kontrast', () {
        final glass = theme.extension<KkGlass>()!;
        for (final bg in [glass.ground, glass.layer, glass.fill]) {
          expect(contrast(theme.colorScheme.onSurface, bg), greaterThan(4.5));
          expect(glass.muted, isNotNull);
          expect(contrast(glass.muted, bg), greaterThanOrEqualTo(4.5));
        }
      });
    }

    test('Android teması Figtree ve hap düğmede kalır', () {
      expect(AppTheme.light.textTheme.bodyMedium?.fontFamily, 'Figtree');
      expect(
        AppTheme.light.filledButtonTheme.style!.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
      expect(
        AppTheme.light.extension<KkGlass>()!.layer,
        AppTheme.light.extension<KkGlass>()!.ground,
      );
    });
  });
}
