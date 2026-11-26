import Foundation

/// Heuristics for "Skip passwords": decides whether copied text looks like a password,
/// API key, token or private key, so it is never written to the history.
///
/// Password managers that follow the nspasteboard.org conventions mark their copies as
/// concealed/transient; those are skipped by `ClipboardMonitor` before this runs.
enum SecretDetector {
    private enum CharKind: Hashable { case lower, upper, digit, symbol }

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        // All patterns are compile-time constants, so a failure here is a programming error.
        // swiftlint:disable:next force_try
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    /// Well-known API key / token formats (single token, no whitespace).
    private static let knownTokenPatterns: [NSRegularExpression] = [
        #"^sk-[A-Za-z0-9_\-]{20,}$"#,                                  // OpenAI / Anthropic style
        #"^(sk|pk|rk)_(live|test)_[A-Za-z0-9]{16,}$"#,                 // Stripe
        #"^gh[pousr]_[A-Za-z0-9]{30,}$"#,                              // GitHub
        #"^github_pat_[A-Za-z0-9_]{40,}$"#,                            // GitHub fine-grained
        #"^glpat-[A-Za-z0-9_\-]{20,}$"#,                               // GitLab
        #"^xox[abprs]-[A-Za-z0-9\-]{10,}$"#,                           // Slack
        #"^(AKIA|ASIA)[0-9A-Z]{16}$"#,                                 // AWS access key id
        #"^AIza[0-9A-Za-z_\-]{35}$"#,                                  // Google API key
        #"^ya29\.[0-9A-Za-z_\-]{20,}$"#,                               // Google OAuth token
        #"^eyJ[A-Za-z0-9_\-]{10,}\.eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}$"#, // JWT
        #"^npm_[A-Za-z0-9]{36}$"#,                                     // npm
        #"^SG\.[A-Za-z0-9_\-]{16,}\.[A-Za-z0-9_\-]{16,}$"#,           // SendGrid
        #"^hf_[A-Za-z0-9]{30,}$"#,                                     // Hugging Face
        #"^shp(at|ss|ca|pa)_[a-fA-F0-9]{32}$"#,                        // Shopify
        #"^[0-9]{8,10}:AA[0-9A-Za-z_\-]{30,}$"#,                       // Telegram bot
    ].map { SecretDetector.regex($0) }

