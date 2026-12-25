import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

@MainActor
protocol ChatHistoryStoring {
    func load() throws -> ChatHistory
    func save(_ history: ChatHistory) throws
}


@MainActor
struct SQLiteChatHistoryStore: ChatHistoryStoring {
    var databaseURL: URL?

    func load() throws -> ChatHistory {
        let database = try open()
        return try database.transaction(write: false) {
            var history = ChatHistory()
            try database.run("SELECT selected_id FROM history_state WHERE id = 1") {
                history.selectedConversationID = $0.text(0).flatMap(UUID.init(uuidString:))
            }
            try database.run("""
                SELECT id, title, created_at, updated_at, selected_model_id FROM conversations ORDER BY position
                """) { row in
                let id = try row.uuid(0)
                var messages: [Message] = []
                try database.run("""
                    SELECT id, content, sender, created_at FROM messages
                    WHERE conversation_id = ? ORDER BY position
                    """, [.text(id.uuidString)]) { message in
                    messages.append(Message(
                        id: try message.uuid(0),
                        content: message.text(1) ?? "",
                        sender: message.integer(2),
                        createdAt: message.date(3)
                    ))
                }
                history.conversations.append(Conversation(
                    id: id, title: row.text(1) ?? "", messages: messages,
                    createdAt: row.date(2), updatedAt: row.date(3),
                    selectedModelID: row.text(4).flatMap(UUID.init(uuidString:))
                ))
            }
            return history
        }
    }

    func save(_ history: ChatHistory) throws {
        let database = try open()
        try database.transaction {
            try write(history, to: database)
        }
    }

    private func open() throws -> Database {
        let url: URL
        if let databaseURL {
            url = databaseURL
        } else {
            let directory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: false
            )
            url = directory.appendingPathComponent("Polylect/chat-history.sqlite3")
        }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let database = try Database(url: url)
        try database.execute("PRAGMA foreign_keys = ON")
        try database.transaction {
            try database.execute("""
                CREATE TABLE IF NOT EXISTS history_state (
                    id INTEGER PRIMARY KEY CHECK (id = 1),
                    selected_id TEXT
                );
                CREATE TABLE IF NOT EXISTS conversations (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    position INTEGER NOT NULL,
                    selected_model_id TEXT
                );
                CREATE TABLE IF NOT EXISTS messages (
                    conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
                    position INTEGER NOT NULL,
                    id TEXT NOT NULL,
                    content TEXT NOT NULL,
                    sender INTEGER NOT NULL,
                    created_at REAL NOT NULL,
                    PRIMARY KEY (conversation_id, position)
                );
                """)
            var hasSelectedModelID = false
            try database.run("PRAGMA table_info(conversations)") { row in
                if row.text(1) == "selected_model_id" { hasSelectedModelID = true }
            }
            if !hasSelectedModelID {
                try database.execute("ALTER TABLE conversations ADD COLUMN selected_model_id TEXT")
            }
        }
        return database
    }

    private func write(_ history: ChatHistory, to database: Database) throws {
        var removedIDs = Set<String>()
        try database.run("SELECT id FROM conversations") { row in
            removedIDs.insert(try row.uuid(0).uuidString)
        }
        for (position, conversation) in history.conversations.enumerated() {
            let id = conversation.id.uuidString
            removedIDs.remove(id)
            try database.run("""
                INSERT INTO conversations (id, title, created_at, updated_at, position, selected_model_id)
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT (id) DO UPDATE SET title = excluded.title,
                    created_at = excluded.created_at, updated_at = excluded.updated_at,
                    position = excluded.position, selected_model_id = excluded.selected_model_id
                WHERE title != excluded.title OR created_at != excluded.created_at
                    OR updated_at != excluded.updated_at OR position != excluded.position
                    OR selected_model_id IS NOT excluded.selected_model_id
                """, [.text(id), .text(conversation.title), .real(conversation.createdAt.timeIntervalSinceReferenceDate),
                      .real(conversation.updatedAt.timeIntervalSinceReferenceDate), .integer(position),
                      .text(conversation.selectedModelID?.uuidString)])
            for (index, message) in conversation.messages.enumerated() {
                try database.run("""
                    INSERT INTO messages (conversation_id, position, id, content, sender, created_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT (conversation_id, position) DO UPDATE SET id = excluded.id,
                        content = excluded.content, sender = excluded.sender, created_at = excluded.created_at
                    WHERE id != excluded.id OR content != excluded.content
                        OR sender != excluded.sender OR created_at != excluded.created_at
                    """, [.text(id), .integer(index), .text(message.id.uuidString), .text(message.content),
                          .integer(message.sender), .real(message.createdAt.timeIntervalSinceReferenceDate)])
            }
            try database.run("DELETE FROM messages WHERE conversation_id = ? AND position >= ?",
                             [.text(id), .integer(conversation.messages.count)])
        }
        for id in removedIDs {
            try database.run("DELETE FROM conversations WHERE id = ?", [.text(id)])
        }
        try database.run("""
            INSERT INTO history_state (id, selected_id) VALUES (1, ?)
            ON CONFLICT (id) DO UPDATE SET selected_id = excluded.selected_id
            WHERE selected_id IS NOT excluded.selected_id
            """, [.text(history.selectedConversationID?.uuidString)])
    }
}

