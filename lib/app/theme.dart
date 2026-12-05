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

/// Windows görünümünün renkleri (Fluent, WinUI 3). Tasarım:
/// `resources/docs/windows-gorunumu.md`.
abstract final class KkFluentColors {
  // Açık tema.
  static const ground = Color(0xFFF3F3F3);
  static const layer = Color(0xFFF9F9F9);
  static const card = Color(0xFFFFFFFF);
  static const control = Color(0xFFFBFBFB);
  static const ink = Color(0xFF1B1B1B);
  static const inkMuted = Color(0xFF5C5C5C);
  static const stroke = Color(0xFFE5E5E5);

  /// Vurgu: beyaz yazı 4.5:1 tutsun diye koyu turuncu.
  static const Color accent = KkColors.brandStroke;

  // Koyu tema.
  static const darkGround = Color(0xFF202020);
  static const darkLayer = Color(0xFF272727);
  static const darkCard = Color(0xFF2B2B2B);
  static const darkControl = Color(0xFF323232);
  static const darkInk = Color(0xFFFFFFFF);
  static const darkInkMuted = Color(0xFFC8C8C8);
  static const darkStroke = Color(0xFF3A3A3A);
  static const Color darkAccent = KkColors.darkBrand;
}

abstract final class AppTheme {
  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  /// Windows görünümü: Segoe UI, Mica zemini, sıkı ölçüler, vurgu renkli
  /// ana düğme (`resources/docs/windows-gorunumu.md`).
  static final ThemeData fluentLight = _build(Brightness.light, fluent: true);
  static final ThemeData fluentDark = _build(Brightness.dark, fluent: true);

