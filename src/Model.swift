import Foundation

struct CheckItem: Identifiable, Hashable, Codable {
    let id: String
    var text: String

    init(id: String = UUID().uuidString, text: String) {
        self.id = id
        self.text = text
    }
}

struct CheckSection: Identifiable, Hashable, Codable {
    let id: String      // "morning" | "lunch" | "evening" (고정)
    var title: String
    var items: [CheckItem]
}

/// 편집 가능한 복약·영양제 스케줄. 로컬 JSON 에만 보관(외부 전송 없음).
/// 최초 실행 시 아래 기본 루틴을 seed 로 저장하고, 이후엔 사용자가 편집한 내용을 로드한다.
/// 스케줄 정본은 이제 이 저장소(schedule.json)다. schedule.md 는 초기 seed 문서.
final class ScheduleStore: ObservableObject {
    @Published private(set) var sections: [CheckSection]

    private let url: URL

    static let defaultSections: [CheckSection] = [
        CheckSection(id: "morning", title: "아침", items: [
            CheckItem(id: "m-egg", text: "계란"),
            CheckItem(id: "m-olive", text: "올리브유 캡슐"),
            CheckItem(id: "m-olive-pressed", text: "압착올리브유 캡슐"),
            CheckItem(id: "m-imvita", text: "아임비타"),
        ]),
        CheckSection(id: "lunch", title: "점심", items: []),
        CheckSection(id: "evening", title: "저녁", items: [
            CheckItem(id: "e-protein", text: "단백질바/쉐이크"),
            CheckItem(id: "e-probiotic", text: "유산균"),
        ]),
    ]

    init() {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CheckList", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("schedule.json")

        if let data = try? Data(contentsOf: url),
           let loaded = try? JSONDecoder().decode([CheckSection].self, from: data) {
            sections = loaded
        } else {
            sections = ScheduleStore.defaultSections
            save()
        }
    }

    var allItemIDs: Set<String> { Set(sections.flatMap { $0.items.map(\.id) }) }
    var totalCount: Int { sections.reduce(0) { $0 + $1.items.count } }

    /// 섹션에 빈 항목을 추가하고 그 id 를 돌려준다(편집 포커스용).
    func addItem(to sectionID: String) -> String? {
        guard let si = sections.firstIndex(where: { $0.id == sectionID }) else { return nil }
        let item = CheckItem(text: "")
        sections[si].items.append(item)
        return item.id
    }

    func updateItem(_ id: String, text: String) {
        for si in sections.indices {
            if let ii = sections[si].items.firstIndex(where: { $0.id == id }) {
                sections[si].items[ii].text = text
                return
            }
        }
    }

    func deleteItem(_ id: String) {
        for si in sections.indices {
            sections[si].items.removeAll { $0.id == id }
        }
        save()
    }

    /// 편집 종료 시 호출 — 빈 항목 제거 후 저장.
    func commit() {
        for si in sections.indices {
            sections[si].items.removeAll {
                $0.text.trimmingCharacters(in: .whitespaces).isEmpty
            }
        }
        save()
    }

    func save() {
        if let data = try? JSONEncoder().encode(sections) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// 하루 단위 체크 상태를 로컬 JSON 에 보관한다. 외부 전송 없음.
final class ChecklistModel: ObservableObject {
    @Published private(set) var today: String = ChecklistModel.todayKey()
    @Published private(set) var checked: Set<String> = []

    private var days: [String: [String]] = [:]
    private let url: URL

    init() {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CheckList", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("state.json")
        load()
        refreshToday()
    }

    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// 자정 지나 날짜가 바뀌면 오늘 상태를 다시 로드
    func refreshToday() {
        let key = ChecklistModel.todayKey()
        today = key
        checked = Set(days[key] ?? [])
    }

    func toggle(_ id: String) {
        if checked.contains(id) { checked.remove(id) } else { checked.insert(id) }
        persist()
    }

    func isChecked(_ id: String) -> Bool { checked.contains(id) }

    func resetToday() {
        checked = []
        persist()
    }

    private func persist() {
        days[today] = Array(checked)
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: url) else { return }
        days = (try? JSONDecoder().decode([String: [String]].self, from: data)) ?? [:]
    }

    private func save() {
        if days.count > 60 {
            let keep = Set(days.keys.sorted().suffix(60))
            days = days.filter { keep.contains($0.key) }
        }
        if let data = try? JSONEncoder().encode(days) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
