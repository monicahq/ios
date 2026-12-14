// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// The contacts of the fake Monica's pages: the design's Chandler Bing, holding every field type
    /// (`specs/010-contact-page-fields`), and Ross Geller, as the routes of
    /// `FakeMonica+ContactPage.swift` answer them.
    extension FakeMonica {
        static let chandler = ContactSheet(
            contact: contactJSON(
                id: "chandlerbing", name: "Chandler Bing", favourite: true, age: 58,
                template: "Basic contact", lastInteraction: 1_291_161_600, photo: true
            ),
            pages: pagesJSON([
                page("p-general", "General", sections: [
                    section("s-identity", "Identity", fields: [
                        field("f-nickname", "Nickname", type: "text", value: "Chan Chan Man"),
                        field("f-job", "Job title", type: "text", value: "Junior copywriter at an advertising agency on Madison Avenue"),
                        field("f-gender", "Gender", type: "select", value: "Male"),
                        field("f-height", "Height (cm)", type: "number", value: "183 cm"),
                        field("f-commute", "Commute", type: "duration", value: "1 h 30"),
                        field("f-notes", "Notes", type: "textarea", hidden: true),
                    ]),
                    section("s-dates", "Dates", fields: [
                        field("f-birthday", "Birthday", type: "recurring_date", value: "08/04/1968", reminder: "Remind me every year"),
                        field("f-passport", "Passport expires", type: "date", value: "22/03/2029"),
                    ]),
                    section("s-about", "About", fields: [
                        field("f-pets", "Has pets", type: "boolean", value: "Yes"),
                        field("f-donor", "Organ donor", type: "boolean", value: nil),
                        field(
                            "f-interests", "Interests", type: "multiselect", value: "Jokes, Foosball, Baywatch",
                            choices: ["Jokes", "Foosball", "Baywatch", "Thanksgiving", "The chick and the duck", "Advertising"]
                        ),
                        field(
                            "f-story",
                            "Story",
                            type: "textarea",
                            value: "Met Monica at Thanksgiving, 1987.\nStill not a fan of Thanksgiving.\nOwns half of a foosball table."
                        ),
                        field("f-divider", "", type: "divider", storesValue: false),
                        field("f-connect", "Ways to connect", type: "heading", storesValue: false),
                        field(
                            "f-mobile", "Phone", type: "phone", value: "+1 212 555 0198 (Mobile)", input: "+12125550198",
                            valueLabel: "Mobile", unlabelled: "+1 212 555 0198"
                        ),
                        field("f-personal", "Email", type: "email", value: "chandler.bing@example.com", input: "chandler.bing@example.com"),
                        field("f-website", "Website", type: "url", value: "chandlerbing.example.com", input: "chandlerbing.example.com"),
                        field(
                            "f-home", "Address", type: "address", value: "15 Yemen Road, Apartment 20, New York",
                            lines: ["15 Yemen Road", "Apartment 20", "New York, NY 10014", "United States"],
                            valueLabel: "Home"
                        ),
                        field("f-help", "", type: "help", storesValue: false, help: "Tap a number to call, an address to get directions."),
                    ]),
                    section("s-people", "People and records", fields: [
                        field(
                            "f-partner", "Partner", type: "relation", value: "Monica Geller",
                            record: record("contact", "monicageller", "Monica Geller", initials: "MG", colour: "#a8447a")
                        ),
                        field(
                            "f-employer", "Employer", type: "relation", value: "Ad agency",
                            record: record("entity", "adagency", "Ad agency", entityType: "Organization")
                        ),
                    ]),
                    section("s-health", "Health", fields: [
                        repeater("f-vaccines", "Vaccines", rows: [
                            [
                                field("f-vaccine", "Vaccine", type: "text", value: "Flu"),
                                field("f-vdate", "Date", type: "date", value: "12/10/2026"),
                                field("f-dose", "Dose", type: "number", value: "1"),
                                field("f-clinic", "Clinic", type: "text", value: "Westchester Medical"),
                            ],
                            [
                                field("f-vaccine", "Vaccine", type: "text", value: "COVID-19 booster"),
                                field("f-vdate", "Date", type: "date", value: "03/04/2025"),
                                field("f-dose", "Dose", type: "number", value: "4"),
                                field("f-clinic", "Clinic", type: "text", value: nil),
                            ],
                        ]),
                    ]),
                    section("s-files", "Files and photos", fields: [
                        field(
                            "f-lease",
                            "Lease",
                            type: "file",
                            value: "apartment-20-lease.pdf",
                            file: file("lease", "apartment-20-lease.pdf", "application/pdf", 245_760)
                        ),
                        field(
                            "f-photo-1",
                            "Montauk, 2007",
                            type: "image",
                            value: "montauk.png",
                            file: file("photo-1", "montauk.png", "image/png", 68)
                        ),
                        field(
                            "f-photo-2",
                            "Hudson Highlands, 2010",
                            type: "image",
                            value: "hudson.png",
                            file: file("photo-2", "hudson.png", "image/png", 68)
                        ),
                        field(
                            "f-photo-3",
                            "The twins, 2008",
                            type: "image",
                            value: "twins.png",
                            file: file("photo-3", "twins.png", "image/png", 68)
                        ),
                    ]),
                ]),
                page("p-connect", "Ways to connect", sections: [
                    section("s-reach", "Ways to reach", fields: [
                        repeater("f-phones", "Phone numbers", rows: [
                            [field("f-number-1", "Number", type: "phone", value: "+1 212 555 0100 (Mobile)", input: "+1 212 555 0100")],
                            [field("f-number-2", "Number", type: "phone", value: "+1 212 555 0199 (Work)", input: "+1 212 555 0199")],
                        ]),
                        field("f-email", "Email", type: "email", value: "chandler@bing.com", input: "chandler@bing.com"),
                        field("f-address", "Address", type: "address", value: "90 Bedford Street\nNew York, NY 10014"),
                        field("f-site", "Website", type: "url", value: "https://bing.example", input: "https://bing.example"),
                    ]),
                ]),
                page("p-work", "Work", sections: []),
            ]),
            reminderDates: [
                reminderDate("o1", reminder: "r1", "Call about the flat", "2026-12-01", "overdue"),
                reminderDate("o2", reminder: "r2", "Birthday of Chandler Bing", "2026-12-05", "upcoming"),
                reminderDate("o3", reminder: "r3", "Squash with Ross", "2026-12-12", "upcoming"),
                reminderDate("o4", reminder: "r4", "Send the wedding photos", "2026-12-20", "upcoming"),
                reminderDate("o5", reminder: "r1", "Call about the flat", "2026-11-01", "overdue", answer: "remembered"),
                reminderDate("o6", reminder: "r1", "Call about the flat", "2026-10-01", "overdue", cancelled: "rule_changed"),
            ],
            reminders: [
                reminder("r1", cadence: "monthly", interval: 1),
                reminder("r2", cadence: "yearly", interval: 1),
                reminder("r3", cadence: "weekly", interval: 2),
                reminder("r4", cadence: "once", interval: 1),
            ],
            relationships: [
                relationship(
                    "l1",
                    type: "t-parent",
                    "Parent",
                    from: side("helenabing", "Helena Bing", role: "parent"),
                    to: side("chandlerbing", "Chandler Bing", role: "child")
                ),
                relationship(
                    "l2",
                    type: "t-parent",
                    "Parent",
                    from: side("norabing", "Nora Bing", partial: true, role: "parent"),
                    to: side("chandlerbing", "Chandler Bing", role: "child")
                ),
                relationship(
                    "l3",
                    type: "t-parent",
                    "Parent",
                    from: side("chandlerbing", "Chandler Bing", role: "parent"),
                    to: side("ericabing", "Erica Bing", role: "child")
                ),
                relationship(
                    "l4",
                    type: "t-parent",
                    "Parent",
                    from: side("chandlerbing", "Chandler Bing", role: "parent"),
                    to: side("jackbing", "Jack Bing", partial: true, role: "child")
                ),
                relationship(
                    "l5",
                    type: "t-partner",
                    "Partner",
                    from: side("chandlerbing", "Chandler Bing", role: "partner"),
                    to: side("monicageller", "Monica Geller", role: "partner", photo: true)
                ),
                relationship(
                    "l6",
                    type: "t-partner",
                    "Partner",
                    status: "ended",
                    from: side("janicelitman", "Janice Litman", role: "partner"),
                    to: side("chandlerbing", "Chandler Bing", role: "partner")
                ),
                relationship(
                    "l7",
                    type: "t-friend",
                    "Friend",
                    from: side("chandlerbing", "Chandler Bing", role: nil),
                    to: side("joeytribbiani", "Joey Tribbiani", role: nil)
                ),
            ],
            groups: [
                membership("g1", "Central Perk regulars", joined: "1994-09-22"),
                membership("g2", "Bing family", joined: nil),
                membership("g3", "Tulsa office", joined: "2002-03-01", left: "2003-01-15"),
            ],
            lifeEvents: [
                lifeEvent(
                    "e1",
                    "The twins start kindergarten",
                    "2009-09-08",
                    location: "An elementary school, Westchester",
                    narrative: "Jack and Judy drove up to see them go in.",
                    participants: [
                        "Jack Geller",
                        "Erica Bing",
                        "Monica Geller",
                    ]
                ),
                lifeEvent("e2", "Moved to Westchester", "2009-05-01", precision: "month", participants: ["Monica Geller"]),
                lifeEvent("e3", "Adopted the twins", "2008-05-06", participants: ["Monica Geller", "Erica Bing"]),
                lifeEvent("e4", "Quit the job in advertising", "2008-01-15"),
                lifeEvent("e5", "Married Monica", "2006-05-17", location: "New York"),
                lifeEvent("e6", "Moved in with Monica", "2006-01-01", precision: "year"),
            ],
            upcomingLifeEvents: [
                lifeEvent("u1", "Trip to Tulsa", "2027-03-03", location: "Tulsa", participants: ["Monica Geller"]),
                lifeEvent("u2", "Wedding anniversary dinner", "2027-05-17", participants: ["Monica Geller"]),
            ],
            files: [
                "lease": FileContent(data: tinyPDF, contentType: "application/pdf"),
                "photo-1": FileContent(data: tinyPNG, contentType: "image/png"),
                "photo-2": FileContent(data: tinyPNG, contentType: "image/png"),
                "photo-3": FileContent(data: tinyPNG, contentType: "image/png"),
            ]
        )

        static let ross = ContactSheet(
            contact: contactJSON(id: "rossgeller", name: "Ross Geller", template: "Work contact"),
            pages: pagesJSON([
                page("p-work", "Work", sections: [
                    section("s-job", "Job", fields: [
                        field("f-company", "Company", type: "text", value: "Museum of Prehistoric History"),
                        field("f-phone", "Work phone", type: "phone", value: nil),
                    ]),
                ]),
            ])
        )

        /// A contact with 75 past life events, twenty a year from 2026 back to 2023 (2025 runs over the
        /// first two pages of 30), for paging the whole timeline.
        static let longTimeline = ContactSheet(
            contact: contactJSON(id: "gunther", name: "Gunther Central"),
            pages: pagesJSON([]),
            lifeEvents: (1 ... 75).map { index in
                let year = 2026 - (index - 1) / 20
                let month = 12 - ((index - 1) % 20) / 2
                let day = index % 2 == 1 ? 20 : 10
                return lifeEvent(
                    "g\(index)",
                    "Coffee number \(index)",
                    String(format: "%04d-%02d-%02d", year, month, day),
                    location: "Central Perk",
                    contact: ("gunther", "Gunther Central")
                )
            }
        )

        /// A contact linked to `count` people, for paging.
        static func linkedToMany(_ count: Int) -> ContactSheet {
            ContactSheet(
                contact: contactJSON(id: "popular", name: "Popular Person"),
                pages: pagesJSON([]),
                relationships: (1 ... max(count, 1)).map { index in
                    relationship(
                        "m\(index)",
                        type: "t-friend",
                        "Friend",
                        from: side("popular", "Popular Person", role: nil),
                        to: side("friend\(index)", "Friend \(index)", role: nil)
                    )
                }
            )
        }
    }
#endif
