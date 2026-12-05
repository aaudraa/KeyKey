# Kapalı test kullanıcıları

Kişisel bir Play Console hesabıyla üretime çıkmak için kapalı testte en az **12 kişi 14 gün boyunca kesintisiz** test kullanıcısı olarak kalmalı ([adımlar](test.md#5-kapalı-test-14-gün)). Bu belge o kişileri toplamanın ve onlara ne yazılacağının belgesi.

## Grup

Test kullanıcılarını tek tek e-postayla eklemek yerine bir Google Grubu kullanılır. Gruba katılan herkes test kullanıcısı olur, Play Console'da yalnızca grubun adresi durur.

1. [groups.google.com](https://groups.google.com) → **Grup oluştur**. Ad: "KeyKey test", e-posta: örneğin `keykey-test@googlegroups.com`.
2. Gizlilik: **Kimler gruba katılabilir:** "Herkes katılabilir" ya da "Herkes katılma isteğinde bulunabilir". **Kimler konuşmaları görebilir** ve **Kimler üyeleri görebilir:** "Grup yöneticileri"; test kullanıcıları birbirinin adresini görmez.
3. Play Console → Test → Kapalı test → kanal → **Test kullanıcıları** → Google Grupları: grubun adresini ekle. Aynı sayfada **katılım bağlantısı** çıkar (`https://play.google.com/apps/testing/io.github.aaudraa.keykey`).
4. Hedef 12 değil, **15-16 kişi**: biri uygulamayı kaldırır ya da gruptan çıkarsa sayı 12'nin altına düşer ve 14 gün baştan başlar.

Test kullanıcılarının e-posta adresleri yalnızca grupta ve Play Console'da durur; depoya, issue'lara ya da belgelere yazılmaz.

## Davet metni

Köşeli parantezli yerler doldurulup gönderilir.

### Türkçe

> Selam! Yazdığım parola yöneticisi KeyKey'i Google Play'e çıkarıyorum. Play, yeni geliştiricilerden önce 14 günlük kapalı bir test istiyor; 12 kişiye ihtiyacım var. Yardım edebilir misin?
>
> 1. Şu gruba katıl (Google hesabınla): [grup bağlantısı]
> 2. Telefonundan şu bağlantıyı aç ve "Test kullanıcısı ol"a bas: [katılım bağlantısı]
> 3. Aynı sayfadaki bağlantıdan KeyKey'i Play'den kur.
>
> Önemli olan tek şey: uygulamayı **14 gün boyunca silme**. Kullanman şart değil ama denersen sevinirim; parolalar ve 2FA kodları yalnızca telefonunda, şifreli durur, hesap açılmaz. Bir sorun görürsen bana yazman yeter.

### English

> Hi! I'm publishing KeyKey, the password manager I've been building, on Google Play. Play asks new developers for a 14-day closed test first, and I need 12 testers. Could you help?
>
> 1. Join this group with your Google account: [group link]
> 2. On your phone, open this link and tap "Become a tester": [opt-in link]
> 3. Install KeyKey from Play using the link on that page.
>
> The only thing that matters: **keep the app installed for 14 days**. Using it is optional, but feedback is welcome. Passwords and 2FA codes stay encrypted on your phone; there is no account. If something looks wrong, just let me know.

## Takip

- Play Console → Test → Kapalı test → kanal: katılan test kullanıcısı sayısı. Günde bir bakmak yeter.
- 14 gün dolunca Pano'da **Üretime erişim için başvur** açılır ([adımlar](test.md#6-üretim-erişimi)). Başvuruda test kullanıcılarından gelen geri bildirimler sorulur; gelenler not edilir.
