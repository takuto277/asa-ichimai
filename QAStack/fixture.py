#!/usr/bin/env python3
"""QAランナー用のみ。各コミットの正確なビルドが終わった後に、同じ見本状態とUIテストを一時checkoutに用意する。"""
from pathlib import Path
import sys

root = Path(sys.argv[1])
name = sys.argv[2]
has_monthly = name != "base"
has_storage = name in {"pr2", "pr3"}
has_starter = name == "pr3"

def patch(path, old, new):
    file = root / path
    text = file.read_text()
    assert text.count(old) == 1, (path, old)
    file.write_text(text.replace(old, new))

# 通知日ではない普通の日を、実際の現在時刻と暦の組合せから選ぶ。
# 目標・表示・回答の製品ロジックは変更しない。全比較に同一fixtureを使用。
patch("Shared/Goal.swift", "    c.firstWeekday = 2\n", """    c.firstWeekday = 2
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-qa-monthly") {
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "UTC"] {
            c.timeZone = TimeZone(identifier: zone)!
            let day = c.startOfDay(for: .now)
            let end = c.dateInterval(of: .month, for: day)!.end
            if c.component(.weekday, from: day) != 1 && c.dateComponents([.day], from: day, to: end).day! > 1 { break }
        }
    }
    #endif
""")
patch("AsaIchimai/AppStore.swift", "            goals = guiding ? [] : Self.demoGoals()\n", """            goals = guiding ? [] : Self.demoGoals()
            if ProcessInfo.processInfo.arguments.contains("-qa-plan") {
                guiding = false
                goals = []
            }
""" + ("""            if ProcessInfo.processInfo.arguments.contains("-qa-storage-warning") {
                storageWarning = true
            }
""" if has_storage else ""))
patch("AsaIchimai/AppStore.swift", '        let year = cal.component(.year, from: .now)\n        let specs:', """        let year = cal.component(.year, from: .now)
        if ProcessInfo.processInfo.arguments.contains("-qa-monthly") {
            let month = cal.dateInterval(of: .month, for: today)!
            precondition(cal.component(.weekday, from: today) != 1 && daysBetween(today, month.end) > 1)
            return [Goal(year: Goal.year(startingOn: month.start), title: "月10回の検証", emoji: "🏃",
                         segments: [.init(start: month.start, pace: Pace(times: 10, period: .month))])]
        }
        let specs:""")
patch("AsaIchimai/AsaIchimaiApp.swift", "    @State private var tab = {", """    #if DEBUG
    @State private var qaPlan = ProcessInfo.processInfo.arguments.contains("-qa-plan")
    #endif
    @State private var tab = {""")
patch("AsaIchimai/AsaIchimaiApp.swift", "        .accessibilityHidden(store.guiding)\n", """        .accessibilityHidden(store.guiding)
        #if DEBUG
        .sheet(isPresented: $qaPlan) { PlanView() }
        #endif
""")

