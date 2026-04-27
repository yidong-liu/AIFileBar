import XCTest
@testable import AIFileBarApp

final class FileTreeNodeTests: XCTestCase {
    func testBuildCreatesStableHierarchy() throws {
        let attributes: [FileAttributeKey: Any] = [
            .modificationDate: Date(timeIntervalSince1970: 1_700_000_000),
            .size: Int64(512)
        ]

        let fileA = FileRecord(
            url: URL(fileURLWithPath: "/Users/liuyidong/workspace/demo/alpha.txt"),
            sourceName: "OpenCode",
            attributes: attributes,
            lastReferencedAt: Date(timeIntervalSince1970: 1_700_000_100),
            isModified: true
        )
        let fileB = FileRecord(
            url: URL(fileURLWithPath: "/Users/liuyidong/workspace/demo/sub/beta.md"),
            sourceName: "OpenCode",
            attributes: attributes,
            lastReferencedAt: Date(timeIntervalSince1970: 1_700_000_200),
            isModified: true
        )
        let fileC = FileRecord(
            url: URL(fileURLWithPath: "/Users/liuyidong/workspace/demo/sub/deep/gamma.png"),
            sourceName: "Codex",
            attributes: attributes,
            lastReferencedAt: Date(timeIntervalSince1970: 1_700_000_300),
            isModified: false
        )

        let tree = FileTreeNode.build(from: [fileC, fileA, fileB])

        XCTAssertEqual(tree.count, 2)
        XCTAssertEqual(tree[0].name, "sub")
        XCTAssertTrue(tree[0].isFolder)
        XCTAssertEqual(tree[0].children.count, 2)
        XCTAssertEqual(tree[0].children[0].name, "deep")
        XCTAssertTrue(tree[0].children[0].isFolder)
        XCTAssertEqual(tree[0].children[0].children.count, 1)
        XCTAssertEqual(tree[0].children[0].children[0].name, "gamma.png")
        XCTAssertNotNil(tree[0].children[0].children[0].file)
        XCTAssertEqual(tree[0].children[0].children[0].relativePath, "sub/deep/gamma.png")
        XCTAssertEqual(tree[0].children[1].name, "beta.md")
        XCTAssertNotNil(tree[0].children[1].file)
        XCTAssertEqual(tree[0].children[1].relativePath, "sub/beta.md")

        XCTAssertEqual(tree[1].name, "alpha.txt")
        XCTAssertNotNil(tree[1].file)
        XCTAssertEqual(tree[1].relativePath, "alpha.txt")
    }

    func testBuildUsesFullPathWhenNoCommonPrefix() throws {
        let attributes: [FileAttributeKey: Any] = [
            .modificationDate: Date(timeIntervalSince1970: 1_700_000_000),
            .size: Int64(128)
        ]

        let fileA = FileRecord(
            url: URL(fileURLWithPath: "/Users/liuyidong/Documents/report.txt"),
            sourceName: "OpenCode",
            attributes: attributes
        )
        let fileB = FileRecord(
            url: URL(fileURLWithPath: "/opt/data/run/log.json"),
            sourceName: "OpenCode",
            attributes: attributes
        )

        let tree = FileTreeNode.build(from: [fileA, fileB])

        XCTAssertEqual(tree.count, 2)
        XCTAssertEqual(tree[0].name, "opt")
        XCTAssertEqual(tree[0].relativePath, "opt")
        XCTAssertEqual(tree[0].children.first?.name, "data")
        XCTAssertEqual(tree[0].children.first?.children.first?.name, "run")
        XCTAssertEqual(tree[0].children.first?.children.first?.children.first?.relativePath, "opt/data/run/log.json")

        XCTAssertEqual(tree[1].name, "Users")
        XCTAssertEqual(tree[1].relativePath, "Users")
        XCTAssertEqual(tree[1].children.first?.name, "liuyidong")
        XCTAssertEqual(tree[1].children.first?.children.first?.name, "Documents")
        XCTAssertEqual(tree[1].children.first?.children.first?.children.first?.relativePath, "Users/liuyidong/Documents/report.txt")
    }
}
