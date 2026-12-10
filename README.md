# Latch — Offline Zero-Knowledge Password Vault

**Latch** is a 100% offline, zero-knowledge password manager built with Flutter and Riverpod. Every credential, banking PIN, and secure note is encrypted locally on your device using **Argon2id** key derivation and **AES-256-GCM** authenticated encryption—with zero cloud servers, zero telemetry, and zero network permissions.

---

## Core Features

### Zero-Knowledge Cryptography
* **Argon2id Key Derivation:** Derives a 256-bit Master Key in a background Dart Isolate (`64 MiB` memory, `3` iterations, `2` parallelism) with a unique 128-bit cryptographic salt so the UI stays smooth at 60/120 FPS.
* **AES-256-GCM Authenticated Encryption:** Every vault record is encrypted individually with a fresh 96-bit nonce and verified via a 128-bit GCM authentication tag to prevent tampering.
* **In-Memory Key Protection:** The decrypted Master Key resides strictly in volatile RAM while unlocked and is wiped immediately on manual lock, app backgrounding, or inactivity timeout.

### Multi-Factor Local Unlock & Runtime Hardening
* **Biometric & 6-Digit Quick PIN Unlock:** Wrap your active encryption key in hardware-backed Android Keystore / iOS Keychain storage for instant fingerprint/face unlock or a local 6-digit PIN fallback.
* **Confidential Banking Mode:** Dedicated item type for NetBanking logins, ATM/UPI PINs, IFSC codes, and account numbers—enforcing an extra biometric check before revealing secrets.
* **Screen Capture & Clipboard Defense:** Blocks Android screenshots and recent-apps previews via `FLAG_SECURE`, and automatically wipes copied passwords/PINs from the system clipboard after 30 seconds.

### Vault Management, Audit & Portability
* **70+ Built-In Brand & Bank Presets:** Instant recognition and high-DPI badges for major global apps and Indian banking institutions, plus custom entries and multi-account grouping.
* **Password Health & Rotation Reminders:** Real-time security audit flagging weak or reused passwords, password rotation history (last 5 rotated keys), and offline local notifications with **Stealth**, **Standard**, and **Detailed** lock-screen privacy templates.
* **Encrypted `.vault` & CSV Transfer:** Export and restore full AES-256-GCM encrypted `.vault` backups (with Merge or Replace modes) or import and encrypt existing Chrome / Bitwarden `.csv` exports.
* **Adaptive Light & Dark Mode:** Responsive layout tailored for compact phones, standard phones, and tablets with full system/manual Light and Dark theme support.

---

## Architecture

Latch follows a clean, layered architecture with Riverpod state management:

```text
lib/
├── core/
│   ├── constants/      # Brand & banking presets
│   ├── security/       # Lifecycle auto-lock & FLAG_SECURE guard
│   ├── theme/          # Adaptive Light & Dark design system
│   └── utils/          # Responsive layout & typography scaling
├── data/
│   ├── datasources/    # SQLite local storage & hardware secure key storage
│   └── repositories/   # Encrypted vault repository implementation
├── domain/
│   ├── entities/       # Immutable VaultEntry & item type models
│   └── repositories/   # Repository contracts & import modes
├── presentation/
│   ├── provider/       # Session, filter, transfer, theme & notification providers
│   ├── screens/        # Unlock, Vault, Generator, Security Audit & Settings views
│   └── widgets/        # Brand badges, credential sheets, health gauges & dropdowns
└── services/           # Argon2id/AES-GCM crypto, biometrics, clipboard, CSV & alerts
