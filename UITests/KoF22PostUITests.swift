/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import XCTest

/// Main flows against the in-process mock API (`-uitest` launch argument):
/// fresh mock data, in-memory store, nothing leaves the simulator.
final class KoF22PostUITests: XCTestCase {
   /// Launch argument that switches the app to the mock backend and in-memory store.
   private static let uiTestArgument = "-uitest"
   /// Wait for a screen or control that appears without network work.
   private static let shortTimeout: TimeInterval = 5
   /// Wait for sign-in, navigation and queueing to settle.
   private static let standardTimeout: TimeInterval = 10
   /// Wait for the mock backend to finish sending a post.
   private static let sendTimeout: TimeInterval = 15
   /// Brief wait for the optional "Send now" button after going back online.
   private static let sendNowTimeout: TimeInterval = 3
   /// More characters than the details test's first text, to delete all of it.
   private static let longTextLength = 120
   /// Upper bound on swipes while looking for a control in a lazy Form.
   private static let maxScrolls = 5

   /// Proxy for the app under test. Every `XCUIApplication()` refers to the same target
   /// app, so a computed property avoids an implicitly unwrapped stored one.
   private var app: XCUIApplication { XCUIApplication() }

   /// Launches a fresh app on the mock backend before each test.
   override func setUpWithError() throws {
      continueAfterFailure = false
      let launched = XCUIApplication()
      launched.launchArguments = [Self.uiTestArgument]
      launched.launch()
   }

   /// Taps the mock sign-in and waits for the composer.
   private func signIn() {
      let button = app.buttons["signIn.button"]
      XCTAssertTrue(button.waitForExistence(timeout: Self.standardTimeout))
      button.tap()
      XCTAssertTrue(app.textViews["compose.body"].waitForExistence(timeout: Self.standardTimeout))
   }

   /// The composer opens with the keyboard up, covering the tab bar. Switching
   /// the editor to Preview drops focus, like a user would.
   private func tab(_ name: String) {
      if app.keyboards.count > 0, app.buttons["Preview"].exists {
         app.buttons["Preview"].tap()
      }
      app.tabBars.buttons[name].tap()
   }

   /// Settings is a lazy Form: scroll until the mock offline toggle exists, then flip it.
   private func toggleOffline() {
      tab("Settings")
      let offline = app.switches["settings.offline"]
      for _ in 0..<Self.maxScrolls where !offline.exists { app.swipeUp() }
      XCTAssertTrue(offline.waitForExistence(timeout: Self.shortTimeout))
      let control = offline.switches.firstMatch
      (control.exists ? control : offline).tap()
   }

   /// Switches the editor back to Write if needed and types `text` into the body.
   private func write(_ text: String) {
      if app.buttons["Write"].exists { app.buttons["Write"].tap() }
      let body = app.textViews["compose.body"]
      XCTAssertTrue(body.waitForExistence(timeout: Self.shortTimeout))
      body.tap()
      body.typeText(text)
   }

   /// Dismisses the keyboard and scrolls until `element` can be tapped: the composer is
   /// taller than the screen, and a tap on a covered element lands on the bottom bar.
   private func reveal(_ element: XCUIElement) {
      let done = app.buttons["keyboard.done"]
      if done.exists { done.tap() }
      for _ in 0..<Self.maxScrolls where !element.isHittable { app.swipeUp() }
   }

   /// Signing in lands on the composer with its Post button.
   func testSignInOpensComposer() {
      signIn()
      XCTAssertTrue(app.buttons["compose.post"].exists)
   }

   /// A post is shown in the Outbox, sent by the mock backend and then listed in Posts.
   func testPostAppearsInOutboxAndPosts() {
      signIn()
      write("Hello from the UI test")
      app.buttons["compose.post"].tap()

      ///////////////////////////////////////////////////////////
      // Lands on the Outbox and is sent by the mock backend.  //
      ///////////////////////////////////////////////////////////
      let sent = app.staticTexts["Sent"]
      XCTAssertTrue(sent.waitForExistence(timeout: Self.sendTimeout))
      XCTAssertTrue(app.staticTexts["Hello from the UI test"].exists)

      tab("Posts")
      XCTAssertTrue(app.staticTexts["Hello from the UI test"].waitForExistence(timeout: Self.standardTimeout))
   }

