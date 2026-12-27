# Book Store

An **offline-first Flutter application** built for bookstores, book fairs, pop-up bookstalls, and shared-investment book tables. Scan ISBN barcodes, search titles manually, manage stock and investment pools, record sales with customer-ready receipts, track daily growth charts and peak hours, audit every action, and export Unicode-safe reports — all directly on the device with no internet connection required.

> **Looking for a non-technical guide?** Open **[`Book_Store_User_Guide.pdf`](./Book_Store_User_Guide.pdf)** — a 10-page illustrated manual written in plain language for bookstore owners and stall staff.

---

## Key Features

### 1. Onboarding & Staff Profile
- Branded splash screen, staff name entry with validation, and orbital scanner-startup loader.
- Active staff name is saved locally and printed on every **Bill Pad** receipt (`Handled by: ...`).
- Switch shift owners anytime from the navigation drawer (**Menu → Edit** next to `Staff`).

### 2. Dashboard: Live ISBN Scanning & Instant Lookup
- Live camera barcode scanner (`mobile_scanner`) with **Pause / Play** battery-saving toggle, hardware torch control (gracefully disabled when paused or unavailable), and haptic feedback on Android (`createWaveform`).
- Instant lookup card displaying **Original MRP**, **Current Discount %**, and **Discounted Price** in Indian Rupee (`₹`) numbering (`1,23,456`).
- Red out-of-stock highlighting on both scan/search cards and detail views.
- Manual search bar (`Search ISBN, title, or author`) that pauses the inline phone camera while typing to save screen space and reliably restarts the camera when cleared.
- **Book Details** view showing ISBN-13, ISBN-10, pricing & discount breakdown, buying cost, minimum selling floor, inventory counts, and a direct **`Mark 1 Sold`** button (guarded when out of stock or below minimum floor).

### 3. Stock & Inventory Management
- Dedicated **Stock** tab with instant search (`ISBN, title, or author`), availability chips (**All**, **In Stock**, **Out of Stock**), and horizontal **Category** filter chips.
- Clean cards displaying **Sell Price**, strikethrough **MRP**, category badge, remaining stock badge (e.g., `1 left`) or red **`Unavailable • Out of stock`**, checkbox for bulk checkout, and quick **Edit** pencil shortcut.
- Multi-select **Mark Sold** action bar (safely disabled as `Out of Stock` if only unavailable titles are selected).
- Low-stock items can be identified quickly by filtering **In Stock** and checking remaining badges (`1 left`, `2 left`) against **Top Selling Books** in Sales.

### 4. Sales & Analytics
- Filter scopes: **Today**, **All Time**, or custom **Date Range** (*From – To* calendar picker).
- Summary card showing **verified revenue (`₹`)** and **copies sold**, with a clear warning note whenever unverified-MRP items are excluded from revenue totals.
- Unified **Bills** vs. **By Book** toggle capped to 3 preview cards on the main tab, plus **`See More • View All Entries`** full-screen searchable sales history (`All Sales`).
- **Bill Pad** digital receipt preview showing Bill #, timestamp, ISBN, staff member, Original MRP, Catalog Selling Price, Billed Selling Price, Customer Savings, and `Edited Price` indicator.
- **Edit Selling Price** modal with built-in safeguards: blocks `₹0` unless **Complimentary** is explicitly enabled, and requires confirmation (**`Below Minimum Floor? Confirm Override`**) for prices below the minimum selling floor.
- **Revert Sale** confirmation dialog that removes the sale from revenue, restores stock quantity, and writes a `Reversal` activity log entry.
- **Advanced Sales Insights**:
  - **Most Frequently Sold** (by copies)
  - **Top Performing Over Time** (by verified revenue)
  - **Peak Sales Day**
  - **Peak Sales Hour** & best period
- Interactive **Daily Sales Market Chart** toggling between **Revenue (`₹`)** and **Volume (`copies`)**, with day-over-day delta pill, volume mini-bars, silent zero-sale day continuity across custom date ranges (up to 90 days), and tap/drag point inspection.
- **Customer Purchase Times** (`Morning`, `Afternoon`, `Evening`, `Night`) and **Top Selling Books** horizontal bar charts.

