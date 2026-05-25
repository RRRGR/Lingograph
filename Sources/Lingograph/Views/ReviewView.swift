import SwiftUI

public struct ReviewView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingBack = false
    @State private var selectedView = ReviewViewMode.due

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("表示", selection: $selectedView) {
                    ForEach(ReviewViewMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedView == .all {
                    CardListView(cards: store.cards) { offsets in
                        let ids = Set(offsets.map { store.cards[$0].id })
                        store.deleteCards(withIDs: ids)
                    }
                } else if let card = store.dueCards.first {
                    VStack(spacing: 16) {
                        Text(showingBack ? card.back : card.front)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 180)
                            .padding()
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        if showingBack {
                            HStack {
                                ForEach(ReviewRating.allCases) { rating in
                                    Button(rating.rawValue.capitalized) {
                                        store.review(card: card, rating: rating)
                                        showingBack = false
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        } else {
                            Button {
                                showingBack = true
                            } label: {
                                Label("答えを見る", systemImage: "eye")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding()
                } else {
                    ContentUnavailableView(
                        "復習はありません",
                        systemImage: "checkmark.circle",
                        description: Text("カード化した内容は「全カード」で確認できます。")
                    )
                }
            }
            .navigationTitle("Review")
        }
    }
}

private enum ReviewViewMode: String, CaseIterable, Identifiable {
    case due
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .due: "復習"
        case .all: "全カード"
        }
    }
}

private struct CardListView: View {
    var cards: [Card]
    var deleteCards: (IndexSet) -> Void

    var body: some View {
        if cards.isEmpty {
            ContentUnavailableView("カードがありません", systemImage: "rectangle.stack")
        } else {
            List {
                ForEach(cards) { card in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(card.front)
                                .font(.headline)
                            Spacer()
                            Text(card.language.displayNameJa)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(card.back)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                }
                .onDelete(perform: deleteCards)
            }
            .cardListEditToolbar()
        }
    }
}

private extension View {
    @ViewBuilder
    func cardListEditToolbar() -> some View {
        #if os(iOS)
        self.toolbar {
            EditButton()
        }
        #else
        self
        #endif
    }
}
