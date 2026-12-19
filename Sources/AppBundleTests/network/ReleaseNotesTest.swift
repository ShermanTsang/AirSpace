@testable import AppBundle
import Foundation
import Testing

@Suite
struct ReleaseNotesTest {
    @Test func formatsMarkdownNotesForTheUpdateDialog() {
        let note = """
            ## What's new

            - **Tiling** stays responsive across displays
            - Fixed [issue #12](https://github.com/ShermanTsang/AirSpace/issues/12)
            - Use `--create-on` to choose the display

            Details: https://github.com/ShermanTsang/AirSpace
            """
        let text = ReleaseNotes.plainText(from: note)

        #expect(!text.contains("**"))
        #expect(!text.contains("##"))
        #expect(text.contains("What's new"))
        #expect(text.contains("• Tiling stays responsive across displays"))
        #expect(text.contains("• Fixed issue #12 (https://github.com/ShermanTsang/AirSpace/issues/12)"))
        #expect(text.contains("• Use --create-on to choose the display"))
        #expect(text.contains("Details: https://github.com/ShermanTsang/AirSpace"))
    }

    @Test func decodesReleaseVersionsAndShowsEachVersionNote() throws {
        let json = """
            {"available":true,"version":"0.3.0","version_code":3000,"release_note":"Top note","releases":[\
            {"title":"AirSpace 0.3.0","version":"0.3.0",\
             "release_note":"## New\\n- Added the window navigator",\
             "sections":[{"github_title":"New","content":"- Added the window navigator"}]},\
            {"title":"AirSpace 0.2.0","version":"0.2.0",\
             "sections":[{"github_title":"Fixes","content":"- Fixed display reconnect"}]}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.releases?.count == 2)
        let note = try #require(ReleaseNotes.changelog(for: response))
        #expect(note.contains("AirSpace 0.3.0"))
        #expect(note.contains("New\n• Added the window navigator"))
        #expect(note.contains("AirSpace 0.2.0"))
        #expect(note.contains("Fixes\n• Fixed display reconnect"))
    }

    @Test func singleReleaseUsesTheTopLevelNoteWithoutDuplicatingTheTitle() throws {
        let json = """
            {"available":true,"version":"0.2.0","release_note":"**Full Changelog**: https://example.com",\
            "releases":[{"title":"AirSpace 0.2.0","version":"0.2.0","release_note":"**Full Changelog**: https://example.com"}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(ReleaseNotes.changelog(for: response) == "Full Changelog: https://example.com")
    }
}