### 5. Offline Data Export (Unicode-Safe)
- **Sales Analytics PDF** (`Export PDF` on the **Sales** tab): exports the selected scope (`Today`, `All Time`, or `Date Range`) with Header, Summary & Key Insights, Book-Wise Sales Breakdown, Daily Sales Trend, and full Sales Bills & Price Breakdown tables.
- **Activity Logs Exports** (**Menu → Activity Logs**): export filtered or complete logs as **PDF (`.pdf`)**, **Plain Text (`.txt`)**, or **Excel (`.xlsx`)**.
- Bundles **Roboto**, **WorkSans**, and **Hind** TTF fallback fonts so **`₹`** and regional scripts (e.g., Devanagari/Bengali/Unicode characters) render reliably in PDFs.
- Opens the native OS share sheet (`share_plus`) immediately without cluttering the gallery.

### 6. Activity Logs & Audited Deletion
- Automatic offline audit trail covering 12 categories: `Navigation`, `Scan`, `Search`, `Selection`, `Sale`, `Reversal`, `Catalog`, `Category`, `Profile`, `Export`, `Camera`, and `Audit`.
- Filter by **Today**, **From/To Date**, **From/To Time** (including overnight ranges), category chips, and bottom **Search in logs…** bar, plus a button to collapse/expand filters.
- Permanent **Delete** modal previews the exact matching count before deleting and automatically records an **`Audit`** log entry documenting every deletion batch.

### 7. Dynamic Catalog & Investment Pool Categories
- **Manage Books** (**Menu → Manage Books**): summary banner tracking **Titles**, **Copies Left**, **Unsold Cost**, and **Total Invested**; search by **title, author, ISBN, or category**; add, edit, or remove books.
- **Add / Edit Book Form**: inline barcode scan sheet, automatic **ISBN-13 ↔ ISBN-10** conversion (`978…`), auto-calculated discount % and estimated profit/loss vs. buying cost, minimum selling floor protection, and auto-synced Total / Sold / Remaining quantities.
- **Book Categories** (**Menu → Book Categories**): color-coded dynamic pools ideal for separating shared/partner vs. personal stock (starter pools seeded once on first run), displaying per-pool titles, remaining copies, and total invested amount, with inline duplicate validation.

### 8. Responsive Design & Accessibility
- Phones (`< 600dp` width) lock to portrait for comfortable one-handed scanning; tablets (`>= 600dp`) unlock landscape rotation with a side-by-side scanner + search layout and a 2-column **Stock** grid.
- Supports dynamic font scaling cleanly across screens and dialogs, with semantic labels and >= 48dp touch targets.

---

## Offline Storage & Privacy

All data stays locally on the device — there is no backend server, analytics SDK, or cloud sync:

| Data | Storage Mechanism |
| --- | --- |
| Dynamic book catalog | Local JSON file (`book_catalog_v1.json`) in app documents directory |
| Activity audit logs | Append-only JSON Lines (`activity_logs.jsonl`) in app support directory |
| Staff name, dynamic categories (`book_store_dynamic_categories_v1`), sales & stock adjustments | `SharedPreferences` |
| Generated PDF / TXT / XLSX reports | Temporary directory, handed directly to the OS share sheet |

**Android permissions** ([`AndroidManifest.xml`](./android/app/src/main/AndroidManifest.xml)):
- `android.permission.CAMERA` — barcode scanning (`android.hardware.camera`, `required="false"`).
- `android.permission.VIBRATE` — scan success/failure haptic feedback.

---

## Getting Started

### Prerequisites
- Flutter SDK compatible with Dart `^3.13.4`
- Android Studio / Android SDK (Java 17 configured in [`android/app/build.gradle.kts`](./android/app/build.gradle.kts)) and a connected device or emulator (`applicationId`: `com.example.book_store`)

### Common Commands

```bash
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run unit & widget tests
flutter test

# Run on a connected device
flutter run

# Build a release APK
flutter build apk --release
```

> **Release signing note:** `android/app/build.gradle.kts` currently signs `release` builds with debug keys for local testing. Configure a proper upload/release keystore and unique `applicationId` before publishing to a store.

---

## Current Scope & Limitations
- **Local-only storage:** Data is not automatically synced across devices or backed up to the cloud — export PDF/Excel backups regularly (especially after busy fair days) and before deleting activity logs.
- **Low-stock alerts:** There is no dedicated automatic low-stock notification threshold yet; filter **Stock → In Stock** and monitor badges such as `1 left` / `2 left` alongside **Top Selling Books**.
- **Physical barcode & torch hardware:** Hardware flash and optical scanning depend on device camera support.