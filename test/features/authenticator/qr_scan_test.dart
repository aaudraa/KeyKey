import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/features/authenticator/application/scanned_code.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/authenticator/data/otpauth_uri.dart';
import 'package:keykey/features/authenticator/presentation/qr_scan_screen.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/add_flow.dart';
import '../../support/fake_vault_service.dart';

void main() {
  const link =
      'otpauth://totp/GitHub:ali@example.com?secret=JBSWY3DPEHPK3PXP'
      '&issuer=GitHub';

  group('taranan metnin sınıflandırılması', () {
    test('hesap', () {
      final scanned = ScannedCode.classify('  $link\n');
      expect(scanned, isA<OtpauthCode>());
      expect((scanned as OtpauthCode).account.issuer, 'GitHub');
    });

    test('okunamayan ve desteklenmeyen bağlantı', () {
      expect(
        ScannedCode.classify('otpauth://totp/x?secret=1'),
        isA<InvalidOtpauthCode>().having(
          (code) => code.error,
          'error',
          OtpauthError.invalidSecret,
        ),
      );
      expect(
        ScannedCode.classify('OTPAUTH://yandex/x?secret=JBSWY3DP'),
        isA<InvalidOtpauthCode>().having(
          (code) => code.error,
          'error',
          OtpauthError.unsupportedType,
        ),
      );
    });

    test('Google Authenticator dışa aktarması', () {
      expect(
        ScannedCode.classify('otpauth-migration://offline?data=CjEKCkhlbGxv'),
        isA<MigrationCode>(),
      );
    });

    test('ilgisiz ve boş metin', () {
      for (final text in [null, '', '   ', 'https://example.com', 'WIFI:S:x']) {
        expect(ScannedCode.classify(text), isA<UnrelatedCode>(), reason: text);
      }
    });

    test('rastgele metin hata fırlatmıyor', () {
      final random = Random(11);
      for (var i = 0; i < 5000; i++) {
        final text = String.fromCharCodes(
          List.generate(random.nextInt(60), (_) => random.nextInt(0x3000)),
        );
        ScannedCode.classify(i.isEven ? 'otpauth://$text' : text);
      }
    });
  });

  group('ekranlar', () {
    late SodiumSumo sodium;
    late FakeVaultService service;
    late FakeOtpRepository otps;
    late FakeQrImageReader images;
    late FakeQrCamera camera;

    setUpAll(() async {
      sodium = await SodiumSumoInit.init();
      WidgetController.hitTestWarningShouldBeFatal = true;
    });

    tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

    setUp(() {
      service = FakeVaultService(sodium);
      otps = FakeOtpRepository();
      images = FakeQrImageReader();
      camera = FakeQrCamera();
    });

    /// Hesap ekleyince geri sayım başlar ve pumpAndSettle bitmez.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> chooseAddOption(WidgetTester tester, String option) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        otps: otps,
        qrImages: images,
        camera: camera,
        clock: () => DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
      );
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await settle(tester);
      await openAddOtp(tester, option, settle: () => settle(tester));
    }

    double frameScale(WidgetTester tester) => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byKey(QrScanScreen.frameKey),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[0];

    Future<void> openCamera(
      WidgetTester tester, {
      required bool ambient,
    }) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        otps: otps,
        qrImages: images,
        camera: camera,
        ambient: ambient,
        clock: () => DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
        settle: false,
      );
      await settle(tester);
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await settle(tester);
      await openAddOtp(tester, 'QR kodu tara', settle: () => settle(tester));
    }

    testWidgets('tarama çerçevesi yavaşça nefes alır', (tester) async {
      await openCamera(tester, ambient: true);
      final first = frameScale(tester);
      await tester.pump(KkMotion.breath ~/ 2);
      final second = frameScale(tester);
      expect((first - second).abs(), greaterThan(0.005));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ilgisiz kod reddedilince çerçeve yeniden nefes alır', (
      tester,
    ) async {
      await openCamera(tester, ambient: true);
      camera.scan('https://example.com');
      await settle(tester);
      expect(find.text('Bu QR kodu bir 2FA hesabı değil.'), findsOneWidget);
      final first = frameScale(tester);
      await tester.pump(KkMotion.breath ~/ 2);
      final second = frameScale(tester);
      expect((first - second).abs(), greaterThan(0.005));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('köşe çerçevesi karartmadaki pencereyle aynı boyda ve ortada', (
      tester,
    ) async {
      await openCamera(tester, ambient: false);
      final cameraRect = tester.getRect(find.byKey(FakeQrCamera.key));
      final hole = QrScanScreen.holeFor(cameraRect.size);
      // Okuyucu, kamera görüntüsünün kısa kenarının cropPercent'ini tarar;
      // görüntü alanı kapladığı için bu pencere her zaman taranan alanın
      // içinde kalır.
      expect(hole.width, cameraRect.shortestSide * QrScanScreen.cropPercent);
      final frame = tester.getRect(find.byKey(QrScanScreen.frameKey));
      expect(frame.width, moreOrLessEquals(hole.width));
      expect(frame.height, moreOrLessEquals(hole.height));
      expect(frame.center.dx, moreOrLessEquals(cameraRect.center.dx));
      expect(frame.center.dy, moreOrLessEquals(cameraRect.center.dy));
      final shade = tester.getRect(find.byKey(QrScanScreen.shadeKey));
      expect(shade, cameraRect);
    });

    testWidgets('kameranın üstündeki açıklama dolu yüzeyde okunur', (
      tester,
    ) async {
      await openCamera(tester, ambient: false);
      final hint = find.text('Kamerayı servisin gösterdiği QR koduna tut.');
      final surface = tester.widget<GlassSurface>(
        find.ancestor(of: hint, matching: find.byType(GlassSurface)),
      );
      // Cam yalnızca alt menüde; canlı görüntünün üstünde saydam dolgu
      // açıklamayı okunmaz yapabilir.
      expect(surface.fill, KkGlass.of(tester.element(hint)).raised);
      expect(surface.fill?.a, 1.0);
    });

    testWidgets('fener destekleniyorsa üst çubuktan açılıp kapanıyor', (
      tester,
    ) async {
      await openCamera(tester, ambient: false);
      expect(find.byIcon(Icons.flash_off_rounded), findsNothing);
      camera.offerTorch();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.flash_off_rounded));
      await tester.pump();
      expect(camera.torchOn, isTrue);
      expect(find.byIcon(Icons.flash_on_rounded), findsOneWidget);
      expect(find.byTooltip('Feneri kapat'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.flash_on_rounded));
      await tester.pump();
      expect(camera.torchOn, isFalse);
      expect(find.byTooltip('Feneri aç'), findsOneWidget);
    });

    testWidgets('fener açılamazsa düğme kalkıyor', (tester) async {
      await openCamera(tester, ambient: false);
      camera.offerTorch(fails: true);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.flash_off_rounded));
      await tester.pump();
      expect(find.byIcon(Icons.flash_off_rounded), findsNothing);
      expect(find.byIcon(Icons.flash_on_rounded), findsNothing);
    });

    testWidgets('süren hareket kapalıyken çerçeve durur', (tester) async {
      await openCamera(tester, ambient: false);
      expect(frameScale(tester), 1);
      await tester.pump(KkMotion.breath ~/ 2);
      expect(frameScale(tester), 1);
    });

    testWidgets('kod okununca çerçeve kodun üstüne kapanır', (tester) async {
      await openCamera(tester, ambient: false);
      camera.scan(link);
      await tester.pump();
      // Çerçeve kapanır, onay formu ardından açılır.
      await tester.pump(KkMotion.base ~/ 2);
      expect(frameScale(tester), lessThan(1));
      expect(frameScale(tester), greaterThan(QrScanScreen.closedScale - 0.001));
      expect(find.text('Yeni 2FA hesabı'), findsNothing);
      await settle(tester);
    });

    testWidgets('okunduktan hemen sonra geri: liste kalır, form açılmaz', (
      tester,
    ) async {
      await openCamera(tester, ambient: false);
      camera.scan(link);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await settle(tester);
      await settle(tester);
      expect(find.byType(QrScanScreen), findsNothing);
      expect(find.text('Yeni 2FA hesabı'), findsNothing);
      expect(find.byIcon(Icons.shield_rounded), findsOneWidget);
    });

    testWidgets('kamerayla okunan hesap onaydan sonra kaydediliyor', (
      tester,
    ) async {
      await chooseAddOption(tester, 'QR kodu tara');
      expect(camera.isShown, isTrue);

      camera.scan(link);
      await settle(tester);

      // Kaydedilmeden önce gösteriliyor.
      expect(otps.items, isEmpty);
      expect(find.text('Yeni 2FA hesabı'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'GitHub'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'ali@example.com'), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await settle(tester);
      // Onay işareti, ardından kapanış geçişi.
      await settle(tester);

      expect(otps.items.single.content.issuer, 'GitHub');
      expect(otps.items.single.content.parameters.kind, OtpKind.totp);
      // Tarama ekranı onay ekranıyla değişti, kaydedince listeye dönülüyor.
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('QR kodu tara'), findsNothing);
    });

    testWidgets('onaydan vazgeçilince hiçbir şey kaydedilmiyor', (
      tester,
    ) async {
      await chooseAddOption(tester, 'QR kodu tara');
      camera.scan(link);
      await settle(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(otps.items, isEmpty);
      expect(find.textContaining('Henüz 2FA hesabı yok'), findsOneWidget);
    });

    testWidgets('ilgisiz QR uyarı veriyor, tarama sürüyor', (tester) async {
      await chooseAddOption(tester, 'QR kodu tara');

      camera.scan('https://example.com');
      await settle(tester);
      expect(find.text('Bu QR kodu bir 2FA hesabı değil.'), findsOneWidget);

      camera.scan('otpauth://totp/x?secret=1');
      await settle(tester);
      expect(find.text('Bu otpauth bağlantısı okunamadı.'), findsOneWidget);

      camera.scan(link);
      await settle(tester);
      expect(find.text('Yeni 2FA hesabı'), findsOneWidget);
    });

    testWidgets('kamera kullanılamıyorsa görselden okuma öneriliyor', (
      tester,
    ) async {
      await chooseAddOption(tester, 'QR kodu tara');

      camera.fail();
      await settle(tester);
      expect(find.textContaining('Kamera kullanılamıyor'), findsOneWidget);

      images.next = const QrImageRead(link);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Görseldeki QR kodunu oku'),
      );
      await settle(tester);

      expect(images.calls, 1);
      expect(find.widgetWithText(TextField, 'GitHub'), findsOneWidget);
    });

    testWidgets('görselden okunan hesap formu dolduruyor', (tester) async {
      images.next = const QrImageRead(link);
      await chooseAddOption(tester, 'Görseldeki QR kodunu oku');

      expect(camera.isShown, isFalse);
      expect(find.widgetWithText(TextField, 'GitHub'), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await settle(tester);
      expect(otps.items.single.content.account, 'ali@example.com');
    });

    testWidgets('görselde QR yoksa söyleniyor', (tester) async {
      images.next = const QrImageNotFound();
      await chooseAddOption(tester, 'Görseldeki QR kodunu oku');

      expect(find.text('Görselde QR kodu bulunamadı.'), findsOneWidget);
      expect(otps.items, isEmpty);
    });

    testWidgets('görsel seçilmezse sessizce dönülüyor', (tester) async {
      await chooseAddOption(tester, 'Görseldeki QR kodunu oku');

      expect(images.calls, 1);
      expect(find.byType(KkSnack), findsNothing);
      expect(find.textContaining('Henüz 2FA hesabı yok'), findsOneWidget);
    });
  });
}
