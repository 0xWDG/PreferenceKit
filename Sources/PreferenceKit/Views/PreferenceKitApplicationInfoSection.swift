//
//  PreferenceKitApplicationInfoSection.swift
//  PreferenceKit
//
//  Created by Wesley de Groot on 2026-09-24.
//  https://wesleydegroot.nl
//
//  https://github.com/0xWDG/PreferenceKit
//  MIT License
//

#if canImport(SwiftUI)
import SwiftUI
#if canImport(MessageUI)
import MessageUI
#endif

/// Displays application information, support actions, and declared privacy capabilities.
struct PreferenceKitApplicationInfoSection<PrivacyContent: View>: View {
    let changeLog: [ChangeLogEntry]?
    let acknowledgments: [Acknowledgement]?
    let configuredPrivacyPermissions: [PreferenceKitPrivacyPermission]
    let privacyPolicyURL: URL?
    let customPrivacyContent: PrivacyContent?
    let supportEmail: String?
    let roadmapURL: URL?
    let fetchLogs: () async -> String
    @Binding private var reviewURL: URL?
    @Binding private var logString: String
    @Binding private var isLoading: Bool
    @Binding private var isShowingMailView: Bool

    /// The privacy capabilities declared by the host application.
    @State private var privacyPermissions: [PreferenceKitPrivacyPermission] = []
    @State private var roadmapItems: [RoadmapItem] = []
    @State private var roadmapData: Data?

    /// Creates the application-information section.
    ///
    /// - Parameters:
    ///   - changeLog: Optional release notes to make available from the section.
    ///   - acknowledgments: Optional third-party acknowledgements to display.
    ///   - privacyPermissions: Capabilities supplied by imported privacy products.
    ///   - privacyPolicyURL: Optional URL for the app's privacy policy.
    ///   - customPrivacyContent: Optional app-specific rows shown in the Privacy destination.
    ///   - supportEmail: Optional address to receive feedback and diagnostic logs.
    ///   - roadmapURL: Optional URL pointing to the roadmap for planned features and updates.
    ///   - fetchLogs: Asynchronously produces diagnostic text to include with feedback.
    ///   - reviewURL: The app's App Store review destination.
    ///   - logString: Storage for the fetched diagnostic text.
    ///   - isLoading: Whether diagnostic text is currently being fetched.
    ///   - isShowingMailView: Controls presentation of the native mail composer where available.
    init(
        changeLog: [ChangeLogEntry]?,
        acknowledgments: [Acknowledgement]?,
        privacyPermissions: [PreferenceKitPrivacyPermission],
        privacyPolicyURL: URL?,
        customPrivacyContent: PrivacyContent?,
        supportEmail: String?,
        roadmapURL: URL?,
        fetchLogs: @escaping () async -> String,
        reviewURL: Binding<URL?>,
        logString: Binding<String>,
        isLoading: Binding<Bool>,
        isShowingMailView: Binding<Bool>
    ) {
        self.changeLog = changeLog
        self.acknowledgments = acknowledgments
        configuredPrivacyPermissions = privacyPermissions
        self.privacyPolicyURL = privacyPolicyURL
        self.customPrivacyContent = customPrivacyContent
        self.supportEmail = supportEmail
        self.roadmapURL = roadmapURL
        self.fetchLogs = fetchLogs
        _reviewURL = reviewURL
        _logString = logString
        _isLoading = isLoading
        _isShowingMailView = isShowingMailView
    }

