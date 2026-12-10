// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

/// The copy of an email, kept as HTML by the instance, read as plain text.
struct EmailTextTests {
    @Test func `paragraphs are kept apart and line breaks kept`() {
        let text = EmailText.plain(fromHTML: "<p>Hello Michael</p><p>Somebody signed in.<br>From Scranton.</p>")

        #expect(text == "Hello Michael\n\nSomebody signed in.\nFrom Scranton.")
    }

    @Test func `a table reads a row per line, its cells side by side`() {
        let text = EmailText
            .plain(fromHTML: "<table><tr><td>Device</td><td>iPhone</td></tr><tr><th>Place</th><td>Scranton</td></tr></table>")

        #expect(text == "Device iPhone\n\nPlace Scranton")
    }

    @Test func `a list reads with bullets`() {
        let text = EmailText.plain(fromHTML: "<ul><li>One</li><li class=\"x\">Two</li></ul>")

        #expect(text == "• One\n\n• Two")
    }

    @Test(arguments: [
        ("Scranton &amp; around", "Scranton & around"),
        ("a&nbsp;b", "a b"),
        ("Pam&#39;s", "Pam's"),
        ("x &#x2014; y", "x — y"),
        ("Settings &rsaquo; Security", "Settings › Security"),
        ("&lt;b&gt;", "<b>"),
        ("&unknown; stays", "&unknown; stays"),
        ("&#xZZ; stays", "&#xZZ; stays"),
    ])
    func `entities read as the characters they stand for`(html: String, text: String) {
        #expect(EmailText.plain(fromHTML: html) == text)
    }

    @Test func `styles, scripts and the head are not read`() {
        let html = """
        <html><HEAD><title>Mail</title><style type="text/css">p { color: red; }</style></HEAD>
        <body><script>alert(1)</script><p>Only this</p></body></html>
        """

        #expect(EmailText.plain(fromHTML: html) == "Only this")
    }

    @Test func `nested formatting is dropped, its text kept`() {
        let text = EmailText.plain(fromHTML: "<div><p>Click <strong><em>here</em></strong> now</p></div>")

        #expect(text == "Click here now")
    }

    @Test func `spaces and empty lines are tidied`() {
        let text = EmailText.plain(fromHTML: "  <p>  a    b  </p>\n\n\n\n<p>c</p>   \n  ")

        #expect(text == "a b\n\nc")
    }

    @Test func `an empty copy reads empty`() {
        #expect(EmailText.plain(fromHTML: "") == "")
        #expect(EmailText.plain(fromHTML: "<p></p>") == "")
    }

    @Test func `a sign-in email as the instance keeps it reads cleanly`() {
        // The shape of Monica's mail layout after HTML Purifier: no <a>, addresses removed.
        let html = """
        <table class="wrapper" width="100%" cellpadding="0" cellspacing="0" role="presentation"><tr><td align="center">
        <table class="content" width="100%"><tr><td class="header">Monica</td></tr>
        <tr><td class="body"><table class="inner-body" align="center" width="570"><tr><td class="content-cell">
        <h1>Hello Michael!</h1>
        <p>Click the button below to sign in. The link expires in 15 minutes.</p>
        <table class="action" align="center"><tr><td>Sign in</td></tr></table>
        <p>If you did not ask for it, you can ignore this email.</p>
        <p>Regards,<br />Monica</p>
        </td></tr></table></td></tr>
        <tr><td><table class="footer"><tr><td class="content-cell"><p>© 2026 Monica. All rights reserved.</p></td></tr></table></td></tr>
        </table></td></tr></table>
        """

        #expect(EmailText.plain(fromHTML: html) == """
        Monica

        Hello Michael!

        Click the button below to sign in. The link expires in 15 minutes.

        Sign in

        If you did not ask for it, you can ignore this email.

        Regards,
        Monica

        © 2026 Monica. All rights reserved.
        """)
    }
}
