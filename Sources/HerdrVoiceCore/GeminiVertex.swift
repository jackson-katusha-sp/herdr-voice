// Written by: Jackson Katusha
// Created: 2026-12-16

import Foundation

/// Gemini Live through Google Cloud (Vertex AI), signed in with the gcloud login on this Mac instead of an API key.
/// Turned on with HERDR_VOICE_GEMINI_AUTH=gcloud. The project comes from HERDR_VOICE_GEMINI_PROJECT, the region from
/// HERDR_VOICE_GEMINI_LOCATION, and the gcloud program from HERDR_VOICE_GCLOUD.
public struct GeminiVertex {
    public static let authEnv = "HERDR_VOICE_GEMINI_AUTH"
    public static let defaultLocation = "us-central1"
    /// The Vertex AI name of the native audio Live model. Set HERDR_VOICE_GEMINI_MODEL to use another one.
    public static let defaultModel = "gemini-live-2.5-flash-native-audio"

    public let project: String
    public let location: String
    public let model: String
    public let gcloud: String

    /// True when Gemini should use the gcloud login instead of an API key.
    public static func isEnabled(environment: [String: String]) -> Bool {
        environment[authEnv] == "gcloud"
    }

    /// Reads the Vertex AI settings from the environment. A missing project is reported when connecting.
    public init(environment: [String: String]) {
        project = environment["HERDR_VOICE_GEMINI_PROJECT"] ?? ""
        location = environment["HERDR_VOICE_GEMINI_LOCATION"] ?? GeminiVertex.defaultLocation
        model = environment["HERDR_VOICE_GEMINI_MODEL"] ?? GeminiVertex.defaultModel
        gcloud = environment["HERDR_VOICE_GCLOUD"] ?? "gcloud"
    }

    /// The regional WebSocket address for Live sessions on Vertex AI.
    public var endpoint: URL {
        URL(string: "wss://\(location)-aiplatform.googleapis.com/ws/google.cloud.aiplatform.v1beta1.LlmBidiService/BidiGenerateContent")!
    }

    /// The full model name that the setup message needs on Vertex AI.
    public var modelResource: String {
        "projects/\(project)/locations/\(location)/publishers/google/models/\(model)"
    }

    /// A fresh access token from the application-default gcloud login. Tokens last about an hour, so this runs for every connection.
    public func accessToken() throws -> String {
        // Uses application-default credentials, the same login Google client libraries use on this Mac.
        // Runs gcloud through env so the plugin finds it on PATH, or at the path given in HERDR_VOICE_GCLOUD.
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [gcloud, "auth", "application-default", "print-access-token"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let token = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard process.terminationStatus == 0, !token.isEmpty else {
            throw GeminiVertexError.gcloudFailed(gcloud)
        }
        return token
    }
}

/// Problems that stop a Gemini on Vertex AI connection, with messages the orb's log can show.
public enum GeminiVertexError: LocalizedError {
    case missingProject
    case gcloudFailed(String)

    public var errorDescription: String? {
        switch self {
        case .missingProject:
            "HERDR_VOICE_GEMINI_PROJECT is not set"
        case .gcloudFailed(let program):
            "\(program) could not print a token; run gcloud auth application-default login"
        }
    }
}