   /// Suggest fills the details, the post is saved as a featured draft, and the post's
   /// detail shows what the server stored.
   func testDetailsSuggestionAndDraftWithFields() {
      signIn()
      write("Rebuilt the shed roof today with reclaimed cedar boards from the old fence.")
      let details = app.buttons["compose.details"]
      reveal(details)
      details.tap()
      app.buttons["compose.suggest"].tap()
      let name = app.textFields["compose.detail.name"]
      XCTAssertTrue(name.waitForExistence(timeout: Self.standardTimeout))
      XCTAssertFalse((name.value as? String ?? "").isEmpty)
      let title = app.textFields["compose.detail.title"]
      XCTAssertTrue(title.waitForExistence(timeout: Self.standardTimeout))
      let firstTitle = title.value as? String ?? ""

      ///////////////////////////////////////////////////////////////
      // Rewrite the text about something else: Suggest must use    //
      // the new text, not the title it suggested the first time.  //
      ///////////////////////////////////////////////////////////////
      let body = app.textViews["compose.body"]
      reveal(body)
      body.tap()
      body.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: Self.longTextLength))
      body.typeText("Baked sourdough bread with rye flour and a long overnight proof in the fridge.")
      let suggest = app.buttons["compose.suggest"]
      reveal(suggest)
      suggest.tap()
      let changed = NSPredicate(format: "value != %@ AND value != %@", firstTitle, "")
      let rewritten = XCTNSPredicateExpectation(predicate: changed, object: title)
      XCTAssertEqual(XCTWaiter().wait(for: [rewritten], timeout: Self.standardTimeout), .completed)
      let status = app.segmentedControls["compose.status"]
      reveal(status)
      status.buttons["Draft"].tap()
      let featured = app.switches["compose.featured"]
      (featured.switches.firstMatch.exists ? featured.switches.firstMatch : featured).tap()
      XCTAssertEqual(app.buttons["compose.post"].label, "Save draft")
      app.buttons["compose.post"].tap()
      XCTAssertTrue(app.staticTexts["Sent"].waitForExistence(timeout: Self.sendTimeout))

      tab("Posts")
      let row = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Baked sourdough bread")).firstMatch
      XCTAssertTrue(row.waitForExistence(timeout: Self.standardTimeout))
      row.tap()
      XCTAssertTrue(app.staticTexts["Featured"].waitForExistence(timeout: Self.standardTimeout))
      let fields = app.otherElements["post.fields"]
      for _ in 0..<Self.maxScrolls where !fields.exists { app.swipeUp() }
      ///////////////////////////////////////////////////////////////
      // The wording comes from the on-device model when the        //
      // simulator has one, so only the slug's shape is checked.    //
      ///////////////////////////////////////////////////////////////
      XCTAssertTrue(
         app.staticTexts.matching(NSPredicate(format: "label MATCHES %@ AND label != %@", "[a-z0-9]+(-[a-z0-9]+)+", "quick-bits"))
            .firstMatch.exists)
   }

   /// A post written offline stays queued and is sent once the connection returns.
   func testOfflinePostIsQueuedThenSent() {
      signIn()
      toggleOffline()

      tab("Compose")
      write("Written on a plane")
      app.buttons["compose.post"].tap()
      XCTAssertTrue(app.staticTexts["In progress"].waitForExistence(timeout: Self.standardTimeout))
      /////////////////////////////////////////////////////////////////
      // the row merges its texts into one accessibility label, so  //
      // match any element whose label mentions being offline.       //
      /////////////////////////////////////////////////////////////////
      let offlineNotice = app.descendants(matching: .any)
         .matching(NSPredicate(format: "label CONTAINS[c] %@", "offline"))
         .firstMatch
      XCTAssertTrue(offlineNotice.waitForExistence(timeout: Self.sendTimeout))

      toggleOffline()
      tab("Outbox")
      let sendNow = app.buttons["outbox.sendNow"]
      if sendNow.waitForExistence(timeout: Self.sendNowTimeout) { sendNow.tap() }
      XCTAssertTrue(app.staticTexts["Sent"].waitForExistence(timeout: Self.sendTimeout))
   }

   /// The Posts tab opens the published blogs (anonymous reads, served by the mock here)
   /// and a blog's published posts.
   func testSiteBlogsListPublishedPosts() {
      signIn()
      tab("Posts")
      let site = app.buttons["posts.site"]
      XCTAssertTrue(site.waitForExistence(timeout: Self.standardTimeout))
      site.tap()
      let quickBits = app.staticTexts["Quick Bits"]
      XCTAssertTrue(quickBits.waitForExistence(timeout: Self.standardTimeout))
      quickBits.tap()
      XCTAssertTrue(
         app.staticTexts["Welcome to the demo of KoF22 Postr. Posts you write here stay on this device."]
            .waitForExistence(timeout: Self.standardTimeout))
   }

   /// Signing out from Settings returns to the sign-in screen.
   func testSignOutReturnsToSignIn() {
      signIn()
      tab("Settings")
      let signOut = app.buttons["settings.signOut"]
      XCTAssertTrue(signOut.waitForExistence(timeout: Self.shortTimeout))
      signOut.tap()
      XCTAssertTrue(app.buttons["signIn.button"].waitForExistence(timeout: Self.shortTimeout))
   }
}
