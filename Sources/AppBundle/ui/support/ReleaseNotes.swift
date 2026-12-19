import Foundation

/// Formats the release notes returned by the Walnut update check for the in-app update dialog.
public enum ReleaseNotes {
    /// Returns the changelog shown for an available update.
    ///
    /// When the check covers several newer versions, each version's note is shown under its
    /// title. Otherwise the newest release's note is used directly.
    public static func changelog(for response: WalnutClient.ReleaseCheckResponse) -> String? {
        let releases = (response.releases ?? []).compactMap { release -> (String, String)? in
            guard let note = release.displayNote?.nilIfBlank else { return nil }
            let body = plainText(from: note)
            guard !body.isEmpty else { return nil }
            return (releaseHeading(release), body)
        }
        if releases.count > 1 {
            let text = releases.map { heading, body in
                heading.isEmpty ? body : "\(heading)\n\(body)"
            }.joined(separator: "\n\n")
            if !text.isEmpty { return text }
        }
        if let note = response.releaseNote?.nilIfBlank ?? releases.first?.1 {
            let text = plainText(from: note)
            if !text.isEmpty { return text }
        }
        return releases.first?.1
    }

    static func releaseHeading(_ release: WalnutClient.ReleaseVersion) -> String {
        let title = release.title?.nilIfBlank
        let version = release.version?.nilIfBlank
        if let title {
            if let version, !title.localizedCaseInsensitiveContains(version) {
                return "\(title) (\(version))"
            }
            return title
        }
        return version.map { "v\($0)" } ?? ""
    }

    /// Converts the small Markdown subset used by GitHub release notes to readable plain text.
    public static func plainText(from note: String) -> String {
        var lines: [String] = []
        var inCodeFence = false
        for rawLine in note.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                inCodeFence.toggle()
                continue
            }
            if inCodeFence {
                lines.append(line)
                continue
            }
            if let heading = headingText(line) {
                lines.append(heading)
                continue
            }
            var text = line
            if let bullet = bulletText(text) {
                text = bullet
            }
            lines.append(inlineText(text))
        }
        var result = lines.joined(separator: "\n")
        // Collapse runs of blank lines left by removed headings/markers.
        while result.contains("\n\n\n") {
            result = result.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func headingText(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("#") else { return nil }
        var count = 0
        for character in trimmed {
            if character == "#" { count += 1 } else { break }
        }
        guard (1 ... 6).contains(count) else { return nil }
        let rest = trimmed.dropFirst(count)
        guard rest.first == " " || rest.first == "\t" else { return nil }
        let title = rest.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        return title.trimmingCharacters(in: .whitespaces).nilIfBlank
    }

    private static func bulletText(_ line: String) -> String? {
        let leading = line.prefix { $0 == " " || $0 == "\t" }
        let rest = line.dropFirst(leading.count)
        for marker in ["- ", "* ", "+ "] where rest.hasPrefix(marker) {
            return String(leading) + "• " + rest.dropFirst(marker.count)
        }
        return nil
    }

    private static func inlineText(_ text: String) -> String {
        var result = text
        // [label](https://...) -> label (url), unless the label is already the URL.
        result = result.replacingOccurrences(
            of: #"\[([^\]]+)\]\((https?://[^)]+)\)"#,
            with: "$1 ($2)",
            options: .regularExpression,
        )
        // Bold and italic markers.
        result = result.replacingOccurrences(of: "**", with: "")
        result = result.replacingOccurrences(of: "__", with: "")
        // Inline code backticks.
        result = result.replacingOccurrences(of: "`", with: "")
        return result
    }
}
