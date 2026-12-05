import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keykey/app/ui/kk_field_border.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// KeyKey'in renkleri (tasarım belgesi, "Renkler"). Turuncu yalnızca K
/// logosunda, "+"da ve 2FA halkasında; ana düğme mürekkep renginde.
abstract final class KkColors {
  /// Simgedeki ve logodaki turuncu; açık temanın marka rengi.
  static const brandOrange = Color(0xFFF26B1D);

  // Açık tema.
  static const ground = Color(0xFFF7F6F3);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFECEBE7);
  static const ink = Color(0xFF161616);
  static const inkMuted = Color(0xFF5E5E62);
  static const error = Color(0xFFC9302C);
  static const good = Color(0xFF1E7A4C);
  static const warn = Color(0xFF9A6400);

  /// Açık temada ince turuncu çizgi: `brandOrange` zeminde 3:1 tutmuyor.
  static const brandStroke = Color(0xFFC2470C);

  // Koyu tema.
  static const darkGround = Color(0xFF121214);
  static const darkSurface = Color(0xFF1C1C1F);
  static const darkSurface2 = Color(0xFF26262A);
  static const darkInk = Color(0xFFF2F2F3);
  static const darkInkMuted = Color(0xFFA6A6AD);
  static const darkError = Color(0xFFFF7B72);
  static const darkOnError = Color(0xFF2A0A08);
  static const darkGood = Color(0xFF8EDDB4);
  static const darkWarn = Color(0xFFFFC46B);

  /// Koyu temada ⋮ menüsü ve bildirimin dolu rengi.
  static const darkRaised = Color(0xFF2E2E33);
  static const darkBrand = Color(0xFFFF8A4C);

  /// Turuncunun üstündeki simge (iki temada).
  static const onBrand = Color(0xFF1A0D05);
}

abstract final class AppTheme {
  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final ground = isDark ? KkColors.darkGround : KkColors.ground;
    final surface = isDark ? KkColors.darkSurface : KkColors.surface;
    final surface2 = isDark ? KkColors.darkSurface2 : KkColors.surface2;
    final ink = isDark ? KkColors.darkInk : KkColors.ink;
    final onInk = isDark ? KkColors.darkGround : Colors.white;
    final muted = isDark ? KkColors.darkInkMuted : KkColors.inkMuted;
    final error = isDark ? KkColors.darkError : KkColors.error;
    final onError = isDark ? KkColors.darkOnError : Colors.white;
    final brand = isDark ? KkColors.darkBrand : KkColors.brandOrange;

