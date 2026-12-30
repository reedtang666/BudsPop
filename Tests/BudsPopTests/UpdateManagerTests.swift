import XCTest
@testable import BudsPop

final class UpdateManagerTests: XCTestCase {
    func testAppVersionComparison() {
        let v101 = AppVersion(parsing: "v1.0.1")!
        let v102 = AppVersion(parsing: "1.0.2")!
        let v1100 = AppVersion(parsing: "v1.10.0")!
        let v120 = AppVersion(parsing: "v1.2.0")!
        let v102Beta = AppVersion(parsing: "v1.0.2-beta.1")!

        XCTAssertLessThan(v101, v102)
        XCTAssertLessThan(v120, v1100)
        XCTAssertLessThan(v102Beta, v102)
        XCTAssertEqual(AppVersion(parsing: "v1.0.2"), AppVersion(parsing: "1.0.2"))
        XCTAssertNil(AppVersion(parsing: ""))
    }

    func testParseGitHubReleaseSelectsVersionedDMGAndSHA256() throws {
        let json = """
        {
          "tag_name": "v1.0.2",
          "name": "BudsPop v1.0.2",
          "body": "## Version 1.0.2\\n### English\\n- Added updater\\n### 中文\\n- 新增自动检查更新与关于窗口",
          "html_url": "https://github.com/reedtang666/BudsPop/releases/tag/v1.0.2",
          "assets": [
            {
              "name": "BudsPop-macOS.dmg",
              "browser_download_url": "https://github.com/reedtang666/BudsPop/releases/download/v1.0.2/BudsPop-macOS.dmg",
              "size": 1572864
            },
            {
              "name": "BudsPop-1.0.2-macOS.dmg",
              "browser_download_url": "https://github.com/reedtang666/BudsPop/releases/download/v1.0.2/BudsPop-1.0.2-macOS.dmg",
              "size": 1572864
            },
            {
              "name": "SHA256SUMS.txt",
              "browser_download_url": "https://github.com/reedtang666/BudsPop/releases/download/v1.0.2/SHA256SUMS.txt",
              "size": 174
            }
          ]
        }
        """.data(using: .utf8)!

        let info = try ReleaseParser.parseGitHubRelease(data: json)
        XCTAssertEqual(info.version, AppVersion(parsing: "1.0.2"))
        XCTAssertEqual(info.dmgName, "BudsPop-1.0.2-macOS.dmg")
        XCTAssertEqual(info.dmgURL?.lastPathComponent, "BudsPop-1.0.2-macOS.dmg")
        XCTAssertEqual(info.sha256SumsURL?.lastPathComponent, "SHA256SUMS.txt")
        XCTAssertEqual(ReleaseParser.localizedNotes(from: info.notes), "- 新增自动检查更新与关于窗口")
    }

    func testExpectedSHA256Extraction() {
        let sums = """
        40310772d0c68bd341c68bd341c68bd341c68bd341c68bd341c68bd341c68bd3  BudsPop-1.0.2-macOS.dmg
        aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa  BudsPop-macOS.dmg
        """
        XCTAssertEqual(
            ReleaseParser.expectedSHA256(in: sums, fileName: "BudsPop-1.0.2-macOS.dmg"),
            "40310772d0c68bd341c68bd341c68bd341c68bd341c68bd341c68bd341c68bd3"
        )
        XCTAssertEqual(
            ReleaseParser.expectedSHA256(in: sums, fileName: "BudsPop-macOS.dmg"),
            "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        )
        XCTAssertNil(ReleaseParser.expectedSHA256(in: sums, fileName: "other.dmg"))
    }
}