  static ThemeData _build(Brightness brightness, {bool fluent = false}) {
    final isDark = brightness == Brightness.dark;
    final ground = fluent
        ? (isDark ? KkFluentColors.darkGround : KkFluentColors.ground)
        : (isDark ? KkColors.darkGround : KkColors.ground);
    final surface = fluent
        ? (isDark ? KkFluentColors.darkCard : KkFluentColors.card)
        : (isDark ? KkColors.darkSurface : KkColors.surface);
    final surface2 = fluent
        ? (isDark ? KkFluentColors.darkControl : KkFluentColors.control)
        : (isDark ? KkColors.darkSurface2 : KkColors.surface2);
    final ink = fluent
        ? (isDark ? KkFluentColors.darkInk : KkFluentColors.ink)
        : (isDark ? KkColors.darkInk : KkColors.ink);
    final onInk = isDark ? KkColors.darkGround : Colors.white;
    final muted = fluent
        ? (isDark ? KkFluentColors.darkInkMuted : KkFluentColors.inkMuted)
        : (isDark ? KkColors.darkInkMuted : KkColors.inkMuted);
    final error = isDark ? KkColors.darkError : KkColors.error;
    final onError = isDark ? KkColors.darkOnError : Colors.white;
    final brand = fluent
        ? (isDark ? KkFluentColors.darkAccent : KkFluentColors.accent)
        : (isDark ? KkColors.darkBrand : KkColors.brandOrange);
    // Windows'ta ana düğme vurgu renginde; üstündeki yazı.
    final onBrand = fluent && !isDark ? Colors.white : KkColors.onBrand;
    final stroke = isDark ? KkFluentColors.darkStroke : KkFluentColors.stroke;

    final glass = KkGlass(
      ground: ground,
      layer: fluent
          ? (isDark ? KkFluentColors.darkLayer : KkFluentColors.layer)
          : null,
      fluent: fluent,
      fill: surface,
      surface2: surface2,
      raised: isDark ? KkColors.darkRaised : surface,
      accent: ink,
      muted: muted,
      hairline: fluent
          ? stroke
          : isDark
          ? const Color.fromRGBO(255, 255, 255, 0.08)
          : const Color.fromRGBO(0, 0, 0, 0.08),
      border: fluent
          ? stroke
          : isDark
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
      onBrand: onBrand,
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

    final cardRadius = BorderRadius.all(
      Radius.circular(fluent ? 8 : KkMetrics.cardRadius),
    );
    final fontFamily = fluent ? 'Segoe UI Variable Text' : 'Figtree';
    final fallback = fluent ? const ['Segoe UI'] : null;
    final base = ThemeData(
      brightness: brightness,
      fontFamily: fontFamily,
      fontFamilyFallback: fallback,
    );
    final labelStyle = base.textTheme.labelLarge?.copyWith(
      fontSize: fluent ? 14 : 16,
      fontWeight: fluent ? FontWeight.w600 : FontWeight.w700,
    );
    // Windows: 32 piksellik denetimler, köşe 4.
    const fluentShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(4)),
    );
    final buttonSize = Size(
      fluent ? 32 : 64,
      fluent ? 32 : KkMetrics.buttonHeight,
    );
    final buttonPadding = EdgeInsets.symmetric(horizontal: fluent ? 12 : 24);
    // Flutter masaüstünde varsayılan yoğunluğu sıkı yapar ve düğmenin en
    // küçük yüksekliğinden 8 piksel düşer; Windows'ta metinli düğmeler 24
    // pikselde, yanlarındaki 32'lik simge düğmelerinden kısa kalıyordu.
    // Düğmelerin ölçüsü yukarıda zaten sıkı; yoğunluk ikinci kez düşmez.
    const buttonDensity = VisualDensity.standard;
    final buttonShape = fluent
        ? fluentShape as OutlinedBorder
        : const StadiumBorder();
    final primaryFill = fluent ? brand : ink;
    final onPrimary = fluent ? onBrand : onInk;
    Color disabledInk() => ink.withValues(alpha: 0.38);
    return ThemeData(
      fontFamily: fontFamily,
      fontFamilyFallback: fallback,
      // Windows fareyle kullanılır: denetimler çizildiği boyda (32) dokunuş
      // alır, telefonun 48'lik dokunma payı yok.
      materialTapTargetSize: fluent
          ? MaterialTapTargetSize.shrinkWrap
          : MaterialTapTargetSize.padded,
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
        shape: RoundedRectangleBorder(
          borderRadius: cardRadius,
          side: fluent ? BorderSide(color: stroke) : BorderSide.none,
        ),
      ),
      // Etiket kutunun içinde durur, yazmaya başlayınca yukarı kayar; odakta
      // 2 px mürekkep çerçeve (tasarım belgesi, "Metin kutuları").
      inputDecorationTheme: fluent
          // Windows: 1 piksel çizgili, köşe 4; odakta vurgu renginde.
          ? InputDecorationTheme(
              contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              isDense: true,
              filled: true,
              fillColor: isDark ? KkFluentColors.darkControl : Colors.white,
              border: _fluentBorder(stroke),
              enabledBorder: _fluentBorder(stroke),
              disabledBorder: _fluentBorder(stroke),
              focusedBorder: _fluentBorder(brand, width: 2),
              errorBorder: _fluentBorder(error, width: 1.5),
              focusedErrorBorder: _fluentBorder(error, width: 2),
            )
          : InputDecorationTheme(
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
          minimumSize: WidgetStatePropertyAll(buttonSize),
          padding: WidgetStatePropertyAll(buttonPadding),
          shape: WidgetStatePropertyAll(buttonShape),
          visualDensity: buttonDensity,
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? surface2 : primaryFill,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? disabledInk()
                : onPrimary,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? disabledInk()
                : onPrimary,
          ),
          overlayColor: WidgetStatePropertyAll(
            onPrimary.withValues(alpha: 0.10),
          ),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
      ),
      // Çerçeveli düğme artık kullanılmaz: OutlinedButton ikincil düğmedir.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(buttonSize),
          padding: WidgetStatePropertyAll(buttonPadding),
          shape: WidgetStatePropertyAll(buttonShape),
          visualDensity: buttonDensity,
          // Windows'un ikincil düğmesi: açık dolgu, 1 piksel çizgi.
          side: WidgetStatePropertyAll(
            fluent ? BorderSide(color: stroke) : BorderSide.none,
          ),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(fluent ? surface : surface2),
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
          minimumSize: fluent
              ? const Size(32, 32)
              : const Size(48, KkMetrics.buttonHeightSmall),
          visualDensity: buttonDensity,
          shape: buttonShape,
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
          (states) => states.contains(WidgetState.selected) ? onPrimary : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primaryFill
              : (fluent ? Colors.transparent : surface2),
        ),
        // Windows'un kapalı anahtarı: boş iz, ince çerçeve.
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => fluent && !states.contains(WidgetState.selected)
              ? muted
              : Colors.transparent,
        ),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(fluent ? 8 : KkMetrics.sheetRadius),
          ),
          side: fluent ? BorderSide(color: stroke) : BorderSide.none,
        ),
      ),
      tooltipTheme: fluent
          ? TooltipThemeData(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.all(Radius.circular(4)),
                border: Border.all(color: stroke),
              ),
              textStyle: TextStyle(color: ink, fontSize: 12),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            )
          : null,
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

/// Windows metin kutusunun çerçevesi: köşe 4, ince çizgi.
/// Windows'un metin kutusu: köşe 4, ince çizgi. Material'in çizgisi gibi
/// etiketi çizginin üstüne oturtmaz; etiket kutunun içinde kalır.
KkFieldBorder _fluentBorder(Color color, {double width = 1}) => KkFieldBorder(
  borderSide: BorderSide(color: color, width: width),
  borderRadius: const BorderRadius.all(Radius.circular(4)),
);
