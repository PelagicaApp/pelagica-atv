//
//  PlaylistDetailView.swift
//  Pelagica
//

import JellyfinAPI
import SwiftUI

struct PlaylistDetailView: View {
    @EnvironmentObject private var appState: AppState

    @StateObject private var model: PlaylistModel
    @State private var playlistCandidate: BaseItemDto?
    @State private var detailRoute: ItemDetailRoute?

    init(playlist: BaseItemDto) {
        _model = StateObject(wrappedValue: PlaylistModel(playlist: playlist))
    }

    var body: some View {
        ZStack {
            PelagicaBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    header

                    if let errorMessage = model.errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }

                    if model.isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else if model.entries.isEmpty, model.errorMessage == nil {
                        Text(i18n.t("library:no_items_title"))
                            .foregroundStyle(.secondary)
                    }

                    LazyVStack(spacing: 24) {
                        ForEach(model.entries) { entry in
                            row(entry)
                        }
                    }
                    .focusSection()
                }
                .padding(60)
            }
        }
        .task {
            model.bind(appState: appState)
            await model.load()
        }
        .navigationDestination(item: $detailRoute) { route in
            ItemDetailView(item: route.item)
        }
        .addToPlaylistSheet($playlistCandidate) {
            Task { await model.load() }
        }
        .fullScreenCover(item: $model.playbackTarget) { target in
            VideoPlayerView(target: target)
                .ignoresSafeArea()
        }
        .onChange(of: model.playbackTarget == nil) { wasNilBefore, isNilNow in
            guard isNilNow, !wasNilBefore else { return }
            Task { await model.load() }
        }
    }

    private var header: some View {
        HStack(spacing: 24) {
            Text(model.playlist.name ?? i18n.t("no_title"))
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer()

            Button(action: model.play) {
                Label(i18n.t("item:play"), systemImage: "play.fill")
            }
            .buttonStyle(DetailActionButtonStyle(emphasis: .primary))

            Button(action: model.shuffle) {
                Label(i18n.t("music:shuffle_now"), systemImage: "shuffle")
            }
            .buttonStyle(DetailActionButtonStyle(emphasis: .secondary))
        }
        .disabled(!model.canPlay)
        .focusSection()
    }

    private func row(_ entry: PlaylistEntry) -> some View {
        let item = entry.item
        return Button {
            model.play(entry)
        } label: {
            HStack(spacing: 32) {
                thumbnail(item)

                VStack(alignment: .leading, spacing: 10) {
                    Text(item.name ?? i18n.t("no_title"))
                        .font(.system(size: 26, weight: .semibold))
                        .lineLimit(1)
                    Text(item.playlistDetail)
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if item.userData?.isPlayed == true {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .buttonStyle(.card)
        .contextMenu {
            Button {
                detailRoute = ItemDetailRoute(item: item)
            } label: {
                Label(item.name ?? i18n.t("no_title"), systemImage: "info.circle")
            }
            if model.canMove(entry, by: -1) {
                Button {
                    model.move(entry, by: -1)
                } label: {
                    Label(i18n.t("item:playlist_move_up"), systemImage: "arrow.up")
                }
            }
            if model.canMove(entry, by: 1) {
                Button {
                    model.move(entry, by: 1)
                } label: {
                    Label(i18n.t("item:playlist_move_down"), systemImage: "arrow.down")
                }
            }
            AddToPlaylistButton(item: item, candidate: $playlistCandidate)
            Button(role: .destructive) {
                model.remove(entry)
            } label: {
                Label(i18n.t("item:remove_from_playlist"), systemImage: "text.badge.minus")
            }
        }
    }

    private func thumbnail(_ item: BaseItemDto) -> some View {
        Color.white.opacity(0.06)
            .frame(width: 256, height: 144)
            .overlay {
                AsyncImage(url: ItemImages.url(ItemImages.landscape(item), client: appState.client, width: 512, height: 288)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let progress = item.playbackProgress {
                    ZStack(alignment: .leading) {
                        Color.black.opacity(0.4)
                        Color.white.frame(width: 256 * progress)
                    }
                    .frame(height: 5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
