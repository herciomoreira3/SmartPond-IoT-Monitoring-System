<div align="center">

# 🐟 SmartPond

### Sistema Monitorizasaun Iha-Kolam Intelijente ba Peixe Tilapia Nila
### *(Smart Fish Pond Monitoring System)*

[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue?logo=flutter)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Connected-orange?logo=firebase)](https://firebase.google.com)
[![MQTT](https://img.shields.io/badge/MQTT-IoT-green?logo=mqtt)](https://mqtt.org)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-lightgrey?logo=android)](https://flutter.dev)
[![Version](https://img.shields.io/badge/Versaun-1.0.0-blue)](https://github.com)

</div>

---

## 📖 Kona-Ba Aplikasaun Nee

**SmartPond** maka aplikasaun móvel intelijente ne'ebé harii ho Flutter ho nia objetivu atu monitoriza kondisaun bee iha kolam peixe **tilapia nila (*Oreochromis niloticus*)** iha tempu real. Aplikasaun nee liga sensór IoT ho internet liu husi protokolu **MQTT** no armazena data sira iha **Firebase Cloud (Firestore)**, atu permiti agrikultor no administradór hetan informasaun kona-ba kualidade bee iha sira-nia kolam sira iha tempu no fatin ruma.

Sistema nee kapaz atu ajuda uza-na'in atu:
- Monitoriza kualidade bee automatikamente
- Simu alerta imediatu bainhira kondisaun kolam sa'e ka tuun husi limiár normal
- Haree hitoriku data sensór iha forma gráfiku
- Esporta data ba CSV, PDF, ka Excel
- Haree lokalizasaun kolam iha mapa

---

## 🚀 Fitur Prinsipál

### 1. 🔐 Autentikasaun Seguru
- **Login ho Email & Password** — Uza-na'in bele tama ho email no password
- **Login ho Google** — Tama lalais liu husi konta Google
- **Rejistrasaun Uza-na'in Foun** — Kria konta foun iha aplikasaun
- **Sistema Papél (Role-Based)**: Admin no Uza-na'in jerál

---

### 2. 📊 Dashboard Monitorizasaun Tempu Real
Pájina prinsipál ne'ebé hatudu kondisaun kolam iha momentu ne'ebá dook.

| Sensór | Unidade | Deskrisaun |
|--------|---------|------------|
| 🌡️ Temperatura Anin | °C | Monitorizasaun temperatura ambiental |
| 💧 Umidade | % | Nível umidade iha sorin kolam |
| 🌊 Temperatura Bee | °C | Temperatura bee iha laran kolam |
| 🧪 pH | 0–14 | Nível ásidu/alkalinu bee |
| 🔬 TDS | ppm | Total Dissolved Solids (minerál iha bee) |
| 👁️ Turbidez | NTU | Klamar/kaba bee |

**Fitur sira iha Dashboard:**
- Kártaun glassmorfizmu (glass-morphism) ho animasaun
- Gráfiku tendénsia pH tempu real
- Gauge temperatura bee iha forma sirkular
- Gráfiku sparkline TDS
- Swipper dispositivo atu haree kolam barak
- Notifikasaun alerta iha tempu real (ikonu ne'ebé hatudu número alerta seidauk lee)
- Atualiza automatiku bainhira data foun mai husi sensór

---

### 3. 🔔 Sistema Alerta
Monitorizasaun alerta kona-ba kondisaun anormal iha kolam.

**Fitur sira:**
- **Tab "La Le'e" (Unread)** — Haree alerta seidauk le'e, ho *badge* kontajen
- **Tab "Hotu-Hotu" (All)** — Haree alerta hotu, inklui ne'ebé le'e ona
- **Marka hanesan Lee** — Klik alerta atu marka sai "le'e ona"
- **Halakon Alerta** (Admin deit) — Hili no halakon alerta barak ho ida-idak ka hotu
- **Alerta Tempu Real** — Atualiza automátiku bainhira alerta foun mak mai
- **Kór Gravidade**:
  - 🔴 Kritiku (*Critical*)
  - 🟠 Avizu (*Warning*)
  - 🔵 Informasaun (*Info*)
- **Konfigurasaun Limiár (Admin)** — Hatama valor mínimo no másimu ba sensór hotu-hotu:
  - Temperatura anin, Temperatura bee, Umidade, pH, TDS, Turbidez
  - Konfigurasaun *cooldown* alerta (iha minutu ka segundu)

---

### 4. 📈 Hitoriku & Análize Data
Haree tendénsia kualidade bee iha forma gráfiku liu husi tempu.

**Sensór ne'ebé disponível iha gráfiku:**
- 🌡️ Temperatura Anin (°C) — 0 to 50
- 💧 Umidade (%) — 0 to 100
- 🌊 Temperatura Bee (°C) — 0 to 50
- 🧪 pH — 0 to 14
- 🔬 TDS (ppm) — 0 to 2000
- 👁️ Turbidez (NTU) — 0 to 100

**Fitur sira:**
- Tooltip interativu bainhira toka pontu gráfiku
- Selesiona gráfiku sensór ne'ebé ita hakarak haree
- Data limitadu ba entrada 100 ikusan ba performánsia di'ak
- Selesiona dispositivo diferente hodi kompara data

---

### 5. 📤 Esportasaun Data
Fahe data sensór ba formasaun diferente ba análize ka relatóriu.

| Formatu | Deskrisaun |
|---------|------------|
| 📄 **CSV** | Faile separadu ho vírgula, kompatível ho Excel no Google Sheets |
| 📋 **Excel** | Faile `.xlsx` diretamente |
| 📑 **PDF** | Relatóriu ho gráfiku inklúidu |

**Fitur sira:**
- Selesiona intervalu data (data hahú too data remata)
- Selesiona sensór ne'ebé hakarak inklúi
- Fahe liu husi WhatsApp, Email, ka aplikasaun seluk
- Kaptura gráfiku automatikamente ba relatóriu PDF

---

### 6. 🗺️ Mapa Lokalizasaun Kolam
Haree pozisaun kolam iha mapa interativu (OpenStreetMap).

**Fitur sira:**
- Pinu iha mapa ba dispositivo/kolam ida-idak
- 🟢 Pinu Verde = Kolam ativu (siñal sensór dadaun)
- 🔴 Pinu Merah = Kolam inativu (la iha siñal)
- **Popup Detalhe** bainhira klik pinu:
  - ID Dispositivo
  - Estadu (Ativu/Inativu)
  - Hanesan-Haree Ikus
  - Koordenada (Latitude & Longitude)
  - Foto kolam (se iha)
- **Filtru "Ativu Deit"** — Hatudu pinu ba kolam ativu deit
- **Admin bele** hatama foto kolam husi galeria ka kámara, hatama koordenada, ka halakon lokalizasaun

---

### 7. 📡 Jestaun Dispositivo & Koneksaun MQTT
Konfigura no hatan koneksaun ba *broker* MQTT (sistema sira ne'ebé haruka data IoT).

**Fitur sira:**
- **Hatama Konfigu Foun** — Hatama URL *broker*, porta, username, password, no tópiku MQTT
- **Liga/Desliga** — Klik atu liga ka desliga koneksaun
- **Edita Konfigu** — Swipe ba sorin karuk atu edita
- **Halakon Konfigu** — Swipe ba sorin loos atu halakon
- **Lista Dispositivo Rejistadu** — Haree dispositivo ne'ebé ligadu no sira-nia estadu (Ativu/Inativu)
- **Suporta TLS/SSL** (porta 8883) ba seguransa data
- **Rekonerasaun Automátiku** ho *exponential backoff* bainhira koneksaun lakon

---

### 8. 👥 Jestaun Aksesu Uza-na'in *(Admin Deit)*
Administradór bele kontrola uza-na'in sira ne'ebé bele haree dispositivo/kolam ida-idak.

**Fitur sira:**
- Haree lista dispositivo hotu ho kontajen uza-na'in
- **Atribui Uza-na'in** ba dispositivo — Buka uza-na'in ho email ka naran
- **Hasai Uza-na'in** husi dispositivo
- Uza-na'in sira haree deit kolam ne'ebé atribuí ona ba sira

---

### 9. 📱 Notifikasaun Push (OneSignal)
Simu alerta iha smartphone direitamente bainhira kondisaun kolam sa'e ka tuun.

**Fitur sira:**
- Notifikasaun haruka ba **uza-na'in ne'ebé atribuí** no **administradór** hotu
- Mensajen alerta inklúi naran dispositivo, parâmetru, no valor ne'ebé viola limiár
- Notifikasaun hatudu bainhira aplikasaun abertu ona (*foreground*) no bainhira taka (*background*)
- Sistema *cooldown* atu prevene notifikasaun demasiadu barak

---

### 10. 📚 Manuál & Referénsia
Pájina orientasaun ba uza-na'in kona-ba parámetru sensór no oinsá uza aplikasaun.

**Tab 1 — Parámetru Sensór (Tilapia Nila):**

| Parámetru | Valor Ótimo | Nota |
|-----------|-------------|------|
| Temperatura Bee | 26–32°C | Ideál: 27–30°C |
| Temperatura Anin | 24–32°C | Suporta temperatura bee |
| Umidade | 60–90% | Ba redus evaporasaun |
| pH | 6.5–9.0 | Ideál: 7–8 |
| TDS | 0–500 ppm | Ba kultivuasaun bee-moos |
| Turbidez | < 50 NTU | Preferível < 30 NTU |

**Tab 2 — Guia Uza Aplikasaun:**
- Ezplikasaun pájina Dashboard, Alerta, Hitoriku, Mapa
- Dika jerál kona-ba monitorizasaun kolam
- Referénsia FAO ba tilapia nila

---

## 🏗️ Arkitetura Teknika

```
smartpond/
├── lib/
│   ├── main.dart                    # Pontu entrada aplikasaun
│   ├── firebase_options.dart        # Konfigurasaun Firebase
│   ├── models/
│   │   ├── sensor_data.dart         # Modelu data sensór
│   │   ├── threshold_config.dart    # Konfigurasaun limiár alerta
│   │   └── pdf_content_builder.dart # Jestaun konteúdu PDF
│   ├── screens/
│   │   ├── splash_screen.dart       # Ekrã aprezentasaun
│   │   ├── login_screen.dart        # Ekrã login
│   │   ├── register_screen.dart     # Rejistrasaun uza-na'in
│   │   ├── home_screen.dart         # Navigasaun prinsipál
│   │   ├── dashboard_screen.dart    # Dashboard monitorizasaun real-time
│   │   ├── alerts_screen.dart       # Jestaun alerta
│   │   ├── history_screen.dart      # Hitoriku & gráfiku
│   │   ├── maps_screen.dart         # Mapa lokalizasaun kolam
│   │   ├── devices_screen.dart      # Jestaun MQTT & dispositivo
│   │   ├── manage_device_access_screen.dart  # Aksesu uza-na'in (Admin)
│   │   └── manual_screen.dart       # Manuál & referénsia
│   ├── services/
│   │   ├── auth_service.dart        # Serviçu autentikasaun
│   │   ├── auth_wrapper.dart        # Wrapper autentikasaun
│   │   ├── firebase_services.dart   # Serviçu Firebase (Firestore, Storage)
│   │   ├── mqtt_services.dart       # Serviçu MQTT & prosesamentu alerta
│   │   └── pdf_export_service.dart  # Serviçu esportasaun PDF
│   └── widgets/
│       └── export_dialog.dart       # Dialog esportasaun data
├── assets/                          # Imajen & rekursu
├── firestore.rules                  # Seguransa Firestore
├── firestore.indexes.json           # Índexi Firestore
└── pubspec.yaml                     # Dependénsia projetu
```

---

## 🛠️ Teknolojia Ne'ebé Uza

| Kategoria | Teknolojia | Versaun |
|-----------|-----------|---------|
| **Framework** | Flutter | 3.x |
| **Linguajen** | Dart | SDK ^3.9.2 |
| **Autentikasaun** | Firebase Auth + Google Sign-In | ^5.3.1 |
| **Baze Dadus** | Cloud Firestore | ^5.4.3 |
| **Armazenamentu** | Firebase Storage | ^12.4.10 |
| **Notifikasaun** | Firebase Messaging + OneSignal | ^15.2.10 |
| **Protokolu IoT** | MQTT (mqtt_client) | ^9.8.1 |
| **Mapa** | flutter_map (OpenStreetMap) | ^8.2.2 |
| **Gráfiku** | fl_chart | ^1.1.1 |
| **Esportasaun** | csv + pdf + excel | Versaun Ikus |
| **Imajen** | image_picker + flutter_image_compress | ^1.2.1 |

---

## ⚙️ Oinsá Instala & Hala'o

### Pre-Rekizitu
- [Flutter SDK](https://flutter.dev/docs/get-started/install) — Versaun estável ikus
- [Android Studio](https://developer.android.com/studio) ka [VS Code](https://code.visualstudio.com/)
- Konta Firebase (Projetu Firebase konfigurado ona)
- *Broker* MQTT (ezemplu: EMQX, Mosquitto, HiveMQ)

### Pasu Instala

**1. Klona repositóriu**
```bash
git clone <URL-REPOSITÓRIU>
cd smartpond
```

**2. Instala dependénsia**
```bash
flutter pub get
```

**3. Konfigurasaun Firebase**

Asegura `google-services.json` (Android) no `GoogleService-Info.plist` (iOS) iha pasta korretu.

```bash
# Ba Android
android/app/google-services.json

# Ba iOS
ios/Runner/GoogleService-Info.plist
```

**4. Hala'o Aplikasaun**
```bash
flutter run
```

**5. Build APK (Android)**
```bash
flutter build apk --release
```

---

## 🔥 Konfigurasaun Firebase

Projetu nee uza Firebase ho servisu sira tuir mai:

| Servisu Firebase | Objetivu |
|-----------------|---------|
| **Authentication** | Login uza-na'in (Email + Google) |
| **Cloud Firestore** | Armazena data sensór, alerta, konfigurasaun |
| **Firebase Storage** | Foto kolam iha mapa |
| **Firebase Messaging** | Notifikasaun *push* |

**Estrutura Koleksaun Firestore:**
```
/devices/{deviceId}         → Data sensór real-time
/history/{entryId}          → Hitoriku data sensór
/alerts/{alertId}           → Alerta kondisaun anormal
/users/{uid}                → Profil uza-na'in & papél
/mqtt_configs/{configId}    → Konfigurasaun MQTT
/device_locations/{id}      → Lokalizasaun kolam iha mapa
/settings/thresholds        → Konfigurasaun limiár alerta
```

---

## 📡 Konfigurasaun MQTT

Aplikasaun simu data sensór liu husi protokolu MQTT. Formatu payload JSON ne'ebé espera:

```json
{
  "device_id": "pond_001",
  "device_name": "Kolam Tilapia A",
  "temperature": 28.5,
  "humidity": 75.2,
  "w_temperature": 27.8,
  "ph": 7.2,
  "tds": 320,
  "turbidity": 15.3,
  "active": true
}
```

---

## 👤 Sistema Papél Uza-na'in

| Papél | Aksesu |
|-------|--------|
| **Admin** | Haree dispositivo hotu, halo konfigurasaun limiár, atribui uza-na'in, halakon alerta, edita lokalizasaun mapa |
| **Uza-na'in** | Haree deit dispositivo ne'ebé atribuí ba nia, simu alerta, haree hitoriku & mapa |

---

## 🐠 Parámetru Ótimo ba Tilapia Nila

Sistema nee optimizadu ba monitorizasaun peixe ***Oreochromis niloticus*** (Tilapia Nila) bazeia ba orientasaun FAO:

> **Temperatura Bee Ótima:** 26–32°C (Ideál 27–30°C)  
> **pH Ótimo:** 6.5–9.0 (Ideál 7–8)  
> **TDS:** 0–500 ppm (bee moos)  
> **Turbidez:** < 50 NTU (preferível < 30 NTU)  
> **Taxa Sobrevivénsia Esperadu:** 80–95%  
> **Kresimentu Esperadu:** 2–4 g/loron

---

## 📜 Lisensa

Projetu nee harii hanesan parte husi monografia akadémiku iha **Universidade Nasionál Timor Lorosa'e (UNTL)**.

---

## 👨‍💻 Dezenvolvedor

**SAGEDRAL** — Estudante UNTL  
Fakuldade: Siénsia Komputadór  
Programa: Enjerinharia Informátika

---

<div align="center">

*Harii ho ❤️ ba Agrikultura Sustentável iha Timor-Leste*

**SmartPond** — *Teknolojia IoT ba Futuru Agrikultura Timor*

</div>
