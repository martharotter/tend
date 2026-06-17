import SwiftData

// Add new schema versions to `schemas` in ascending order.
// Add a MigrationStage for each V(n) → V(n+1) step to `stages`.
// See "How to change the schema" in CLAUDE.md.
enum TendMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [TendSchemaV1.self, TendSchemaV2.self, TendSchemaV3.self, TendSchemaV4.self, TendSchemaV5.self]
    }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: TendSchemaV1.self, toVersion: TendSchemaV2.self),
            .lightweight(fromVersion: TendSchemaV2.self, toVersion: TendSchemaV3.self),
            .lightweight(fromVersion: TendSchemaV3.self, toVersion: TendSchemaV4.self),
            .lightweight(fromVersion: TendSchemaV4.self, toVersion: TendSchemaV5.self),
        ]
    }
}
