# SpendWise – Personal Finance Management Application

SpendWise is a Flutter-based personal finance management application designed to help users record, organise and monitor their income, expenses, budgets and financial activities.

The application uses a local SQLite database and Supabase backend integration to support offline data access and online synchronisation. It follows a layered, MVVM-style architecture and uses Riverpod for state management.

## Key Features

### 1. Dashboard

- View total income and expenses.
- Monitor the current financial balance.
- View monthly spending.
- Access recent transactions.

### 2. Transaction Management

- Create income and expense transactions.
- View transaction records.
- Update existing transactions.
- Delete transactions.
- Organise transactions by category.

### 3. Budget Management

- Create monthly budgets.
- Set overall or category-specific budgets.
- Update and delete budgets.
- View budget information for selected months.

### 4. Category Management

- View available transaction categories.
- Create custom income and expense categories.
- Update and delete custom categories.
- Synchronise custom categories with the cloud.

### 5. Reports

- View financial summaries.
- Analyse income and expenses.
- Visualise spending information using charts.

### 6. Authentication and Profile

- User registration and login.
- Supabase authentication integration.
- User profile screen.

## Technology Stack

| Technology / Package | Purpose                                |
| -------------------- | -------------------------------------- |
| Flutter              | Cross-platform application development |
| Dart                 | Programming language                   |
| Supabase             | Backend services and cloud database    |
| SQLite (`sqflite`)   | Local data storage                     |
| Riverpod             | State management                       |
| GoRouter             | Application navigation                 |
| connectivity_plus    | Network connectivity monitoring        |
| fl_chart             | Financial charts and visualisation     |
| uuid                 | Unique record identifiers              |
| intl                 | Date and number formatting             |
| material_ui          | User interface components              |

## Application Architecture

SpendWise follows a layered, MVVM-style architecture to separate presentation, state management and data-access responsibilities.

```text
lib/
│
├── core/
│   ├── config/
│   ├── services/
│   └── theme/
│
├── data/
│   ├── database/
│   ├── models/
│   └── repositories/
│
├── features/
│   ├── auth/
│   │   ├── data/
│   │   ├── viewmodels/
│   │   └── views/
│   │
│   ├── dashboard/
│   ├── transactions/
│   │   ├── viewmodels/
│   │   └── views/
│   │
│   ├── budgets/
│   ├── categories/
│   └── reports/
│
├── routing/
│
├── app.dart
└── main.dart
```

### Main architectural responsibilities

- **Views:** Display application screens and handle user interactions.
- **ViewModels:** Manage application state using Riverpod.
- **Repositories:** Handle CRUD operations and coordinate local and cloud data access.
- **Models:** Represent transactions, budgets and categories.
- **Database:** Manage local SQLite storage and database migrations.
- **Core services:** Handle connectivity monitoring, synchronisation and sync-completion notifications.
- **Supabase:** Provide authentication and cloud data storage.

## Online and Offline Functionality

SpendWise uses SQLite for local data storage and Supabase for cloud data storage.

### Offline operation

- Users can access locally stored financial records.
- Transaction, budget and category operations can be performed locally.
- Pending changes are retained for later synchronisation.
- Network failures are handled without requiring every operation to depend on an active internet connection.

### Online synchronisation

The `SyncManager` coordinates synchronisation for three data modules:

1. Transactions
2. Budgets
3. Categories

The application monitors network connectivity and attempts synchronisation when connectivity is restored or when the application returns to the foreground.

The repositories upload pending changes and retrieve cloud records. Soft deletion is used for synchronised records to propagate deletion information between local and cloud storage.

`SyncEvents` notifies active Riverpod providers when a synchronisation cycle completes so that displayed data can be refreshed.

## Backend Integration

SpendWise uses Supabase for authentication and cloud database operations.

The application uses the Supabase Flutter client to communicate with the backend.

Cloud tables used by the application:

- `transactions`
- `budgets`
- `categories`

Database access is protected through Supabase Row Level Security policies so that users can access their own records.

## Installation and Setup

### Requirements

- Flutter SDK
- Dart SDK
- Android Studio or Visual Studio Code
- Android emulator or physical Android device
- Supabase project

### 1. Clone the repository

```bash
git clone https://github.com/nskshaadh15/spendwise.git
cd spendwise
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Configure Supabase

Configure the Supabase project URL and publishable key in:

```text
lib/core/config/supabase_config.dart
```

Ensure that the required database tables, columns, permissions and Row Level Security policies are configured in your Supabase project.

Do not place service-role keys, database passwords or other privileged credentials in the Flutter application.

### 4. Run the application

```bash
flutter run
```

## Testing

The application should be tested for:

- User authentication.
- Transaction CRUD operations.
- Budget CRUD operations.
- Category CRUD operations.
- Offline record creation and modification.
- Synchronisation after restoring connectivity.
- Cloud-to-local data retrieval.
- Network failure handling.
- Financial summary updates.
- Navigation between application screens.

Run static analysis using:

```bash
flutter analyze
```

Run Flutter tests using:

```bash
flutter test
```

## Project Information

**Project:** SpendWise – Personal Finance Management Application

**Framework:** Flutter

**Language:** Dart

**Backend:** Supabase

**Local Database:** SQLite

**State Management:** Riverpod

**Repository:** https://github.com/nskshaadh15/spendwise

## Future Improvements

- More advanced financial analytics.
- Improved synchronisation conflict resolution.
- Additional financial insights and visualisations.
- Enhanced automated testing.
- Additional security and usability improvements.

## Academic Project

This application was developed as part of the CI6330 – Mobile Application Development module coursework at Kingston University.

**Developer:** Individual coursework project.
