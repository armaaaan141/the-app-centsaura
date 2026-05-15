import SwiftUI

// MARK: - Auth Container View
struct AuthContainerView: View {
    @StateObject private var auth = AuthManager.shared
    @EnvironmentObject var theme: ThemeManager
    @State private var showLogin = true
    @State private var transitionEdge: Edge = .trailing

    var body: some View {
        ZStack {
            // Premium animated background
            theme.background.ignoresSafeArea()
            AuthAnimatedBackground().environmentObject(theme)

            if auth.isLoggedIn && !auth.isEmailVerified {
                VerifyEmailView()
                    .environmentObject(auth)
                    .environmentObject(theme)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else if showLogin {
                LoginView(showLogin: $showLogin)
                    .environmentObject(auth)
                    .environmentObject(theme)
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
            } else {
                SignUpView(showLogin: $showLogin)
                    .environmentObject(auth)
                    .environmentObject(theme)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
    }
}

// MARK: - Auth Animated Background
struct AuthAnimatedBackground: View {
    @EnvironmentObject var theme: ThemeManager
    @State private var animate = false

    var body: some View {
        ZStack {
            // Top right orange glow
            Circle()
                .fill(theme.coral.opacity(animate ? 0.18 : 0.08))
                .frame(width: 320, height: 320)
                .blur(radius: 80)
                .offset(x: animate ? 80 : 140, y: animate ? -180 : -260)

            // Bottom left deep orange glow
            Circle()
                .fill(theme.coralDeep.opacity(animate ? 0.14 : 0.06))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: animate ? -120 : -180, y: animate ? 240 : 320)

            // Floating mid orb
            Circle()
                .fill(theme.coral.opacity(0.06))
                .frame(width: 200, height: 200)
                .blur(radius: 60)
                .offset(x: animate ? 100 : -100, y: animate ? 50 : -50)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 6).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

// MARK: - Login View
struct LoginView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var theme: ThemeManager
    @Binding var showLogin: Bool

    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var animateIn = false
    @FocusState private var focusedField: Field?

    enum Field { case email, password }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 28) {
                Spacer(minLength: 60)

                // Animated Sphere Logo
                ZStack {
                    Circle()
                        .fill(theme.coral.opacity(0.15))
                        .frame(width: 140, height: 140)
                        .blur(radius: 30)
                        .scaleEffect(animateIn ? 1.0 : 0.5)

                    CentsauraSphere(size: 84)
                        .scaleEffect(animateIn ? 1.0 : 0.7)
                        .opacity(animateIn ? 1 : 0)
                }

                VStack(spacing: 10) {
                    Text("Welcome back.")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundColor(theme.textPrimary)
                        .opacity(animateIn ? 1 : 0)
                        .offset(y: animateIn ? 0 : 12)

                    Text("Sign in to continue your discipline.")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(theme.textSecondary)
                        .opacity(animateIn ? 1 : 0)
                        .offset(y: animateIn ? 0 : 12)
                }

                // Fields
                VStack(spacing: 14) {
                    PremiumAuthField(
                        icon: "envelope.fill",
                        placeholder: "Email address",
                        text: $email,
                        keyboardType: .emailAddress,
                        isFocused: focusedField == .email
                    )
                    .focused($focusedField, equals: .email)

                    ZStack(alignment: .trailing) {
                        PremiumAuthField(
                            icon: "lock.fill",
                            placeholder: "Password",
                            text: $password,
                            isSecure: !showPassword,
                            isFocused: focusedField == .password
                        )
                        .focused($focusedField, equals: .password)

                        Button {
                            SoundManager.shared.tap()
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 14))
                                .foregroundColor(theme.textSecondary)
                                .padding(.trailing, 18)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 16)

                // Error
                if let error = auth.authError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(theme.red)
                        Text(error)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(theme.red)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(theme.red.opacity(0.1))
                    .cornerRadius(10)
                    .padding(.horizontal, 24)
                    .transition(.scale.combined(with: .opacity))
                }

                // Sign In Button — Premium with shadow
                PrimaryAuthButton(
                    title: "Sign In",
                    icon: "arrow.right",
                    isLoading: auth.isLoading,
                    isDisabled: email.isEmpty || password.isEmpty
                ) {
                    SoundManager.shared.impact()
                    focusedField = nil
                    auth.logIn(email: email, password: password)
                }
                .padding(.horizontal, 24)
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 20)

                // Divider
                HStack(spacing: 12) {
                    Rectangle().fill(theme.divider).frame(height: 1)
                    Text("OR")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(theme.textSecondary)
                        .kerning(2)
                    Rectangle().fill(theme.divider).frame(height: 1)
                }
                .padding(.horizontal, 24)

                // Switch to Sign Up
                Button {
                    SoundManager.shared.tap()
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                        showLogin = false
                        auth.authError = nil
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text("New to Centsaura?")
                            .foregroundColor(theme.textSecondary)
                        Text("Create account")
                            .foregroundColor(theme.coral)
                    }
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                }

