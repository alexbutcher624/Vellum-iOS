import SwiftUI

@main
struct VellumApp: App {
    @StateObject private var store = StorageManager()
    @StateObject private var settings = AppSettings()
    @State private var isUnlocked = false
    @State private var passcodeInput = ""
    @State private var showError = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if settings.appLockEnabled && !isUnlocked {
                    appLockScreen
                } else {
                    ContentView(store: store, settings: settings)
                }
            }
            .tint(VellumTheme.sapphire)
            .preferredColorScheme(settings.appearance.colorScheme)
            .onAppear {
                if !settings.appLockEnabled {
                    isUnlocked = true
                }
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background {
                    store.saveNow()
                    if settings.appLockEnabled {
                        isUnlocked = false
                    }
                }
            }
        }
    }

    private var appLockScreen: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundStyle(VellumTheme.sapphire)
            Text("Vellum is Locked")
                .font(VellumTheme.serifTitle(28))
                .foregroundStyle(VellumTheme.inkPrimary)
            Text("Unlock with \(SecurityService.biometricTypeName) or your passcode.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            SecureField("Passcode", text: $passcodeInput)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
                .multilineTextAlignment(.center)

            if showError {
                Text("Incorrect passcode")
                    .font(.caption)
                    .foregroundStyle(VellumTheme.vermilion)
            }

            HStack(spacing: 12) {
                Button("Unlock") {
                    if SecurityService.verify(passcode: passcodeInput, hash: settings.appPasscodeHash, salt: settings.appPasscodeSalt) {
                        isUnlocked = true
                        passcodeInput = ""
                        showError = false
                    } else {
                        showError = true
                    }
                }
                .buttonStyle(.borderedProminent)

                if SecurityService.canUseBiometrics {
                    Button {
                        Task {
                            if await SecurityService.authenticateWithBiometrics(reason: "Unlock Vellum") {
                                isUnlocked = true
                            }
                        }
                    } label: {
                        Label(SecurityService.biometricTypeName, systemImage: "faceid")
                    }
                    .buttonStyle(.bordered)
                }
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VellumTheme.appBackground)
    }
}
