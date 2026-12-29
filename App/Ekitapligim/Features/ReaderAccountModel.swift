import Foundation
import Combine
import EkitapligimCore

@MainActor final class ReaderAccountModel: ObservableObject {
    @Published private(set) var page: ReaderAccountPageDTO?
    @Published private(set) var values = [String: String]()
    @Published private(set) var busy = false
    @Published private(set) var error: ReaderAccountError?
    @Published private(set) var notice: String?
    private let service: any ReaderAccountServing
    let owner: String
    let section: ReaderSetting

    init(service: any ReaderAccountServing, owner: String, section: ReaderSetting) {
        self.service = service
        self.owner = owner
        self.section = section
    }

    var dirty: Bool { page.map { values != $0.values } ?? false }

    func edit(_ key: String, _ value: String) {
        guard section.editable, !busy, values[key] != nil else { return }
        notice = nil
        values[key] = value
    }

    @discardableResult func load(_ number: Int = 1) async -> Bool {
        await run(.read(section, number), notice: nil)
    }

    func save() async -> Bool {
        guard dirty, let page else { return false }
        return await run(.save(page, values), notice: "saved")
    }

    func remove(_ item: ReaderAccountRowDTO) async -> Bool {
        guard let page, item.remove, section.removable else { return false }
        return await run(.remove(page, item.id), notice: "done")
    }

    private func run(_ operation: ReaderAccountOperation, notice: String?) async -> Bool {
        guard !busy else { return false }
        busy = true
        self.notice = nil
        error = nil
        defer { busy = false }
        do {
            let response = try await service.request(owner: owner, operation: operation)
            try Task.checkCancellation()
            page = response
            values = response.values
            self.notice = notice
            if case .remove = operation, response.page > 1, response.items.isEmpty, !response.more {
                do {
                    let previous = try await service.request(owner: owner, operation: .read(section, response.page - 1))
                    try Task.checkCancellation()
                    page = previous
                    values = previous.values
                } catch { self.error = .unavailable }
            }
            return true
        } catch is CancellationError { return false }
        catch {
            self.error = error as? ReaderAccountError ?? .unavailable
            return false
        }
    }
}
