# Review instructions

Failure in district-ios means a signed-in user sees or changes another workspace's calls, contacts or messages, a token is stored outside the Keychain or reaches a log or a host other than the District AI service, or the app crashes on launch for a store build. That's always Important. These are examples, not the whole list.

- A claim about behavior needs a file and a line as evidence.
- If a bug is part of a pattern, say so, so every case gets fixed.
- When auth (`App/Sources/AppAuthSeam.swift`), session refresh or the Keychain wrapper (`App/Sources/KeychainTokenStore.swift`) changes, check the refresh path and that a 401 never logs the user out of a valid session.
- Read SECURITY.md and SECURITY-MODEL.md before judging anything security-shaped; they state what this repo protects.
- Skip generated code (`*.lproj/*.strings` and `*/Sources/L10n/Generated/*.swift`, built from `l10n/`), and findings that only repeat what a CI check already reports.
- Style and naming are a Nit. Report five of those at most.
