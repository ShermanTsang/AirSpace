@testable import AppBundle
import Foundation
import Testing

@Suite
struct WalnutClientTest {
    @Test func decodesReleaseCheckPayloadFromGateway() throws {
        let json = """
            {"available":true,"release_id":"r1","title":"AirSpace 1.2.0","version":"1.2.0","version_code":1002000,\
            "release_channel":"stable","release_note":"Notes","force_update":true,"published_at":1795194207,\
            "artifacts":[{"platform":"macos","arch":"universal","package_type":"app","filename":"AirSpace.zip",\
            "github_url":"https://example.com/AirSpace.zip"}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.isAvailable)
        #expect(response.version == "1.2.0")
        #expect(response.versionCode == 1_002_000)
        #expect(response.releaseChannel == "stable")
        #expect(response.forceUpdate == true)
        #expect(response.artifacts?.first?.packageType == "app")
        #expect(response.downloadURL?.absoluteString == "https://example.com/AirSpace.zip")
    }

    @Test func prefersReleaseArtifactForHostArchitecture() throws {
        let json = """
            {"available":true,"artifacts":[\
            {"platform":"windows","arch":"x86_64","package_type":"zip","filename":"AirSpace-win.zip",\
            "github_url":"https://example.com/AirSpace-win.zip"},\
            {"platform":"macos","arch":"x86_64","package_type":"zip","filename":"AirSpace-x86_64.zip",\
            "github_url":"https://example.com/AirSpace-x86_64.zip"},\
            {"platform":"macos","arch":"arm64","package_type":"zip","filename":"AirSpace-arm64.zip",\
            "github_url":"https://example.com/AirSpace-arm64.zip"},\
            {"platform":"macos","arch":"universal","package_type":"zip","filename":"AirSpace-universal.zip",\
            "github_url":"https://example.com/AirSpace-universal.zip"}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        let expected = WalnutClient.hostArchitectureAliases.contains("arm64")
            ? "AirSpace-arm64.zip"
            : "AirSpace-x86_64.zip"
        #expect(response.downloadURL?.lastPathComponent == expected)
    }

    @Test func fallsBackToUniversalArtifactWhenNoArchitectureMatches() throws {
        let json = """
            {"available":true,"artifacts":[\
            {"platform":"windows","arch":"x86_64","filename":"AirSpace-win.zip",\
            "github_url":"https://example.com/AirSpace-win.zip"},\
            {"platform":"macos","arch":"sparc","filename":"AirSpace-sparc.zip",\
            "github_url":"https://example.com/AirSpace-sparc.zip"},\
            {"platform":"macos","arch":"universal","filename":"AirSpace-universal.zip",\
            "github_url":"https://example.com/AirSpace-universal.zip"}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.downloadURL?.lastPathComponent == "AirSpace-universal.zip")
    }

    @Test func prefersHighestPriorityHTTPSDownloadSource() throws {
        let json = """
            {"available":true,"artifacts":[{"platform":"macos","arch":"","github_url":"","sources":[
                {"provider":"store","url":"https://example.com/store","priority":20},
                {"provider":"direct","url":"https://example.com/AirSpace.zip","priority":10},
                {"provider":"direct","url":"file:///tmp/AirSpace.zip","priority":1}
            ]}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.downloadURL?.lastPathComponent == "AirSpace.zip")
    }

    @Test func offersGitHubDirectDownloadWhenProxyIsPreferred() throws {
        let json = """
            {"available":true,"artifacts":[{"platform":"macos","arch":"universal","sources":[
                {"provider":"github","url":"https://github.com/owner/repo/releases/download/v1.2.3/AirSpace.zip","priority":100},
                {"provider":"gh-proxy","url":"https://proxy.example/https://github.com/owner/repo/releases/download/v1.2.3/AirSpace.zip","priority":50}
            ]}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.acceleratedDownloadURL(proxyBase: nil)?.host == "proxy.example")
        #expect(response.directGitHubURL?.host == "github.com")
    }

    @Test func walnutMirrorTakesPriorityOverConfiguredGitHubProxy() throws {
        let json = """
            {"available":true,"artifacts":[{"platform":"macos","arch":"universal","sources":[
                {"provider":"r2","url":"https://cdn.example/AirSpace.zip","priority":10},
                {"provider":"github","url":"https://github.com/ShermanTsang/AirSpace/releases/download/v1.2.3/AirSpace-v1.2.3.zip","priority":100}
            ]}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.acceleratedDownloadURL(proxyBase: "https://proxy.example")?.host == "cdn.example")
        #expect(response.directGitHubURL?.host == "github.com")
    }

    @Test func configuredProxyOnlyWrapsOfficialAirSpaceReleaseDownloads() throws {
        let json = """
            {"available":true,"artifacts":[{"platform":"macos","arch":"universal",
             "github_url":"https://github.com/ShermanTsang/AirSpace/releases/download/v1.2.3/AirSpace-v1.2.3.zip"}]}
            """
        let decoder = WalnutClient.makeDecoder()
        let response = try decoder.decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))
        let proxyBase = "https://proxy.example/"
        #expect(response.acceleratedDownloadURL(proxyBase: proxyBase)?.absoluteString
            == "https://proxy.example/https://github.com/ShermanTsang/AirSpace/releases/download/v1.2.3/AirSpace-v1.2.3.zip")
        #expect(response.acceleratedDownloadURL(proxyBase: "http://proxy.example") == response.directGitHubURL)

        let otherRepo = json.replacingOccurrences(of: "/AirSpace/releases/", with: "/Other/releases/")
        let unrelated = try decoder.decode(WalnutClient.ReleaseCheckResponse.self, from: Data(otherRepo.utf8))
        #expect(unrelated.acceleratedDownloadURL(proxyBase: proxyBase) == unrelated.directGitHubURL)
    }

    @Test func ignoresIncompatibleArtifacts() throws {
        let json = """
            {"available":true,"artifacts":[
                {"platform":"windows","arch":"universal","github_url":"https://example.com/windows.zip"},
                {"platform":"macos","arch":"sparc","github_url":"https://example.com/sparc.zip"}
            ]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ReleaseCheckResponse.self, from: Data(json.utf8))

        #expect(response.downloadURL == nil)
    }

    @Test func decodesContactChannelFromGateway() throws {
        let json = """
            {"list":[{"id":"1","code":"github-issues","scene":"customer_service","scene_name":"Customer Support",\
            "channel_type":"url","channel_type_name":"Website","name":"GitHub Issues",\
            "link_url":"https://github.com/ShermanTsang/AirSpace/issues","image_url":"","expire_at":0,\
            "updated_at":1795194207,"actions":["open","copy_link"]}]}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.ContactsResponse.self, from: Data(json.utf8))
        let channel = try #require(response.items.first)

        #expect(channel.channelType == "url")
        #expect(channel.sceneName == "Customer Support")
        #expect(channel.linkUrl == "https://github.com/ShermanTsang/AirSpace/issues")
        #expect(channel.effectiveActions == ["open", "copy_link"])
        #expect(channel.openURL?.absoluteString == "https://github.com/ShermanTsang/AirSpace/issues")
    }

