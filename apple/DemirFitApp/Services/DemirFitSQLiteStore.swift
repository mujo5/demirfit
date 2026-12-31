import DemirFitCore
import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class DemirFitSQLiteStore {
    public static let shared = DemirFitSQLiteStore()

    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.demirfit.sqlite", qos: .utility)

    private init() {
        openAndMigrate()
    }

    private func databaseURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("DemirFitDB", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("demirfit.sqlite")
    }

    private func openAndMigrate() {
        let path = databaseURL().path
        guard sqlite3_open(path, &db) == SQLITE_OK else { return }

        exec("PRAGMA journal_mode=WAL;")
        exec("PRAGMA synchronous=NORMAL;")
        exec("""
        CREATE TABLE IF NOT EXISTS snapshots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at REAL NOT NULL,
            payload BLOB NOT NULL
        );
        """)
        exec("""
        CREATE TABLE IF NOT EXISTS workout_sessions (
            id TEXT PRIMARY KEY,
            started_at REAL NOT NULL,
            tonnage_kg REAL NOT NULL,
            payload TEXT NOT NULL
        );
        """)
        exec("""
        CREATE TABLE IF NOT EXISTS swim_sessions (
            id TEXT PRIMARY KEY,
            started_at REAL NOT NULL,
            distance_m INTEGER NOT NULL,
            payload TEXT NOT NULL
        );
        """)
        exec("""
        CREATE TABLE IF NOT EXISTS gym_checkins (
            id TEXT PRIMARY KEY,
            gym_id TEXT NOT NULL,
            checked_in_at REAL NOT NULL,
            payload TEXT NOT NULL
        );
        """)
    }

    private func exec(_ sql: String) {
        guard let db else { return }
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    public func saveSnapshotData(
        _ data: Data,
        sessions: [WorkoutSession],
        swimLogs: [SwimSessionLog],
        checkIns: [GymCheckIn]
    ) {
        queue.async { [weak self] in
            guard let self, let db = self.db else { return }
            let now = Date().timeIntervalSince1970
            self.exec("BEGIN TRANSACTION;")

            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "INSERT INTO snapshots (created_at, payload) VALUES (?, ?);", -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_double(stmt, 1, now)
                data.withUnsafeBytes { rawBuf in
                    if let base = rawBuf.baseAddress {
                        sqlite3_bind_blob(stmt, 2, base, Int32(data.count), SQLITE_TRANSIENT)
                    }
                }
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }

            // Keep latest 12 snapshots
            self.exec("DELETE FROM snapshots WHERE id NOT IN (SELECT id FROM snapshots ORDER BY id DESC LIMIT 12);")

            let encoder = JSONEncoder()
            for s in sessions.prefix(50) {
                guard let json = try? encoder.encode(s), let str = String(data: json, encoding: .utf8) else { continue }
                var sStmt: OpaquePointer?
                if sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO workout_sessions (id, started_at, tonnage_kg, payload) VALUES (?, ?, ?, ?);", -1, &sStmt, nil) == SQLITE_OK {
                    sqlite3_bind_text(sStmt, 1, s.id, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_double(sStmt, 2, s.startedAt.timeIntervalSince1970)
                    sqlite3_bind_double(sStmt, 3, s.totalTonnageKg)
                    sqlite3_bind_text(sStmt, 4, str, -1, SQLITE_TRANSIENT)
                    sqlite3_step(sStmt)
                    sqlite3_finalize(sStmt)
                }
            }

            for sw in swimLogs.prefix(50) {
                guard let json = try? encoder.encode(sw), let str = String(data: json, encoding: .utf8) else { continue }
                var swStmt: OpaquePointer?
                if sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO swim_sessions (id, started_at, distance_m, payload) VALUES (?, ?, ?, ?);", -1, &swStmt, nil) == SQLITE_OK {
                    sqlite3_bind_text(swStmt, 1, sw.id, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_double(swStmt, 2, sw.date.timeIntervalSince1970)
                    sqlite3_bind_int(swStmt, 3, Int32(sw.distanceMeters))
                    sqlite3_bind_text(swStmt, 4, str, -1, SQLITE_TRANSIENT)
                    sqlite3_step(swStmt)
                    sqlite3_finalize(swStmt)
                }
            }

            for ci in checkIns.prefix(100) {
                guard let json = try? encoder.encode(ci), let str = String(data: json, encoding: .utf8) else { continue }
                var cStmt: OpaquePointer?
                if sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO gym_checkins (id, gym_id, checked_in_at, payload) VALUES (?, ?, ?, ?);", -1, &cStmt, nil) == SQLITE_OK {
                    sqlite3_bind_text(cStmt, 1, ci.id, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_text(cStmt, 2, ci.gymId, -1, SQLITE_TRANSIENT)
                    sqlite3_bind_double(cStmt, 3, ci.checkedInAt.timeIntervalSince1970)
                    sqlite3_bind_text(cStmt, 4, str, -1, SQLITE_TRANSIENT)
                    sqlite3_step(cStmt)
                    sqlite3_finalize(cStmt)
                }
            }

            self.exec("COMMIT;")
        }
    }

    public func loadLatestSnapshotData() -> Data? {
        queue.sync {
            guard let db else { return nil }
            var stmt: OpaquePointer?
            defer { sqlite3_finalize(stmt) }
            guard sqlite3_prepare_v2(db, "SELECT payload FROM snapshots ORDER BY id DESC LIMIT 1;", -1, &stmt, nil) == SQLITE_OK,
                  sqlite3_step(stmt) == SQLITE_ROW,
                  let blob = sqlite3_column_blob(stmt, 0) else {
                return nil
            }
            let len = Int(sqlite3_column_bytes(stmt, 0))
            return Data(bytes: blob, count: len)
        }
    }
}
