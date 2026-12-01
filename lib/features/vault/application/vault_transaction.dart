import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [action] içindeki bütün depo yazmalarını tek veritabanı işleminde
/// yürütür: biri hata verirse hiçbiri kalmaz.
typedef VaultTransaction = Future<T> Function<T>(Future<T> Function() action);

/// `main` kasanın veritabanı işlemiyle doldurur. Testlerdeki sahte depolar
/// veritabanı kullanmadığı için varsayılan, işlemi doğrudan çalıştırır.
final vaultTransactionProvider = Provider<VaultTransaction>(
  (ref) =>
      <T>(action) => action(),
);