                Spacer(minLength: 60)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) {
                animateIn = true
            }
        }
    }
}

// MARK: - Sign Up View
struct SignUpView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var theme: ThemeManager
    @Binding var showLogin: Bool

    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showPassword = false
    @State private var animateIn = false
    @FocusState private var focusedField: Field?

    enum Field { case name, email, password, confirm }

    private var passwordsMatch: Bool {
        !password.isEmpty && password == confirmPassword
    }

    private var passwordStrength: PasswordStrength {
        if password.isEmpty { return .none }
        if password.count < 6 { return .weak }
        let hasNumber = password.contains { $0.isNumber }
        let hasUpper = password.contains { $0.isUppercase }
        let hasSymbol = password.contains { "!@#$%^&*()_-+=[]{}|;:,.<>?".contains($0) }
        let score = (hasNumber ? 1 : 0) + (hasUpper ? 1 : 0) + (hasSymbol ? 1 : 0)
        if password.count >= 10 && score >= 2 { return .strong }
        if password.count >= 8 && score >= 1 { return .medium }
        return .weak
    }

    enum PasswordStrength {
        case none, weak, medium, strong
        var label: String {
            switch self {
            case .none: return ""
            case .weak: return "Weak"
            case .medium: return "Medium"
            case .strong: return "Strong"
            }
        }
        func color(_ theme: ThemeManager) -> Color {
            switch self {
            case .none, .weak: return theme.red
            case .medium: return theme.orange
            case .strong: return theme.green
            }
        }
        var fillRatio: CGFloat {
            switch self {
            case .none: return 0
            case .weak: return 0.33
            case .medium: return 0.66
            case .strong: return 1.0
            }
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                Spacer(minLength: 40)

                ZStack {
                    Circle()
                        .fill(theme.coral.opacity(0.15))
                        .frame(width: 120, height: 120)
                        .blur(radius: 25)

                    CentsauraSphere(size: 70)
                        .scaleEffect(animateIn ? 1.0 : 0.7)
                        .opacity(animateIn ? 1 : 0)
                }

                VStack(spacing: 8) {
                    Text("Create account.")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundColor(theme.textPrimary)

                    Text("Start your 30-day discipline journey.")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(theme.textSecondary)
                }
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 12)

                VStack(spacing: 12) {
                    PremiumAuthField(
                        icon: "person.fill",
                        placeholder: "Your name",
                        text: $name,
                        isFocused: focusedField == .name
                    )
                    .focused($focusedField, equals: .name)

                    PremiumAuthField(
                        icon: "envelope.fill",
                        placeholder: "Email address",
                        text: $email,
                        keyboardType: .emailAddress,
                        isFocused: focusedField == .email
                    )
                    .focused($focusedField, equals: .email)

                    ZStack(alignment: .trailing) {
                        PremiumAuthField(
                            icon: "lock.fill",
                            placeholder: "Password (min 6 characters)",
                            text: $password,
                            isSecure: !showPassword,
                            isFocused: focusedField == .password
                        )
                        .focused($focusedField, equals: .password)

                        Button {
                            SoundManager.shared.tap()
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 14))
                                .foregroundColor(theme.textSecondary)
                                .padding(.trailing, 18)
                        }
                    }

                    // Password Strength Meter
                    if !password.isEmpty {
                        HStack(spacing: 10) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(theme.divider)
                                        .frame(height: 4)
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(passwordStrength.color(theme))
                                        .frame(width: geo.size.width * passwordStrength.fillRatio, height: 4)
                                }
                            }
                            .frame(height: 4)

                            Text(passwordStrength.label)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(passwordStrength.color(theme))
                        }
                        .padding(.horizontal, 6)
                        .transition(.opacity)
                    }

                    PremiumAuthField(
                        icon: "lock.fill",
                        placeholder: "Confirm password",
                        text: $confirmPassword,
                        isSecure: !showPassword,
                        isFocused: focusedField == .confirm
                    )
                    .focused($focusedField, equals: .confirm)

                    if !confirmPassword.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: passwordsMatch ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(passwordsMatch ? theme.green : theme.red)
                            Text(passwordsMatch ? "Passwords match" : "Passwords don't match")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(passwordsMatch ? theme.green : theme.red)
                            Spacer()
                        }
                        .padding(.horizontal, 6)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 24)
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 16)
                .animation(.easeInOut(duration: 0.25), value: password)
                .animation(.easeInOut(duration: 0.25), value: confirmPassword)

                if let error = auth.authError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(theme.red)
                        Text(error)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(theme.red)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(theme.red.opacity(0.1))
                    .cornerRadius(10)
                    .padding(.horizontal, 24)
                    .transition(.scale.combined(with: .opacity))
                }

                PrimaryAuthButton(
                    title: "Create Account",
                    icon: "arrow.right",
                    isLoading: auth.isLoading,
                    isDisabled: name.isEmpty || email.isEmpty || !passwordsMatch
                ) {
                    SoundManager.shared.impact()
                    focusedField = nil
                    auth.signUp(name: name, email: email, password: password)
                }
                .padding(.horizontal, 24)
                .opacity(animateIn ? 1 : 0)
                .offset(y: animateIn ? 0 : 20)

                // Terms
                Text("By signing up, you agree to our Terms & Privacy Policy.")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(theme.textSecondary.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                HStack(spacing: 12) {
                    Rectangle().fill(theme.divider).frame(height: 1)
                    Text("OR")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(theme.textSecondary)
                        .kerning(2)
                    Rectangle().fill(theme.divider).frame(height: 1)
                }
                .padding(.horizontal, 24)

                Button {
                    SoundManager.shared.tap()
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                        showLogin = true
                        auth.authError = nil
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text("Already have an account?")
                            .foregroundColor(theme.textSecondary)
                        Text("Sign in")
                            .foregroundColor(theme.coral)
                    }
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                }

                Spacer(minLength: 40)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) {
                animateIn = true
            }
        }
    }
}