    final glass = KkGlass(
      ground: ground,
      fill: surface,
      surface2: surface2,
      raised: isDark ? KkColors.darkRaised : surface,
      accent: ink,
      muted: muted,
      hairline: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.08)
          : const Color.fromRGBO(0, 0, 0, 0.08),
      border: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.08)
          : const Color.fromRGBO(0, 0, 0, 0.06),
      highlight: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.14)
          : const Color.fromRGBO(255, 255, 255, 0.9),
      shadow: isDark
          ? const Color.fromRGBO(0, 0, 0, 0.5)
          : const Color.fromRGBO(0, 0, 0, 0.14),
      scrim: isDark
          ? const Color.fromRGBO(0, 0, 0, 0.5)
          : const Color.fromRGBO(0, 0, 0, 0.25),
      tint: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.14)
          : const Color.fromRGBO(0, 0, 0, 0.08),
      lens: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.16)
          : const Color.fromRGBO(0, 0, 0, 0.07),
      navFill: isDark
          ? const Color.fromRGBO(40, 40, 44, 0.58)
          : const Color.fromRGBO(255, 255, 255, 0.66),
      panelFill: isDark
          ? const Color.fromRGBO(34, 34, 38, 0.72)
          : const Color.fromRGBO(255, 255, 255, 0.74),
      brand: brand,
      onBrand: KkColors.onBrand,
      brandStroke: isDark ? KkColors.darkBrand : KkColors.brandStroke,
      glow: isDark
          ? const Color.fromRGBO(255, 138, 76, 0.30)
          : const Color.fromRGBO(242, 107, 29, 0.18),
      good: isDark ? KkColors.darkGood : KkColors.good,
      warn: isDark ? KkColors.darkWarn : KkColors.warn,
    );

    final scheme = ColorScheme(
      brightness: brightness,
      primary: ink,
      onPrimary: onInk,
      primaryContainer: glass.tint,
      onPrimaryContainer: ink,
      secondary: ink,
      onSecondary: onInk,
      secondaryContainer: surface2,
      onSecondaryContainer: ink,
      tertiary: ink,
      onTertiary: onInk,
      error: error,
      onError: onError,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surface2,
      surfaceContainerHighest: surface2,
      outline: muted,
      outlineVariant: glass.hairline,
      inverseSurface: ink,
      onInverseSurface: onInk,
      inversePrimary: isDark ? KkColors.ink : KkColors.darkInk,
      shadow: Colors.black,
      scrim: Colors.black,
    );

    const cardRadius = BorderRadius.all(Radius.circular(KkMetrics.cardRadius));
    final base = ThemeData(brightness: brightness, fontFamily: 'Figtree');
    final labelStyle = base.textTheme.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );
    Color disabledInk() => ink.withValues(alpha: 0.38);
    return ThemeData(
      fontFamily: 'Figtree',
      colorScheme: scheme,
      extensions: [glass],
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: surface,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: RootPredictiveBackTransitions()},
      ),
      appBarTheme: AppBarTheme(
        // Çubuk saydam: Flutter saydamı koyu sayıp durum çubuğu simgelerini
        // açık temada da beyaz yapardı.
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: cardRadius),
      ),
      // Etiket kutunun içinde durur, yazmaya başlayınca yukarı kayar; odakta
      // 2 px mürekkep çerçeve (tasarım belgesi, "Metin kutuları").
      inputDecorationTheme: InputDecorationTheme(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        filled: true,
        fillColor: surface2,
        border: const KkFieldBorder(),
        enabledBorder: const KkFieldBorder(),
        disabledBorder: const KkFieldBorder(),
        focusedBorder: KkFieldBorder(
          borderSide: BorderSide(color: ink, width: 2),
        ),
        errorBorder: KkFieldBorder(
          borderSide: BorderSide(color: error, width: 1.5),
        ),
        focusedErrorBorder: KkFieldBorder(
          borderSide: BorderSide(color: error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(64, KkMetrics.buttonHeight),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled) ? surface2 : ink,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? disabledInk() : onInk,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? disabledInk() : onInk,
          ),
          overlayColor: WidgetStatePropertyAll(onInk.withValues(alpha: 0.10)),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      // Çerçeveli düğme artık kullanılmaz: OutlinedButton ikincil düğmedir.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(64, KkMetrics.buttonHeight),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: const WidgetStatePropertyAll(BorderSide.none),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(surface2),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? disabledInk() : ink,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? disabledInk() : ink,
          ),
          overlayColor: WidgetStatePropertyAll(glass.tint),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, KkMetrics.buttonHeightSmall),
          shape: const StadiumBorder(),
          foregroundColor: ink,
          textStyle: base.textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? surface : surface2,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? ink : muted,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: surface2, width: 3)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(
            base.textTheme.labelLarge?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface2,
        selectedColor: glass.tint,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        checkmarkColor: ink,
        labelStyle: TextStyle(color: ink),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onInk : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? ink : surface2,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      // Pencerenin yüzeyini showKkSheet çizer.
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(KkMetrics.sheetRadius),
          ),
        ),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(
        color: glass.hairline,
        space: 1,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(iconColor: muted),
      iconTheme: IconThemeData(color: ink),
    );
  }
}

/// Android 14+ kenardan geri hareketinde yalnızca kök gezgindeki sayfalar
/// (formlar, kilit) parmağı izler.
///
/// Flutter hareketi kabul eden bütün sayfalara verir ve her birini kapatır;
/// sekmelerdeki gezginlerde ve formun altında görünmeyen sayfalar da kabul
/// ediyordu. Sekme sayfaları aynı geçişi düğmeyle gelmiş gibi
/// oynar; hareket yönlendiriciye düşer, o da yalnızca en üstteki sayfayı
/// kapatır ve PopScope sorularını sorar.
class RootPredictiveBackTransitions extends PageTransitionsBuilder {
  const new();

  static const _predictive = PredictiveBackPageTransitionsBuilder();
  static const _plain = FadeForwardsPageTransitionsBuilder();

  // Süre her sayfada aynı kalır; MaterialPage bunu kurucudan okur.
  @override
  Duration get transitionDuration => _predictive.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _predictive.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final root = Navigator.maybeOf(context, rootNavigator: true);
    final builder = route.navigator == root ? _predictive : _plain;
    return builder.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
