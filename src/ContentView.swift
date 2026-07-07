import SwiftUI

private let accent = Color(red: 0.36, green: 0.85, blue: 0.68)

struct ContentView: View {
    @ObservedObject var model: ChecklistModel
    @StateObject private var schedule = ScheduleStore()
    @State private var editing = false
    @FocusState private var focusedItem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 1)
            sections
            footer
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .background(
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Color.white.opacity(0.6)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 22, x: 0, y: 10)
        .padding(14)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("💊").font(.system(size: 17))
            VStack(alignment: .leading, spacing: 0) {
                Text(editing ? "루틴 편집" : "오늘의 루틴")
                    .font(.system(size: 13, weight: .semibold))
                Text(editing ? "추가 · 수정 · 삭제" : prettyDate)
                    .font(.system(size: 10))
                    .foregroundStyle(.black)
            }
            Spacer()
            if !editing { progressRing }
        }
    }

    private var progressRing: some View {
        let ids = schedule.allItemIDs
        let total = ids.count
        let done = model.checked.intersection(ids).count
        let progress = total > 0 ? Double(done) / Double(total) : 0
        let complete = total > 0 && done >= total
        return ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.12), lineWidth: 3)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: progress)
            if complete {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
            } else {
                Text("\(done)/\(total)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.black)
            }
        }
        .frame(width: 32, height: 32)
    }

    // MARK: Sections

    private var sections: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(schedule.sections) { section in
                VStack(alignment: .leading, spacing: 7) {
                    Text(section.title)
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.black)
                    if editing {
                        ForEach(section.items) { item in editRow(item) }
                        addRow(section)
                    } else if section.items.isEmpty {
                        Text("—")
                            .font(.system(size: 13))
                            .foregroundStyle(.black.opacity(0.55))
                    } else {
                        ForEach(section.items) { item in row(item) }
                    }
                }
            }
        }
    }

    // 보기 모드 — 탭하면 체크 토글
    private func row(_ item: CheckItem) -> some View {
        let done = model.isChecked(item.id)
        return Button {
            model.toggle(item.id)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(done ? accent : Color.black.opacity(0.55))
                Text(item.text)
                    .font(.system(size: 13, weight: .medium))
                    .strikethrough(done, color: .black)
                    .foregroundStyle(done ? .black.opacity(0.45) : .black)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // 편집 모드 — 인라인 이름 수정 + 삭제
    private func editRow(_ item: CheckItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 10))
                .foregroundStyle(.black.opacity(0.4))
            TextField("항목 이름", text: textBinding(item))
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(.black)
                .focused($focusedItem, equals: item.id)
                .onSubmit { schedule.save() }
            Button {
                schedule.deleteItem(item.id)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.red.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }

    private func addRow(_ section: CheckSection) -> some View {
        Button {
            if let id = schedule.addItem(to: section.id) { focusedItem = id }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle").font(.system(size: 13))
                Text("항목 추가").font(.system(size: 12))
            }
            .foregroundStyle(accent)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func textBinding(_ item: CheckItem) -> Binding<String> {
        Binding(
            get: {
                schedule.sections.flatMap(\.items).first { $0.id == item.id }?.text ?? item.text
            },
            set: { schedule.updateItem(item.id, text: $0) }
        )
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if editing {
                Button {
                    schedule.commit()
                    focusedItem = nil
                    withAnimation(.easeInOut(duration: 0.15)) { editing = false }
                } label: {
                    Text("완료")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                Spacer()
            } else {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { editing = true }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil").font(.system(size: 10))
                        Text("편집").font(.system(size: 11))
                    }
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var prettyDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "M월 d일 (E)"
        return f.string(from: Date())
    }
}