// MARK: - Verify Email View (2-Step Verification)
struct VerifyEmailView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var theme: ThemeManager
    @State private var codeInput = ""
    @State private var verifyError: String? = nil
    @State private var verified = false
    @State private var animateIn = false
    @State private var shake = false
    @State private var resendCooldown = 0
    @State private var resendTimer: Timer? = nil
    @FocusState private var codeFocused: Bool

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            AuthAnimatedBackground().environmentObject(theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    Spacer(minLength: 60)

                    if verified {
                        verifiedSuccessView
                    } else {
                        verifyContent
                    }

                    Spacer(minLength: 40)
                }
            }

            // Logout option (bottom)
            if !verified {
                VStack {
                    Spacer()
                    Button {
                        SoundManager.shared.tap()
                        auth.logOut()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 11))
                            Text("Use a different email")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(theme.textSecondary)
                    }
                    .padding(.bottom, 32)
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) {
                animateIn = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                codeFocused = true
            }
        }
        .onDisappear {
            resendTimer?.invalidate()
        }
        .onChange(of: auth.isEmailVerified) { _ in
            handleVerifyResult()
        }
        .onChange(of: auth.authError) { _ in
            handleVerifyResult()
        }
    }

    // MARK: - Verify Content
    private var verifyContent: some View {
        VStack(spacing: 28) {
            // Animated icon
            ZStack {
                Circle()
                    .fill(theme.coral.opacity(0.18))
                    .frame(width: 130, height: 130)
                    .blur(radius: 20)
                    .scaleEffect(animateIn ? 1 : 0.5)

                Circle()
                    .stroke(theme.coral.opacity(0.3), lineWidth: 1)
                    .frame(width: 110, height: 110)

                Circle()
                    .fill(theme.coral.opacity(0.12))
                    .frame(width: 90, height: 90)

                Image(systemName: "envelope.badge.shield.half.filled.fill")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(theme.coralGradient)
            }
            .opacity(animateIn ? 1 : 0)

            VStack(spacing: 10) {
                // Lock icon + step indicator
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 11))
                        .foregroundColor(theme.coral)
                    Text("STEP 2 OF 2")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundColor(theme.coral)
                        .kerning(2.5)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(theme.coral.opacity(0.12))
                .cornerRadius(8)

                Text("Verify it's you.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(theme.textPrimary)

                Text("We sent a 6-digit code to")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(theme.textSecondary)

                Text(auth.currentUser?.email ?? "")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(theme.coral)

                Text("(Check Xcode console for code in dev mode)")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundColor(theme.textSecondary.opacity(0.5))
            }
            .opacity(animateIn ? 1 : 0)
            .offset(y: animateIn ? 0 : 12)

            // 6-Digit Code Boxes
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    ForEach(0..<6, id: \.self) { index in
                        CodeBox(
                            digit: digitAt(index),
                            isActive: index == codeInput.count,
                            isFilled: index < codeInput.count,
                            hasError: verifyError != nil
                        )
                        .environmentObject(theme)
                    }
                }
                .offset(x: shake ? -6 : 0)
                .animation(.spring(response: 0.1, dampingFraction: 0.3).repeatCount(3, autoreverses: true), value: shake)
                .onTapGesture {
                    codeFocused = true
                }

                // Hidden text field that captures the input
                TextField("", text: $codeInput)
                    .keyboardType(.numberPad)
                    .focused($codeFocused)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .onChange(of: codeInput) { newValue in
                        let filtered = String(newValue.prefix(6).filter { $0.isNumber })
                        if filtered != newValue { codeInput = filtered }
                        if newValue.count > codeInput.count {
                            // selection sound on each digit
                        } else if newValue.count != codeInput.count {
                            SoundManager.shared.tap()
                        }
                        verifyError = nil
                        if filtered.count == 6 {
                            // Auto-submit when 6 digits entered
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                attemptVerify()
                            }
                        }
                    }

                if let error = verifyError {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 11))
                        Text(error)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(theme.red)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .opacity(animateIn ? 1 : 0)
            .offset(y: animateIn ? 0 : 16)

            // Verify Button
            PrimaryAuthButton(
                title: codeInput.count == 6 ? "Verify & Continue" : "Enter 6-digit code",
                icon: "checkmark.circle.fill",
                isLoading: false,
                isDisabled: codeInput.count < 6
            ) {
                attemptVerify()
            }
            .padding(.horizontal, 24)
            .opacity(animateIn ? 1 : 0)
            .offset(y: animateIn ? 0 : 20)

            // Resend
            VStack(spacing: 6) {
                Text("Didn't get a code?")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(theme.textSecondary)

                Button {
                    guard resendCooldown == 0 else { return }
                    SoundManager.shared.tap()
                    auth.sendVerificationEmail()
                    startResendCooldown()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                        Text(resendCooldown > 0 ? "Resend in \(resendCooldown)s" : "Resend code")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(resendCooldown > 0 ? theme.textSecondary : theme.coral)
                }
                .disabled(resendCooldown > 0)
            }
            .opacity(animateIn ? 1 : 0)
        }
    }

    // MARK: - Verified Success View
    private var verifiedSuccessView: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .fill(theme.green.opacity(0.18))
                    .frame(width: 160, height: 160)
                    .blur(radius: 30)

                Circle()
                    .fill(theme.green.opacity(0.12))
                    .frame(width: 130, height: 130)

                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(theme.green)
                    .scaleEffect(verified ? 1.0 : 0.3)
            }

            VStack(spacing: 10) {
                Text("Verified!")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundColor(theme.textPrimary)

                Text("You're all set. Let's build some discipline.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - Helpers
    private func digitAt(_ index: Int) -> String {
        guard index < codeInput.count else { return "" }
        let i = codeInput.index(codeInput.startIndex, offsetBy: index)
        return String(codeInput[i])
    }

    private func attemptVerify() {
        guard codeInput.count == 6 else { return }
        SoundManager.shared.impact()
        verifyError = nil
        // Kick off async verify; result is observed via .onChange below
        _ = auth.verifyEmail(code: codeInput)
    }

    private func handleVerifyResult() {
        if auth.isEmailVerified {
            SoundManager.shared.successChime()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                verified = true
            }
        } else if let err = auth.authError, !err.isEmpty {
            SoundManager.shared.error()
            verifyError = err
            withAnimation { shake.toggle() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                codeInput = ""
            }
        }
    }

    private func startResendCooldown() {
        resendCooldown = 30
        resendTimer?.invalidate()
        resendTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            if resendCooldown > 0 {
                resendCooldown -= 1
            } else {
                timer.invalidate()
            }
        }
    }
}