private struct DatabaseError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

private struct Row {
    let statement: OpaquePointer

    func text(_ index: Int32) -> String? {
        guard let bytes = sqlite3_column_text(statement, index) else { return nil }
        return String(decoding: UnsafeBufferPointer(
            start: bytes, count: Int(sqlite3_column_bytes(statement, index))
        ), as: UTF8.self)
    }

    func uuid(_ index: Int32) throws -> UUID {
        guard let id = text(index).flatMap(UUID.init(uuidString:)) else {
            throw DatabaseError("Chat history contains an invalid ID.")
        }
        return id
    }

    func integer(_ index: Int32) -> Int {
        Int(sqlite3_column_int64(statement, index))
    }

    func date(_ index: Int32) -> Date {
        Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, index))
    }
}

private enum SQLiteValue {
    case text(String?)
    case integer(Int)
    case real(Double)
}

private final class Database {
    private let connection: OpaquePointer

    init(url: URL) throws {
        var handle: OpaquePointer?
        let result = sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil)
        guard result == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "Could not open chat history."
            sqlite3_close(handle)
            throw DatabaseError(message)
        }
        connection = handle
        sqlite3_busy_timeout(handle, 1000)
    }

    deinit { sqlite3_close(connection) }

    func transaction<Result>(write: Bool = true, _ body: () throws -> Result) throws -> Result {
        try execute(write ? "BEGIN IMMEDIATE" : "BEGIN")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    func execute(_ sql: String) throws {
        try check(sqlite3_exec(connection, sql, nil, nil, nil))
    }

    func run(_ sql: String, _ values: [SQLiteValue] = [], row: (Row) throws -> Void = { _ in }) throws {
        var prepared: OpaquePointer?
        try check(sqlite3_prepare_v2(connection, sql, -1, &prepared, nil))
        guard let statement = prepared else { throw DatabaseError("Could not prepare chat history query.") }
        defer { sqlite3_finalize(statement) }

        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case .text(let value?):
                try value.withCString { bytes in
                    try check(sqlite3_bind_text64(statement, index, bytes, UInt64(value.utf8.count),
                                                  transient, UInt8(SQLITE_UTF8)))
                }
            case .text(nil):
                try check(sqlite3_bind_null(statement, index))
            case .integer(let value):
                try check(sqlite3_bind_int64(statement, index, Int64(value)))
            case .real(let value):
                try check(sqlite3_bind_double(statement, index, value))
            }
        }
        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            try row(Row(statement: statement))
            result = sqlite3_step(statement)
        }
        if result != SQLITE_DONE { try check(result) }
    }

    private func check(_ result: Int32) throws {
        guard result == SQLITE_OK else {
            throw DatabaseError(String(cString: sqlite3_errmsg(connection)))
        }
    }
}
