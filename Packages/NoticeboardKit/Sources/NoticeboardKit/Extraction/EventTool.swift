import Foundation

/// The single tool Claude is asked to call. Its schema is the contract for structured output.
public enum EventTool {
    public static let name = "record_event"

    public static let description = """
    Record the details of the event described in the user's image or text. \
    Call this exactly once. Use null for anything the source does not state.
    """

    /// Fields in the order they are listed in the schema. All are required by strict mode,
    /// and every one except `is_event`, `category` and `notes` may be null.
    public static let fieldNames = [
        "is_event", "title", "start_date", "start_time", "end_date", "end_time",
        "venue", "address", "price", "organiser", "booking_url", "summary", "category", "notes"
    ]

    public static var inputSchema: JSONValue {
        func nullableString(_ description: String) -> JSONValue {
            ["type": ["string", "null"], "description": .string(description)]
        }

        let properties: [String: JSONValue] = [
            "is_event": [
                "type": "boolean",
                "description": "True if the source describes a specific event someone could attend. False otherwise."
            ],
            "title": nullableString("The event name as written on the source."),
            "start_date": nullableString(
                "Local start date. Use YYYY-MM-DD when the year is stated or certain. "
                + "Use --MM-DD when the source gives a day and month but no year. Null if no date is given."
            ),
            "start_time": nullableString("Local start time as 24-hour HH:MM. Null if no time is given."),
            "end_date": nullableString("Local end date in the same format as start_date. Null if not stated."),
            "end_time": nullableString("Local end time as 24-hour HH:MM. Null if not stated."),
            "venue": nullableString("The name of the place, for example a hall, pub or park."),
            "address": nullableString("The street address or town, as written. Null if only a venue name is given."),
            "price": nullableString("The price as written, for example 'Free' or '5 pounds on the door'."),
            "organiser": nullableString("Who is running the event."),
            "booking_url": nullableString("A full URL for tickets or booking, only if printed or linked in the source."),
            "summary": nullableString("One or two factual sentences describing the event, using only the source."),
            "category": [
                "type": "string",
                "enum": .array(EventCategory.allCases.map { .string($0.rawValue) }),
                "description": "The closest category. Use other if none fits."
            ],
            "notes": [
                "type": "array",
                "items": ["type": "string"],
                "description": "Short notes about anything ambiguous, unreadable or contradictory. Empty if none."
            ]
        ]

        return [
            "type": "object",
            "properties": .object(properties),
            "required": .array(fieldNames.map { .string($0) }),
            "additionalProperties": false
        ]
    }
}
