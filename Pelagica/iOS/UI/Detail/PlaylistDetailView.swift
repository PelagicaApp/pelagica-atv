//
//  PlaylistDetailView.swift
//  Pelagica
//

import JellyfinAPI
import SwiftUI

struct PlaylistDetailView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.horizontalSizeClass) private var sizeClass

    @StateObject private var model: PlaylistModel
    @State private var playlistCandidate: BaseItemDto?

    init(playlist: BaseItemDto) {
        _model = StateObject(wrappedValue: PlaylistModel(playlist: playlist))
    }

    var body: some View {
        List {
            Section {
                actions
                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            .listRowSeparator(.hidden)

            Section {
                if model.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                } else if model.entries.isEmpty, model.errorMessage == nil {
                    Text(i18n.t("library:no_items_title"))
                        .foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)
                }

                ForEach(model.entries) { entry in
                    row(entry)
                }
                .onMove { source, destination in
                    guard let index = source.first else { return }
                    model.move(from: index, to: destination > index ? destination - 1 : destination)
                }
                .onDelete { offsets in
                    guard let index = offsets.first else { return }
                    model.remove(model.entries[index])
                }
                .moveDisabled(model.isEditing)
                .deleteDisabled(model.isEditing)
            }
        }
        .listStyle(.plain)
        .navigationTitle(model.playlist.name ?? i18n.t("no_title"))
        .toolbar { EditButton() }
        .refreshable { await model.load() }
        .task {
            model.bind(appState: appState)
            await model.load()
        }
        .playerCover($model.playbackTarget)
        .onChange(of: model.playbackTarget == nil) { wasNilBefore, isNilNow in
            guard isNilNow, !wasNilBefore else { return }
            Task { await model.load() }
        }
        .addToPlaylistSheet($playlistCandidate) {
            Task { await model.load() }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button(action: model.play) {
                Label(i18n.t("item:play"), systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(.black)

            Button(action: model.shuffle) {
                Label(i18n.t("music:shuffle_now"), systemImage: "shuffle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .font(.headline)
        .controlSize(.large)
        .disabled(!model.canPlay)
    }

    private func row(_ entry: PlaylistEntry) -> some View {
        let item = entry.item
        return Button {
            model.play(entry)
        } label: {
            HStack(spacing: 12) {
                RemoteImage(url: ItemImages.url(ItemImages.landscape(item), client: appState.client, width: 480, height: 270))
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(width: 120 * CardMetrics.landscapeScale(sizeClass))
                    .overlay(alignment: .bottom) {
                        if let progress = item.playbackProgress {
                            ProgressView(value: progress).tint(.white).padding(6)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name ?? i18n.t("no_title"))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    Text(item.playlistDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                if item.userData?.isPlayed == true {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            NavigationLink(value: ItemDetailRoute(item: item)) {
                Label(item.name ?? i18n.t("no_title"), systemImage: "info.circle")
            }
            AddToPlaylistButton(item: item, candidate: $playlistCandidate)
            Button(role: .destructive) {
                model.remove(entry)
            } label: {
                Label(i18n.t("item:remove_from_playlist"), systemImage: "text.badge.minus")
            }
        }
    }
}