    /// "password: xyz", "API_KEY=xyz", "Authorization: Bearer xyz" (may contain whitespace).
    private static let inlineCredentialPatterns: [NSRegularExpression] = [
        regex(#"\b(password|passwd|pwd|passcode|secret|api[_-]?key|access[_-]?token|auth[_-]?token|client[_-]?secret|private[_-]?key)\b["']?\s*[:=]\s*["']?[^\s"']{6,}"#, [.caseInsensitive]),
        regex(#"^(authorization:\s*)?bearer\s+[A-Za-z0-9\-._~+/]{20,}=*$"#, [.caseInsensitive]),
    ]

    /// scheme://user:password@host
    private static let credentialURL = regex(#"^[A-Za-z][A-Za-z0-9+.\-]*://[^/\s:@]+:[^/\s@]+@"#)

    private static let email = regex(#"^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$"#)
    private static let uuid = regex(#"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"#)
    private static let domain = regex(#"^([A-Za-z0-9\-]+\.)+[A-Za-z]{2,}(/.*)?$"#)
    private static let numberish = regex(#"^[+\-\d\s().,:/#%$€£]+$"#)
    private static let lettersWithSeparators = regex(#"^[A-Za-z]+([_\-.][A-Za-z]+)*\d{0,4}$"#)
    private static let fileName = regex(#"^[A-Za-z0-9_\-. ]+\.[A-Za-z][A-Za-z0-9]{0,4}$"#)
    private static let strongSymbol = regex(#"[^A-Za-z0-9.,\-_:/]"#)
    private static let wordLike = regex(#"[A-Z][a-z]{2,}|[a-z]{4,}"#)
    private static let letterRun4 = regex(#"[A-Za-z]{4,}"#)
    private static let letterRun5 = regex(#"[A-Za-z]{5,}"#)
    private static let digitRun = regex(#"\d+"#)
    private static let tokenCharset = regex(#"^[A-Za-z0-9_\-+/=.]+$"#)

    static func looksLikeSecret(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }

        if text.contains("-----BEGIN"), text.contains("PRIVATE KEY-----") { return true }

        let count = text.count
        guard count <= 4096 else { return false }

        if matches(credentialURL, text) { return true }
        if inlineCredentialPatterns.contains(where: { matches($0, text) }) { return true }

        // Everything below only applies to a single "word".
        if text.rangeOfCharacter(from: .whitespacesAndNewlines) != nil { return false }
        if knownTokenPatterns.contains(where: { matches($0, text) }) { return true }

        guard count >= 8, count <= 128 else { return false }
        if text.contains("://") || text.hasPrefix("www.") { return false }
        if matches(email, text) || matches(uuid, text) || matches(numberish, text) || matches(domain, text) {
            return false
        }
        if let first = text.first, "/~.$#@".contains(first) { return false }

        let kinds = text.map { kind(of: $0) }
        let kindSet = Set(kinds)
        var transitions = 0
        for index in 1..<kinds.count where kinds[index] != kinds[index - 1] {
            transitions += 1
        }
        let ratio = Double(transitions) / Double(count - 1)
        let digitRuns = digitRun.numberOfMatches(in: text, options: [], range: fullRange(text))

        if matches(lettersWithSeparators, text) { return false }

        let hasStrongSymbol = matches(strongSymbol, text)
        if !hasStrongSymbol && matches(fileName, text) { return false }

        let wordiness = Double(totalMatchLength(wordLike, text)) / Double(count)
        let digits = text.filter { $0.isNumber }.count
        let lowerUpperDigit: Set<CharKind> = [.lower, .upper, .digit]

        // Upper + lower + digit + symbol, e.g. "Tr0ub4dor&3", "Summer2024!"
        if count <= 64 && kindSet.count == 4 {
            if hasStrongSymbol { return true }
            if ratio >= 0.5 && !matches(letterRun4, text) && digits >= 2 { return true }
        }
        // Three kinds including a "real" symbol, e.g. "abc123!!x"
        if count <= 64 && kindSet.count == 3 && kindSet.contains(.symbol) && hasStrongSymbol
            && ratio >= 0.3 && !matches(letterRun5, text) {
            return true
        }
        // Random-looking mixed case + digits, e.g. "q8Hn3LkPz2Wm"
        if count <= 64 && lowerUpperDigit.isSubset(of: kindSet) && ratio >= 0.45 && digitRuns >= 2 && wordiness < 0.5 {
            return true
        }
        // Long high-entropy tokens, e.g. base64 secrets
        if count >= 20 && matches(tokenCharset, text) && lowerUpperDigit.isSubset(of: kindSet)
            && shannonEntropy(text) >= 3.7 && wordiness < 0.5 && digitRuns >= (count >= 32 ? 1 : 2) {
            return true
        }
        return false
    }

    // MARK: - Helpers

    private static func kind(of character: Character) -> CharKind {
        if character.isLetter {
            return character.isUppercase ? .upper : .lower
        }
        if character.isNumber { return .digit }
        return .symbol
    }

    private static func fullRange(_ text: String) -> NSRange {
        NSRange(text.startIndex..<text.endIndex, in: text)
    }

    private static func matches(_ expression: NSRegularExpression, _ text: String) -> Bool {
        expression.firstMatch(in: text, options: [], range: fullRange(text)) != nil
    }

    private static func totalMatchLength(_ expression: NSRegularExpression, _ text: String) -> Int {
        expression.matches(in: text, options: [], range: fullRange(text)).reduce(0) { $0 + $1.range.length }
    }

    private static func shannonEntropy(_ text: String) -> Double {
        var frequencies: [Character: Int] = [:]
        for character in text { frequencies[character, default: 0] += 1 }
        let total = Double(text.count)
        return frequencies.values.reduce(0.0) { partial, value in
            let probability = Double(value) / total
            return partial - probability * log2(probability)
        }
    }
}
