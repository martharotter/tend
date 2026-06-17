import Foundation
import SwiftData

struct StarterProductEntry: Decodable {
    let name: String
    let category: ProductCategory
    let form: ProductForm?
    let dilutionNotes: String?
    let dosageNotes: String?
    let purchasedFrom: String?
    let notes: String?
}

enum StarterProductsService {
    static var all: [StarterProductEntry] {
        guard let url = Bundle.main.url(forResource: "StarterProducts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([StarterProductEntry].self, from: data)
        else { return [] }
        return entries
    }

    // Returns the count of newly created products; skips any whose name already
    // exists in the store (case-insensitive match).
    @discardableResult
    static func importSelected(
        _ entries: [StarterProductEntry],
        existingNames: Set<String>,
        into context: ModelContext
    ) -> Int {
        var count = 0
        for entry in entries {
            guard !existingNames.contains(entry.name.lowercased()) else { continue }
            let product = Product(name: entry.name, category: entry.category)
            product.form = entry.form
            product.dilutionNotes = entry.dilutionNotes
            product.dosageNotes = entry.dosageNotes
            product.purchasedFrom = entry.purchasedFrom
            product.notes = entry.notes
            context.insert(product)
            count += 1
        }
        return count
    }
}