// MARK: - Code Box (Single Digit)
struct CodeBox: View {
    let digit: String
    let isActive: Bool
    let isFilled: Bool
    let hasError: Bool

    @EnvironmentObject var theme: ThemeManager
    @State private var pulse = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(boxFill)
                .frame(width: 48, height: 60)

            RoundedRectangle(cornerRadius: 14)
                .stroke(borderColor, lineWidth: isActive ? 2 : 1.5)
                .frame(width: 48, height: 60)

            if !digit.isEmpty {
                Text(digit)
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(theme.coral)
                    .transition(.scale.combined(with: .opacity))
            } else if isActive {
                // Blinking cursor
                Rectangle()
                    .fill(theme.coral)
                    .frame(width: 2, height: 24)
                    .opacity(pulse ? 1 : 0)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                            pulse = true
                        }
                    }
            }
        }
        .shadow(color: isActive ? theme.coral.opacity(0.3) : .clear, radius: 12)
    }

    private var boxFill: Color {
        if hasError { return theme.red.opacity(0.08) }
        if isFilled { return theme.coral.opacity(0.1) }
        if isActive { return theme.coral.opacity(0.05) }
        return theme.cardBg
    }

    private var borderColor: Color {
        if hasError { return theme.red.opacity(0.6) }
        if isActive { return theme.coral }
        if isFilled { return theme.coral.opacity(0.4) }
        return theme.divider
    }
}

