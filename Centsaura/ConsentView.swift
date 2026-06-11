import SwiftUI

struct ConsentView: View {
    @AppStorage("hasAgreedToTerms") private var hasAgreedToTerms = false
    @State private var cameraAgreed = false
    @State private var dataAgreed = false
    @State private var screenTimeAgreed = false
    @State private var showPrivacySheet = false

    var allAgreed: Bool {
        cameraAgreed && dataAgreed && screenTimeAgreed
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            Circle()
                .fill(Color.centsauraCoral.opacity(0.09))
                .frame(width: 220, height: 220)
                .blur(radius: 52)
                .offset(y: -100)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {

                    // Header
                    VStack(spacing: 12) {
                        Image("CentsauraLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 64, height: 64)
                            .padding(.top, 60)

                        Text("Before we begin")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)

                        Text("Centsaura needs a few permissions to work. Please read and agree to each one before continuing.")
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    // Consent cards
                    VStack(spacing: 14) {

                        ConsentCard(
                            icon: "camera.fill",
                            title: "Camera Access",
                            declaration: "Centsaura uses your camera to count push-up and sit-up reps in real time using on-device body pose detection. No video is ever recorded, saved, or transmitted. All processing happens entirely on your device.",
                            agreed: $cameraAgreed
                        )

                        ConsentCard(
                            icon: "lock.shield.fill",
                            title: "Screen Time & App Blocking",
                            declaration: "Centsaura uses Apple's Family Controls framework to block shopping apps at the system level. This grants Centsaura the ability to restrict access to selected apps and prevent their reinstallation for the duration of the 30-day challenge.",
                            agreed: $screenTimeAgreed
                        )

                        ConsentCard(
                            icon: "internaldrive.fill",
                            title: "Local Data Storage",
                            declaration: "Centsaura stores your streak, bypass count, journal entries, and settings locally on your device using a shared App Group. This data never leaves your device and is never shared with third parties, sold, or used for advertising.",
                            agreed: $dataAgreed
                        )

                    }
                    .padding(.horizontal, 20)

                    // Privacy policy link
                    Button {
                        showPrivacySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 13))
                            Text("Read our full Privacy Policy")
                                .font(.system(size: 14, design: .rounded))
                                .underline()
                        }
                        .foregroundColor(.centsauraCoral.opacity(0.8))
                    }

                    // Legal note
                    Text("By continuing you confirm you are 13 years of age or older and agree to Centsaura's Terms of Use and Privacy Policy. If you are under 18, you confirm a parent or guardian has reviewed and agreed to these terms with you.")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    // Continue button
                    Button {
                        hasAgreedToTerms = true
                    } label: {
                        HStack(spacing: 10) {
                            if !allAgreed {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 16))
                                Text("Agree to all to continue")
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16))
                                Text("Continue")
                            }
                        }
                        .primaryButtonStyle()
                        .opacity(allAgreed ? 1.0 : 0.4)
                    }
                    .disabled(!allAgreed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 52)
                }
            }
        }
        .sheet(isPresented: $showPrivacySheet) {
            PrivacyPolicyView()
        }
    }
}

// MARK: - Consent Card
struct ConsentCard : View { let icon: String
    let title: String
    let declaration: String
    @Binding var agreed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.centsauraCoral.opacity(0.12))
                        .frame(width: 40, height: 40)
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.centsauraCoral)
                }
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Spacer()
            }

            Text(declaration)
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .lineSpacing(4)

            Divider()
                .background(Color.centsauraDivider)

            Button {
                withAnimation(.spring(response: 0.3)) {
                    agreed.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(agreed ? Color.centsauraCoral : Color.clear)
                            .frame(width: 22, height: 22)
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(agreed ? Color.centsauraCoral : Color.centsauraDivider, lineWidth: 1.5)
                            .frame(width: 22, height: 22)
                        if agreed {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.centsauraTextInverted)
                        }
                    }
                    Text(agreed ? "I understand and agree" : "I have read and understand this")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(agreed ? .centsauraCoral : .centsauraTextSecondary)
                }
            }
        }
        .padding(18)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    agreed ? Color.centsauraCoral.opacity(0.35) : Color.centsauraDivider,
                    lineWidth: 1
                )
        )
        .shadow(color: agreed ? Color.centsauraCoral.opacity(0.12) : .clear, radius: 12, x: 0, y: 4)
    }
}

// MARK: - Privacy Policy View
struct PrivacyPolicyView: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("Privacy Policy")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                    }
                    .padding(.top, 24)

                    Text("Last updated: June 2026")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))

                    policySection(title: "Account & Sign-In", body: "To use Centsaura you create an account with your email address and a password. Authentication and account storage are handled by our backend provider, Supabase. We use your email to sign you in, secure your account, and send password-reset emails. We never sell it.")

                    policySection(title: "Camera", body: "Centsaura uses the device camera solely to detect body pose landmarks for counting exercise repetitions. No video or images are recorded, stored, or transmitted at any time. All pose detection is performed on-device using Apple's Vision framework.")

                    policySection(title: "Screen Time & Family Controls", body: "Centsaura uses Apple's Family Controls framework to restrict access to shopping apps and websites you choose. The identities of the apps and sites you block — and any attempt to open them — stay entirely on your device and are NEVER sent to our servers or anyone else. We do not access, monitor, or report on any other app usage.")

                    policySection(title: "Data We Sync", body: "Your challenge progress — streak, days completed, and a record that a bypass attempt occurred (with its time, a coarse type, and any exercise reps completed) — is synced to your account on our backend so it persists across reinstalls and devices. This is protected by row-level security so only you can read it. We do NOT sync the names of blocked apps, your journal text, or your savings figures.")

                    policySection(title: "On-Device Data", body: "Journal entries, savings amounts, vault items, settings, and goals are stored locally on your device in a shared App Group and are not transmitted to our servers.")

                    policySection(title: "No Data Sales", body: "Centsaura does not sell, rent, or trade any user data to any third party under any circumstances.")

                    policySection(title: "No Third-Party Analytics", body: "Centsaura does not include third-party analytics, advertising, or tracking SDKs. We collect no location data, contacts, health data, advertising identifiers, or browsing history.")

                    policySection(title: "Account Deletion", body: "You can permanently delete your account and all associated server data at any time from Settings → Account → Delete Account.")

                    policySection(title: "Minors", body: "Centsaura is intended for users 13 years of age and older. We do not knowingly collect data from children under 13; if we learn we have, we delete it. Users between 13 and 17 should only use Centsaura with the involvement of a parent or guardian, who is responsible for supervising any physical-activity challenges. We collect the same limited data from all users regardless of age and never use it for advertising or profiling.")

                    policySection(title: "Contact", body: "For any privacy questions contact us at centsaura.netlify.app")

                    Spacer(minLength: 60)
                }
                .padding(.horizontal, 24)
            }
        }
    }

    func policySection(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text(body)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .lineSpacing(5)
        }
        .padding(16)
        .background(Color.centsauraCardBg)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.centsauraDivider, lineWidth: 1)
        )
    }
}
