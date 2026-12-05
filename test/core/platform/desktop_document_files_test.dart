import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_document_files.dart';
import 'package:keykey/core/platform/document_files.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('kk_belge_'));
  tearDown(() => root.deleteSync(recursive: true));

  String inRoot(String name) => '${root.path}${Platform.pathSeparator}$name';

  test('kaydeder, geri okuyup doğrular ve baytları sıfırlar', () async {
    String? suggested;
    final files = DesktopDocumentFiles(
      chooseSavePath: (name) async {
        suggested = name;
        return inRoot('yedek.keykey');
      },
      chooseOpenPath: (_) async => null,
    );
    final bytes = Uint8List.fromList([7, 8, 9]);
    final result = await files.save(
      suggestedName: 'keykey-yedek.keykey',
      mimeType: 'application/octet-stream',
      bytes: bytes,
    );
    expect(result, DocumentSaveResult.saved);
    expect(suggested, 'keykey-yedek.keykey');
    expect(File(inRoot('yedek.keykey')).readAsBytesSync(), [7, 8, 9]);
    expect(bytes, everyElement(0));
  });

  // Aynı gün ikinci yedek aynı adı önerir; "değiştir" denince eski yedek
  // yarım kalan bir yazmayla kaybolmamalı.
  test('yazılamazsa üzerine yazılacak eski dosya bozulmuyor', () async {
    File(inRoot('yedek.keykey')).writeAsBytesSync([1, 2, 3]);
    Directory(inRoot('yedek.keykey.part')).createSync();
    final files = DesktopDocumentFiles(
      chooseSavePath: (_) async => inRoot('yedek.keykey'),
      chooseOpenPath: (_) async => null,
    );
    final result = await files.save(
      suggestedName: 'yedek.keykey',
      mimeType: 'application/octet-stream',
      bytes: Uint8List.fromList([7, 8, 9]),
    );
    expect(result, DocumentSaveResult.failed);
    expect(File(inRoot('yedek.keykey')).readAsBytesSync(), [1, 2, 3]);
  });

  test('var olan dosyanın yerine yazıyor, ara dosya kalmıyor', () async {
    File(inRoot('yedek.keykey')).writeAsBytesSync([1, 2, 3]);
    final files = DesktopDocumentFiles(
      chooseSavePath: (_) async => inRoot('yedek.keykey'),
      chooseOpenPath: (_) async => null,
    );
    final result = await files.save(
      suggestedName: 'yedek.keykey',
      mimeType: 'application/octet-stream',
      bytes: Uint8List.fromList([7, 8, 9]),
    );
    expect(result, DocumentSaveResult.saved);
    expect(File(inRoot('yedek.keykey')).readAsBytesSync(), [7, 8, 9]);
    expect(File(inRoot('yedek.keykey.part')).existsSync(), isFalse);
  });

  test('kaydetme penceresi kapatılırsa vazgeçildi', () async {
    final files = DesktopDocumentFiles(
      chooseSavePath: (_) async => null,
      chooseOpenPath: (_) async => null,
    );
    expect(
      await files.save(
        suggestedName: 'a.txt',
        mimeType: 'text/plain',
        bytes: Uint8List(1),
      ),
      DocumentSaveResult.cancelled,
    );
  });

  test('açar; sınırdan büyük dosya açılmaz', () async {
    File(inRoot('anahtar.txt')).writeAsBytesSync([1, 2, 3, 4]);
    List<String>? extensions;
    final files = DesktopDocumentFiles(
      chooseSavePath: (_) async => null,
      chooseOpenPath: (types) async {
        extensions = types;
        return inRoot('anahtar.txt');
      },
    );
    final opened = await files.open(mimeTypes: ['text/plain'], maxBytes: 4);
    expect(opened, isA<DocumentOpened>());
    expect((opened as DocumentOpened).bytes, [1, 2, 3, 4]);
    expect(extensions, ['txt']);
    expect(
      await files.open(mimeTypes: ['*/*'], maxBytes: 3),
      isA<DocumentTooLarge>(),
    );
    expect(extensions, isEmpty, reason: '*/* her dosya');
  });

  test(
    'açma penceresi kapatılırsa vazgeçildi, dosya yoksa başarısız',
    () async {
      final cancelled = DesktopDocumentFiles(
        chooseSavePath: (_) async => null,
        chooseOpenPath: (_) async => null,
      );
      expect(
        await cancelled.open(mimeTypes: ['*/*'], maxBytes: 10),
        isA<DocumentOpenCancelled>(),
      );
      final missing = DesktopDocumentFiles(
        chooseSavePath: (_) async => null,
        chooseOpenPath: (_) async => inRoot('yok.txt'),
      );
      expect(
        await missing.open(mimeTypes: ['*/*'], maxBytes: 10),
        isA<DocumentOpenFailed>(),
      );
    },
  );
}
