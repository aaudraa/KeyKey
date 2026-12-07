---
title: Terms of use
lang: en
permalink: /terms/
other: /kosullar/
---

# Terms of use

**Version:** 7 · **Date:** 2026-12-07 · Türkçe: [Kullanım koşulları](kosullar.md)

KeyKey shows these terms once before a vault is created or opened; you cannot continue without ticking "I have read and understood this, and I accept it." They can be read again under Settings → About → **Terms of use**. This page matches the text in the app; if the terms change, the version number goes up and the app asks once more. Data details are in the [privacy policy](privacy.md); the full license is the [GPL-3.0 text](https://www.gnu.org/licenses/gpl-3.0.html).

Please read this before you start using KeyKey. We kept it short; every point describes how KeyKey actually works.

## Your data is in your hands

Your passwords, 2FA accounts, cards and notes are kept in the vault on your phone or computer. A backup or export file is only created when you ask for it, and saved where you choose. KeyKey has no account and no server, shows no ads and collects no usage data. It goes online only for these: the breach check in the password report (your passwords themselves are never sent), sync if you turn it on, verifying an app's website during autofill if you turn it on (nothing from your vault is sent to the site), and, on Windows when installed with the installer, an update check once a day (only KeyKey's version is sent; you can turn it off in Settings). When you open a link, the page opens in your browser. The developers cannot see, collect or store your data.

## How the vault is protected

The vault is protected by a key derived from your master password with Argon2id; entries are encrypted with XChaCha20-Poly1305. Your master password is never stored. If you turn on fingerprint or Windows Hello unlock, the vault key is protected by a key kept in the device's secure hardware (Android Keystore, or Windows Hello's key in the TPM).

## Only you hold the master password and recovery key

Only you know your master password and recovery key. If you lose both, your vault cannot be opened; no one, including the developers, can recover your data. Don't share either of them: KeyKey will never ask for your master password by email or message.

## Backups are up to you

If the phone or computer is lost or broken, or KeyKey is uninstalled, the vault is gone too. Taking regular encrypted backups and keeping them somewhere safe is your responsibility. An unencrypted export file is not protected; delete it when you are done.

## If you turn on sync

If you turn on sync, an encrypted copy of your vault is written to the place you choose, your Google Drive or your own WebDAV server, and synced with your phones and computers that use the same place. The copy is encrypted with your master password; neither Google nor the server can read it. KeyKey and its developers have no access to it. You use Google Drive under Google's own terms; keeping your Google account and your own server secure, and storing the app password, are up to you or the provider. Sync is not a backup: a record deleted on one device is deleted on the other devices too, so keep taking backups.

## Your device's security

No app can protect your data on a compromised phone or computer. Keep your device updated and use a screen lock; don't use KeyKey on a rooted phone or alongside apps you don't trust. On a computer, programs running under the same Windows user can reach your data while KeyKey is unlocked. A copied password is cleared from the clipboard after 30 seconds; until then, apps that can access the clipboard may read it, and some keyboards' clipboard history may keep it longer.

## Open source, not independently audited

KeyKey is free and open source (GPL-3.0); anyone can review its code. Most of the code was written with an AI assistant. KeyKey has not yet had an independent security audit.

## No warranty

KeyKey is provided as is, without any warranty. To the extent permitted by applicable law, the developers are not liable for data loss, for your data falling into others' hands, or for any damage arising from using KeyKey. See sections 15 and 16 of the GPL-3.0 license (Settings → About → Licenses).