    var body: some View {
        Section {
            if let changeLog,
               !changeLog.isEmpty {
                NavigationLink(destination: PreferenceKitChangeLogView(changeLog: changeLog)) {
                    Label {
                        Text("Changelog", bundle: Bundle.module)
                    } icon: {
                        Image(systemName: "newspaper")
                            .accessibilityHidden(true)
                    }
                }
            }

            if !roadmapItems.isEmpty {
                NavigationLink {
                    RoadmapListView(items: roadmapItems)
                } label: {
                    Label {
                        Text("Feedback & Roadmap", bundle: .module)
                    } icon: {
                        Image(systemName: "list.bullet.rectangle")
                            .accessibilityHidden(true)
                    }
                }
            }

            if let acknowledgments,
               !acknowledgments.isEmpty {
                NavigationLink(destination: PreferenceKitAcknowledgementView(entries: acknowledgments)) {
                    Label {
                        Text("Acknowledgements", bundle: Bundle.module)
                    } icon: {
                        Image(systemName: "hands.clap")
                            .accessibilityHidden(true)
                    }
                }
            }

            if let privacyPolicyURL {
                PrivacyPolicyLink(url: privacyPolicyURL)
            }

            if !privacyPermissions.isEmpty || customPrivacyContent != nil {
                NavigationLink {
                    PreferenceKitPrivacyList(
                        permissions: privacyPermissions,
                        customContent: customPrivacyContent
                    )
                } label: {
                    Label {
                        Text("Privacy", bundle: .module)
                    } icon: {
                        Image(systemName: "lock.shield")
                            .accessibilityHidden(true)
                    }
                }
            }

            if let reviewURL {
                Button {
                    openURL(reviewURL)
                } label: {
                    Label {
                        Text("Rate the app", bundle: Bundle.module)
                    } icon: {
                        Image(systemName: "star")
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if let supportEmail {
                Button {
                    Task {
                        await sendFeedback(to: supportEmail)
                    }
                } label: {
                    HStack {
                        Label {
                            Text("Feedback", bundle: Bundle.module)
                        } icon: {
                            Image(systemName: "pencil.and.ellipsis.rectangle")
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if isLoading {
                            ProgressView()
#if !os(tvOS)
                                .controlSize(.small)
#endif
                            Text("Fetching logs", bundle: Bundle.module)
                                .lineLimit(1)
                                .allowsTightening(true)
                                .minimumScaleFactor(0.3)
                        }
                    }
                }
                .disabled(isLoading)
            }
        } header: {
            Label {
                Text("Application Info", bundle: Bundle.module)
            } icon: {
                Image(systemName: "info.circle")
                    .accessibilityHidden(true)
            }
        }
        .task {
            if reviewURL == nil {
                reviewURL = await PKAppInfo.reviewURL
            }

            do {
                if let roadmapURL,
                   roadmapItems.isEmpty {
                    let (data, _) = try await URLSession.shared.data(from: roadmapURL)
                    roadmapData = data
                    let decoder = JSONDecoder()
                    decoder.keyDecodingStrategy = .convertFromSnakeCase
                    decoder.dateDecodingStrategy = .iso8601
                    roadmapItems = try decoder.decode(
                        [RoadmapItem].self,
                        from: data
                    )
                }
            } catch {
                print(
                    "Roadmap",
                    "Error", error,
                    "Data", String(
                        data: roadmapData ?? .init(),
                        encoding: .utf8
                    ) ?? "No data"
                )
            }
        }
        .task(id: Bundle.main.bundleURL) {
            privacyPermissions = await PreferenceKitPrivacyPermission.available(
                in: .main,
                permissions: configuredPrivacyPermissions
            )
        }
    }

    private func sendFeedback(to supportEmail: String) async {
        isLoading = true
        logString = await fetchLogs()
        isLoading = false

#if canImport(MessageUI)
        if MFMailComposeViewController.canSendMail() {
            isShowingMailView = true
            return
        }
#endif

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "\(PKAppInfo.appName) Feedback"),
            URLQueryItem(name: "body", value: mailBody)
        ]
        openURL(components.url)
    }

    private var mailBody: String {
        """
        Hello,

        I want to give some feedback/report a bug in \(PKAppInfo.appName),
        ....

        - PLEASE DO NOT CHANGE ANYTHING BELOW THIS LINE -

        Version: \(PKAppInfo.versionNumber)
        Build: \(PKAppInfo.buildNumber)
        Environment: \(PKAppInfo.isTestflight ? "TestFlight" : "AppStore")
        Model: \(PKAppInfo.modelName)
        iOSAppOnMac: \(PKAppInfo.isiOSAppOnMac ? "Yes" : "No").
        Log (Please do not change):
        \(logString)
        """
    }
}

private struct PrivacyPolicyLink: View {
    let url: URL

    var body: some View {
#if canImport(WebKit) && (os(iOS) || os(macOS) || os(visionOS))
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            NavigationLink {
                WebViewer(
                    url: url,
                    title: NSLocalizedString(
                        "Privacy Policy",
                        bundle: .module,
                        comment: "Privacy Policy"
                    )
                )
            } label: {
                label
            }
        } else {
            browserButton
        }
#else
        browserButton
#endif
    }

    private var browserButton: some View {
        Button {
            openURL(url)
        } label: {
            label
        }
    }

    private var label: some View {
        Label {
            Text("Privacy Policy", bundle: Bundle.module)
        } icon: {
            Image(systemName: "person.badge.key")
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
@available(iOS 17, macOS 14, tvOS 17, visionOS 1, watchOS 10, *)
#Preview {
    NavigationStack {
        Form {
            PreferenceKitApplicationInfoSection(
                changeLog: [.init(version: "1.0", text: "Initial release")],
                acknowledgments: [
                    .init(
                        name: "PreferenceKit",
                        copyright: "PreferenceKit",
                        licence: "MIT",
                        url: "https://github.com/0xWDG/PreferenceKit")
                ],
                privacyPermissions: [],
                privacyPolicyURL: URL(
                    string: "https://wesleydegroot.nl/privacy"
                ),
                customPrivacyContent: Optional<EmptyView>.none,
                supportEmail: "email@wesleydegroot.nl",
                roadmapURL: URL(
                    string: "https://wesleydegroot.nl/roadmap/PreferenceKit"
                ),
                fetchLogs: { "Preview log" },
                reviewURL: .constant(URL(
                    string: "https://wesleydegroot.nl/review"
                )),
                logString: .constant("Preview log"),
                isLoading: .constant(false),
                isShowingMailView: .constant(false)
            )
        }
    }
}

#endif
#endif
