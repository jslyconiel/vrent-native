Set-Location $PSScriptRoot

flutter run -d chrome `
    --dart-define=USE_FIREBASE_EMULATORS=true `
    --dart-define=MEDIA_API_URL=http://127.0.0.1:8787