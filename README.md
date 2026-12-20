<div align="center">

# 🧾 Invoicely

**A cross-platform invoicing app to manage clients, products, expenses, and invoices — with professional PDF export, accounting exports, backup/restore, local sync, and full Arabic (RTL) support.**

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Drift](https://img.shields.io/badge/Database-Drift%20(SQLite)-blue)
![Riverpod](https://img.shields.io/badge/State-Riverpod-00B4AB)
![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20Desktop-lightgrey)

</div>

---

## 📸 Screenshots

| Dashboard | Invoices | Invoice Form | PDF Preview |
|:---:|:---:|:---:|:---:|
| ![Dashboard](docs/screenshots/dashboard.png) | ![Invoices](docs/screenshots/invoices.png) | ![Form](docs/screenshots/form.png) | ![PDF](docs/screenshots/pdf.png) |

| Clients | Products | Expenses | Dark Mode |
|:---:|:---:|:---:|:---:|
| ![Clients](docs/screenshots/clients.png) | ![Products](docs/screenshots/products.png) | ![Expenses](docs/screenshots/expenses.png) | ![Dark](docs/screenshots/light.png) |

| Settings & Backup |
|:---:|
| ![Settings](docs/screenshots/settings.png) |

---

## 💡 Why Invoicely?

Freelancers and small businesses often juggle spreadsheets, chat messages, and manual PDFs to bill their clients. **Invoicely** brings everything into one offline-first app: manage your clients, inventory, and business expenses, build invoices with live calculations, export clean RTL-ready PDFs or accounting spreadsheets, and keep your data safe with local backup & restore.

---

## ✨ Features

### 🧾 Invoices
- Create and edit invoices with a client picker and product selection
- Live subtotal, tax, and total calculation as you edit (respecting default tax & currency settings)
- Search and filter by status (`draft` / `sent` / `paid` / `overdue`)
- **Automatic overdue detection** — an unpaid invoice past its due date is flagged without storing redundant state
- Visual indicators (red text/icons) for overdue items

### 👥 Clients
- Full CRUD operations
- List and grid views
- Per-client transaction history (all invoices for a given client)

### 📦 Products & Inventory
- Product CRUD
- Stock level tracking — stock is automatically reduced when an invoice is finalized

### 💸 Business Expenses
- Track operating and business expenses with amounts, dates, categories, and notes
- Filter and review spending alongside revenue for clearer cash-flow awareness

### 📊 Dashboard
- Horizontally scrolling summary cards: total revenue, pending invoices, active clients
- Recent activity (last 5 invoices)
- Quick actions: new invoice, new client, new product
- Bottom navigation: Dashboard · Invoices · Clients · Products · Settings

### 📄 PDF Generation & Exports
- Professionally designed invoice template featuring your **business profile, logo, and tax details**
- Preview the PDF before printing
- Native sharing of the generated file
- **Full RTL support for Arabic text** with custom fonts
- **CSV / Excel export** for accounting and external bookkeeping

### 🔄 Local Sync *(In Progress)*
- Peer-to-peer / local network synchronization between devices without relying on cloud hosting
- Designed to keep local SQLite (Drift) writes fast and deterministic across clients

### 🏢 Business Profile & Defaults
- Business identity setup (name, logo, address, tax/VAT number) embedded into exported PDFs
- Configurable default tax rate and currency preferences

### 💾 Backup & Restore 
- Export and restore the local database safely for device migrations or peace of mind

### 📱 Home Screen Widget & Customization
- Home screen widget (`home_widget`) for quick visibility into key invoice & expense metrics
- Light / dark mode
- Persistent sorting preferences

---

## 🛠 Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter / Dart |
| State management | Riverpod (Notifiers) |
| Local database | [Drift](https://drift.simonbinder.eu/) (type-safe SQLite) |
| PDF engine | `pdf` + `printing` |
| Exports | CSV / Excel export utilities |
| Home screen widget | `home_widget` |
| Code generation | `build_runner` |

---

## 🏗 Architecture

Invoicely follows a feature-first structure with a clear separation between UI, state, and data:

```text
lib/
├── core/                 # Shared utilities, theme, constants, export/backup/sync helpers
│   └── database/         # Drift database, tables, DAOs, migrations
├── features/
│   ├── invoices/
│   │   ├── data/         # Repository implementation, DAO access
│   │   ├── domain/       # Models and repository contracts
│   │   └── presentation/ # Screens, widgets, controllers (Notifiers)
│   ├── clients/
│   ├── products/
│   ├── expenses/         # Business expenses tracking
│   ├── dashboard/
│   ├── sync/             # Local sync client/server coordination (in progress)
│   └── settings/         # Business profile, defaults, backup/restore, exports
└── main.dart