import Foundation

struct AICareResult {
    struct Intervals {
        var water: Int?
        var feed: Int?
        var prune: Int?
        var repot: Int?
        var rotate: Int?
        var mist: Int?
    }
    let intervals: Intervals
    let careNotes: String?
    let lightConditions: String?
}

enum AnthropicError: LocalizedError {
    case missingAPIKey
    case networkError(Error)
    case invalidResponse
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "No API key found. Add your Anthropic key to Secrets.plist."
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        case .invalidResponse:
            return "Couldn't parse the AI response."
        case .apiError(let msg):
            return "API error: \(msg)"
        }
    }
}

final class AnthropicService: @unchecked Sendable {
    nonisolated(unsafe) static let shared = AnthropicService()
    private init() {}

    private var apiKey: String? {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let dict = NSDictionary(contentsOf: url),
              let key = dict["ANTHROPIC_API_KEY"] as? String,
              !key.isEmpty,
              key != "your-anthropic-api-key-here"
        else { return nil }
        return key
    }

    func fetchCareRecommendations(for speciesName: String) async throws -> AICareResult {
        guard let key = apiKey else { throw AnthropicError.missingAPIKey }

        let prompt = """
        You are a plant care expert. Given a plant species name, return care intervals and advice.
        Plant: \(speciesName)

        Return ONLY valid JSON in exactly this format (no other text):
        {
          "intervals": {
            "water": 7,
            "feed": 30,
            "prune": 90,
            "repot": 365,
            "rotate": 14,
            "mist": null
          },
          "careNotes": "One or two sentence care summary.",
          "lightConditions": "Bright indirect"
        }

        Use null for tasks that are not applicable on a schedule.
        All intervals are in days.
        """

        let body: [String: Any] = [
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": 512,
            "messages": [["role": "user", "content": prompt]]
        ]

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw AnthropicError.networkError(error)
        }

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let msg: String
            if let outer = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = outer["error"] as? [String: Any],
               let message = err["message"] as? String {
                msg = message
            } else {
                msg = "HTTP \(http.statusCode)"
            }
            throw AnthropicError.apiError(msg)
        }

        return try parseResponse(data)
    }

    private func parseResponse(_ data: Data) throws -> AICareResult {
        guard let outer = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = outer["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String
        else { throw AnthropicError.invalidResponse }

        // Extract JSON from the response text
        let jsonText: String
        if let start = text.range(of: "{"), let end = text.range(of: "}", options: .backwards) {
            jsonText = String(text[start.lowerBound...end.upperBound])
        } else {
            jsonText = text
        }

        guard let jsonData = jsonText.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
        else { throw AnthropicError.invalidResponse }

        let intervalDict = parsed["intervals"] as? [String: Any] ?? [:]

        func intOrNil(_ key: String) -> Int? {
            guard let v = intervalDict[key], !(v is NSNull) else { return nil }
            return v as? Int
        }

        let intervals = AICareResult.Intervals(
            water: intOrNil("water"),
            feed: intOrNil("feed"),
            prune: intOrNil("prune"),
            repot: intOrNil("repot"),
            rotate: intOrNil("rotate"),
            mist: intOrNil("mist")
        )

        return AICareResult(
            intervals: intervals,
            careNotes: parsed["careNotes"] as? String,
            lightConditions: parsed["lightConditions"] as? String
        )
    }
}
