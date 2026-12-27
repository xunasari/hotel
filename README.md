# Grand Oasis - Multiplatform Hotel Management System 🏨

A production-ready, responsive Hotel Management Application built with Flutter, designed for Windows Desktop, Android, and iOS. Optimized for an 80-room hotel with a clean, simple, and intuitive UI for hotel receptionists and managers.

---

## 🌟 Key Features

### 1. Compact Room Cards & High-Density Desktop Layout (Minimal Scrolling)
- **Compact View Mode**: Redesigned ultra-space-efficient room cards with tight padding, compact typography, and sleek status badges.
- **Dynamic 6 to 7 Columns on Windows Desktop**:
  - Ultra-Wide Desktop ($\ge 1550\text{px}$): **7 columns**
  - Wide Desktop ($1300\text{px} - 1550\text{px}$): **6 columns**
  - Standard Desktop ($1050\text{px} - 1300\text{px}$): **5 columns**
  - Small Desktop / Large Tablet ($820\text{px} - 1050\text{px}$): **4 columns**
  - Tablet ($580\text{px} - 820\text{px}$): **3 columns**
  - Mobile ($400\text{px} - 580\text{px}$): **2 columns**
  - Phone Portrait ($< 400\text{px}$): **1 column**
- **1-Click View Density Toggle**: Easily switch between **Compact View** and **Comfortable View** via the top toolbar button.

### 2. Room Statuses with New "Reserved" (محتجزة / محجوزة) Status
- 🟢 **Available / Empty (Green)**: Room is clean and ready for immediate walk-in guest check-in.
- 🔴 **Occupied (Red)**: Guest currently staying with active running bill and itemized services.
- 🔵 **Reserved (Blue / Cyan)**: Room reserved for tonight or upcoming arrival. Displays guest name, contact phone number, and scheduled arrival time. Quick actions to "Check-In Reserved Guest" or "Cancel Reservation".
- 🟠 **Cleaning / Maintenance (Amber)**: Room requires housekeeping; 1-click "Mark as Cleaned".

### 3. Multi-Language & RTL Localization (English & Arabic)
- Full support for both **English (LTR)** and **العربية (RTL)**.
- Integrated with `flutter_localizations` (`GlobalMaterialLocalizations`, `GlobalWidgetsLocalizations`, `GlobalCupertinoLocalizations`).
- Instant 1-click language switcher (`EN` / `عربي`) in the app bar.
- Locale selection is automatically persisted across app restarts via `SharedPreferences`.

### 4. Room Dashboard (80 Rooms Preloaded)
- **80 Initialized Rooms** across 4 floors:
  - Floor 1: Rooms 101–120 (Standard Singles & Doubles)
  - Floor 2: Rooms 201–220 (Deluxe Doubles & King Rooms)
  - Floor 3: Rooms 301–320 (Twin Bedrooms & Junior Suites)
  - Floor 4: Rooms 401–420 (Family Suites & Royal Presidential Suites)
- **Top KPI Cards**: Total Rooms (80), Available (Green), Occupied (Red), Reserved (Blue), Cleaning (Amber), and Total Active Revenue (Gold).
- **Search & Multi-Filters**: Filter by status (All, Available, Occupied, Reserved, Cleaning), Floor level (1 to 4), and Bed count (1, 2, 3+ Beds).

### 5. Administrative Room Management (Add & Delete)
- **Add Room**: Specify Room Number, Bedroom Count, Floor, Category, and Base Nightly Rate ($/night). Duplicate room numbers are validated and rejected.
- **Delete Room**: Delete rooms with confirmation modal.
- **Reset to 80 Rooms**: Administrative button to restore the initial 80 rooms state at any time.

### 6. Room Details, Guest Flow & Room Service (Food & Drinks)
- **Guest Check-in & Reservations**:
  - Full guest info: Name, Phone, ID/Passport, Check-in/Arrival Date, Duration, Special notes.
- **Food, Drinks & Services Catalog**:
  - **Quick Menu**: Preset items with 1-click addition (*Club Sandwich, Continental Breakfast, Arabic Mezze, Grilled Steak, Margherita Pizza, Espresso, Arabic Coffee, Orange Juice, Mint Lemonade, Express Laundry, Extra Bed, Airport Transfer*, etc.).
  - **Custom Item Entry**: Category selection (*Food, Drink, Service, Other*), Custom Title, Price ($), Quantity, and Notes.
  - **Itemized Order Log**: Timestamped list of consumed items with quantity adjuster (`+` / `-`) and remove action.
- **Real-Time Bill Calculation**:
  $$\text{Total Bill} = (\text{Nights} \times \text{Nightly Rate}) + \sum \text{Food} + \sum \text{Drinks} + \sum \text{Services}$$
- **Checkout & Folio / Invoice**: Settle bill and generate a formal Guest Folio / Invoice with breakdown and invoice number.

---

## 🚀 Running the Application

### Windows Desktop:
```bash
flutter run -d windows
```
Direct executable: `D:\hotel\build\windows\x64\runner\Debug\hotel.exe`

### Running Tests:
```bash
flutter test
```
All 9 test suites pass cleanly.

### Code Analysis:
```bash
flutter analyze
```
Result: `No issues found!`