# 独立テスト用ターゲットを一時プロジェクトに追加するだけ。配布対象の設定は変更しない。
project = "AsaIchimai.xcodeproj/project.pbxproj"
patch(project, "targets = (A10000000000000000000006, A10000000000000000000036);", "targets = (A10000000000000000000006, A10000000000000000000036, B10000000000000000000001);")
patch(project, "A10000000000000000000032, A10000000000000000000003);", "A10000000000000000000032, B10000000000000000000002, A10000000000000000000003);")
patch(project, "A10000000000000000000005, A10000000000000000000035);", "A10000000000000000000005, A10000000000000000000035, B10000000000000000000003);")
objs = """        B10000000000000000000001 = {isa = PBXNativeTarget; buildConfigurationList = B10000000000000000000004; buildPhases = (B10000000000000000000007, B10000000000000000000008); buildRules = (); dependencies = (B10000000000000000000009); fileSystemSynchronizedGroups = (B10000000000000000000002); name = QAReviewUITests; productName = QAReviewUITests; productReference = B10000000000000000000003; productType = "com.apple.product-type.bundle.ui-testing"; };
        B10000000000000000000002 = {isa = PBXFileSystemSynchronizedRootGroup; path = QAReviewUITests; sourceTree = "<group>"; };
        B10000000000000000000003 = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = QAReviewUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };
        B10000000000000000000004 = {isa = XCConfigurationList; buildConfigurations = (B10000000000000000000005, B10000000000000000000006); defaultConfigurationName = Debug; };
        B10000000000000000000005 = {isa = XCBuildConfiguration; name = Debug; buildSettings = {GENERATE_INFOPLIST_FILE = YES; IPHONEOS_DEPLOYMENT_TARGET = 26.0; PRODUCT_BUNDLE_IDENTIFIER = io.github.takuto277.asaichimai.qareview; PRODUCT_NAME = "$(TARGET_NAME)"; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = 1; TEST_TARGET_NAME = AsaIchimai; }; };
        B10000000000000000000006 = {isa = XCBuildConfiguration; name = Release; buildSettings = {GENERATE_INFOPLIST_FILE = YES; IPHONEOS_DEPLOYMENT_TARGET = 26.0; PRODUCT_BUNDLE_IDENTIFIER = io.github.takuto277.asaichimai.qareview; PRODUCT_NAME = "$(TARGET_NAME)"; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = 1; TEST_TARGET_NAME = AsaIchimai; }; };
        B10000000000000000000007 = {isa = PBXSourcesBuildPhase; files = (); };
        B10000000000000000000008 = {isa = PBXResourcesBuildPhase; files = (); };
        B10000000000000000000009 = {isa = PBXTargetDependency; target = A10000000000000000000006; targetProxy = B1000000000000000000000A; };
        B1000000000000000000000A = {isa = PBXContainerItemProxy; containerPortal = A10000000000000000000001; proxyType = 1; remoteGlobalIDString = A10000000000000000000006; remoteInfo = AsaIchimai; };
"""
patch(project, "\t};\n\trootObject =", objs + "\t};\n\trootObject =")
scheme = root / "AsaIchimai.xcodeproj/xcshareddata/xcschemes/QAReview.xcscheme"
scheme.parent.mkdir(parents=True, exist_ok=True)
scheme.write_text("""<?xml version="1.0" encoding="UTF-8"?>
<Scheme version="1.7">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
  <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="A10000000000000000000006" BuildableName="AsaIchimai.app" BlueprintName="AsaIchimai" ReferencedContainer="container:AsaIchimai.xcodeproj"/></BuildActionEntry>
  <BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="B10000000000000000000001" BuildableName="QAReviewUITests.xctest" BlueprintName="QAReviewUITests" ReferencedContainer="container:AsaIchimai.xcodeproj"/></BuildActionEntry>
 </BuildActionEntries></BuildAction>
 <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
  <Testables><TestableReference skipped="NO"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="B10000000000000000000001" BuildableName="QAReviewUITests.xctest" BlueprintName="QAReviewUITests" ReferencedContainer="container:AsaIchimai.xcodeproj"/></TestableReference></Testables>
 </TestAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="A10000000000000000000006" BuildableName="AsaIchimai.app" BlueprintName="AsaIchimai" ReferencedContainer="container:AsaIchimai.xcodeproj"/></BuildableProductRunnable></LaunchAction>
 <ProfileAction buildConfiguration="Release"/><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
""")
testdir = root / "QAReviewUITests"
testdir.mkdir()
test = """import XCTest

final class QAReviewUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func shot(_ name: String, _ app: XCUIApplication) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    func testMonthly() throws {
        let app = XCUIApplication(bundleIdentifier: "io.github.takuto277.asaichimai")
        app.launchArguments = ["-demo", "-qa-monthly"]
        app.launch()
        XCTAssertTrue(app.staticTexts["月10回の検証"].waitForExistence(timeout: 12))
        shot("01-monthly-initial", app)
        let done = app.buttons.matching(NSPredicate(format: "label == %@", "月10回の検証、できた")).firstMatch
""" + ("""        XCTAssertTrue(done.waitForExistence(timeout: 4), "通知日以外も報告できる")
        done.tap()
        let undo = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "月10回の検証、できた。取り消す")).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 6))
        shot("02-monthly-answered", app)
        undo.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 6))
""" if has_monthly else """        XCTAssertFalse(done.exists, "旧版は通知日でないため回答できない")
""") + """    }

    func testFirstGoal() throws {
        let app = XCUIApplication(bundleIdentifier: "io.github.takuto277.asaichimai")
        app.launchArguments = ["-demo", "-qa-plan"]
        app.launch()
        XCTAssertTrue(app.staticTexts["どんな1年にする？"].waitForExistence(timeout: 12))
        shot("03-first-plan", app)
        let starter = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "夕食後に5分散歩する")).firstMatch
""" + ("""        XCTAssertTrue(starter.waitForExistence(timeout: 5))
        starter.tap()
        let start = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "きょうから30日、始める")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        shot("04-first-selected", app)
        start.tap()
        XCTAssertTrue(app.staticTexts["夕食後に5分散歩する"].waitForExistence(timeout: 12))
        let done = app.buttons.matching(NSPredicate(format: "label == %@", "夕食後に5分散歩する、できた")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 6))
        shot("05-first-registered", app)
        done.tap()
        let undo = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "夕食後に5分散歩する、できた。取り消す")).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 6))
        shot("06-first-answered", app)
""" if has_starter else """        XCTAssertFalse(starter.exists)
        XCTAssertTrue(app.textFields.firstMatch.exists)
""") + """    }
""" + ("""
    func testStorageWarning() throws {
        let app = XCUIApplication(bundleIdentifier: "io.github.takuto277.asaichimai")
        app.launchArguments = ["-demo", "-qa-storage-warning"]
        app.launch()
        let alert = app.alerts["記録や設定を読み書きできませんでした"]
        XCTAssertTrue(alert.waitForExistence(timeout: 12))
        XCTAssertTrue(alert.buttons["もう一度試す"].exists)
        shot("07-storage-warning-fixture", app)
    }
""" if has_storage else "") + "}\n"
(testdir / "QAReviewUITests.swift").write_text(test)
print("QA fixture:", name, "- exact source already built; this checkout is test-only")
