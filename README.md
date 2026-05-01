# EMTrack Mobile App

A comprehensive Flutter application for tire and vehicle management and inspection.

## Features

- 🔐 Secure authentication system
- 🚗 Vehicle management and tracking
- 🛞 Tire inspection and maintenance
- 📊 Real-time dashboard and analytics
- 📱 Cross-platform support (iOS, Android, Web, Desktop)
- 🔒 Secure data storage with encryption
- 🌐 Offline support with sync capabilities

## Getting Started

### Prerequisites

- Flutter SDK (>= 3.9.2)
- Dart SDK
- Android Studio / VS Code
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/weblordoffice/flutter_emt_project_new.git
cd flutter_emt_project_new
```

2. Install dependencies:
```bash
flutter pub get
```

3. Run the app:
```bash
flutter run
```

## Project Structure

```
lib/
├── controllers/          # State management controllers
├── models/              # Data models
├── services/            # API and business logic services
├── utils/               # Utility functions and helpers
├── views/               # UI screens and components
├── widgets/             # Reusable UI components
├── routes/              # Navigation and routing
└── bindings/            # Dependency injection
```

## Security Features

- 🔐 Encrypted secure storage for sensitive data
- 🍪 Secure cookie-based authentication
- 🛡️ Input validation and sanitization
- 🔒 API request/response encryption
- 🚫 No sensitive data in version control

## Build & Deployment

### Android
```bash
flutter build apk --release
```

### iOS
```bash
flutter build ios --release
```

### Web
```bash
flutter build web --release
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## Security Notes

⚠️ **Important**: This application handles sensitive user data. Ensure:
- Never commit sensitive files (keys, passwords, certificates)
- Use environment variables for API keys
- Follow secure coding practices
- Regular security audits

## License

This project is proprietary and confidential.

## Support

For technical support, please contact the development team.

---

**🔒 Security First**: All sensitive data is properly secured and never committed to version control.
