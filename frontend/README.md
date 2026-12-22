# Servia Flutter frontend

## Run
```bash
flutter create . --platforms=android,ios,web,windows,macos,linux
flutter pub get
flutter run -d chrome --dart-define=SERVIA_API_URL=http://localhost:8080/api
```

A single responsive app includes role-switchable Customer, Provider and Admin workspaces. Bookings are written locally first and queued in the SQLite outbox. When the backend responds, the booking status is updated to synced. API calls fall back gracefully to local demo mode when unavailable.

For Android emulator API URL use `http://10.0.2.2:8080/api`. Configure a production HTTPS URL using `--dart-define=SERVIA_API_URL=...`.