    @Test func decodesDocListFromGateway() throws {
        let json = """
            {"list":[{"id":"bf9ee11f-5df6-4a0d-b09b-eaff2716d677","slug":"getting-started",\
            "type_id":"196f23cc-86b6-4a30-ad8b-0d5b0b9862cc","name":"Getting Started","description":"Docs",\
            "cover_image":"","created_at":1795194214,"updated_at":1795194214,"parent_id":"","order":0}],"total":1}
            """
        let response = try WalnutClient.makeDecoder()
            .decode(WalnutClient.DocsResponse.self, from: Data(json.utf8))
        let doc = try #require(response.items.first)

        #expect(doc.slug == "getting-started")
        #expect(doc.typeId == "196f23cc-86b6-4a30-ad8b-0d5b0b9862cc")
        #expect(doc.parentId?.isEmpty == true)
        #expect(doc.order == 0)
    }

    @Test func decodesCamelCaseErrorPayload() throws {
        let json = """
            {"message":"Not found","code":"app_not_found","errorType":"client","detail":"detail",\
            "sourceService":"portal","sourceComponent":"gateway"}
            """
        let payload = try WalnutClient.makeDecoder()
            .decode(WalnutErrorPayload.self, from: Data(json.utf8))

        #expect(payload.message == "Not found")
        #expect(payload.errorType == "client")
        #expect(payload.sourceService == "portal")
    }

    @Test func versionCodeMatchesManifestConvention() {
        #expect(WalnutVersion.code(from: "1.2.3") == 1_002_003)
        #expect(WalnutVersion.code(from: "1.2") == 1_002_000)
        #expect(WalnutVersion.code(from: "0.0.0-SNAPSHOT") == 0)
        #expect(WalnutVersion.code(from: "2.1000.1000") == 2_999_999)
    }
}