// MARK: - Premium Auth Field
struct PremiumAuthField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default
    var isSecure: Bool = false
    var isFocused: Bool = false

    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(isFocused ? theme.coral : theme.textSecondary)
                .frame(width: 22)
                .animation(.easeInOut(duration: 0.2), value: isFocused)

            if isSecure {
                SecureField("", text: $text, prompt: Text(placeholder).foregroundColor(theme.textSecondary.opacity(0.5)))
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                    .keyboardType(keyboardType)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(theme.textSecondary.opacity(0.5)))
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                    .keyboardType(keyboardType)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(theme.cardBg)
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isFocused ? theme.coral : theme.divider, lineWidth: isFocused ? 1.5 : 1)
        )
        .shadow(color: isFocused ? theme.coral.opacity(0.15) : .clear, radius: 12)
        .animation(.easeInOut(duration: 0.2), value: isFocused)
    }
}

// MARK: - Primary Auth Button
struct PrimaryAuthButton: View {
    let title: String
    let icon: String
    let isLoading: Bool
    let isDisabled: Bool
    let action: () -> Void

    @EnvironmentObject var theme: ThemeManager
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(theme.textInverted)
                        .scaleEffect(0.9)
                }
                Text(title)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                if !isLoading && !isDisabled {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(
                ZStack {
                    if isDisabled {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(theme.divider)
                    } else {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(theme.coralGradient)
                    }
                }
            )
            .foregroundColor(isDisabled ? theme.textSecondary : theme.textInverted)
            .cornerRadius(18)
            .shadow(color: isDisabled ? .clear : theme.coral.opacity(0.45), radius: 24, x: 0, y: 12)
            .scaleEffect(pressed ? 0.97 : 1.0)
        }
        .disabled(isDisabled || isLoading)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressed && !isDisabled {
                        withAnimation(.easeOut(duration: 0.1)) { pressed = true }
                    }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) { pressed = false }
                }
        )
    }
}

// MARK: - Legacy AuthTextField (kept for backwards compatibility)
struct AuthTextField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default
    var isSecure: Bool = false

    var body: some View {
        PremiumAuthField(
            icon: icon,
            placeholder: placeholder,
            text: $text,
            keyboardType: keyboardType,
            isSecure: isSecure
        )
    }
}
