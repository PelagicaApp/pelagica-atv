//
//  PlaybackProgress.swift
//  Pelagica
//

import JellyfinAPI

extension BaseItemDto {
    var playbackProgress: Double? {
        guard
            let runtime = runTimeTicks, runtime > 0,
            let position = userData?.playbackPositionTicks, position > 0
        else { return nil }
        return min(max(Double(position) / Double(runtime), 0), 1)
    }
}
