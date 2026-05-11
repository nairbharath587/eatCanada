The project follows the Effective Dart: Style Guide [https://dart.dev/effective-dart/style]

Setup Guide:

This guide explains how to set up and run the eatCanada Flutter app on a Windows computer from scratch.

1. Install Git
   - Download from: https://git-scm.com/downloads
   - Run the installer and keep all default settings.
   - Verify installation:
     git --version

2. Install Flutter SDK
   - Download from: https://docs.flutter.dev/get-started/install/windows
   - Extract to: C:\src\flutter
   - Add C:\src\flutter\bin to your PATH environment variable.
   - Verify installation:
     flutter --version

3. Install Android Studio
   - Download from: https://developer.android.com/studio
   - During setup, check these:
       * Android SDK
       * Android SDK Platform
       * Android Virtual Device
   - After installation, open Android Studio → More Actions → SDK Manager.
     Ensure these are installed:
       * Android SDK Command-line Tools
       * Android SDK Platform-Tools
       * Android Emulator
   - Create an emulator:
       * Device Manager → Create Device → Pixel 6 → Next → Select Android 13 → Download → Finish

4. Configure Flutter for Android Studio
   Run:
     flutter doctor

   If Android Studio SDK is missing, run:
     flutter config --android-sdk "C:\Users\<YourUser>\AppData\Local\Android\Sdk"

   Re-run:
     flutter doctor

5. Install a Code Editor
   - VS Code: https://code.visualstudio.com
     → Install Flutter & Dart extensions
   OR
   - Use Android Studio

6. Install Firebase CLI
   - Install Node.js: https://nodejs.org/
   - Then run:
     npm install -g firebase-tools
   - Login: (At this point try running the project first; if Firebase errors occurs, please send Daiwik Bhola a message with your email to get access to the Firebase project.)
     firebase login

7. Get the Project
   - Clone from GitLab:
       git clone https://gitlab.com/twu8/2025-3-cmpt385-05.git
       cd 2025-3-cmpt385-05

8. Install Dependencies
   - Run inside project folder:
       flutter pub get

9. Run the App
    - Start Android Emulator (from Android Studio).
    - Run:
        flutter run
    OR
    - Press F5 in VS Code to start debugging.

10. A ready to run apk build is available at:
    https://gitlab.com/twu8/2025-3-cmpt385-05/-/releases/1.0 

11. To view admin features:
    - Use these credentials to log in:
      Email: testingthisproject52@gmail.com
      Password: password123

12. To test client features:
    - Visit the Firebase Database and change your role in 
    users>pbUTkQotYHdrOVMa9vKFEYPs7JH3>role to "client"
    then re-log into the app.


Troubleshooting
---------------
| Problem | Fix |
|----------|-----|
| flutter not recognized | Add C:\src\flutter\bin to PATH |
| Emulator not visible | Start manually from Android Studio → Device Manager |
| Firebase errors | Verify firebase_options.dart linked to Firebase project |
| Gradle/SDK issues | Run: flutter doctor --android-licenses |

--------
After completing these steps, your eatCanada project will run successfully on Windows, connected to Firebase.
