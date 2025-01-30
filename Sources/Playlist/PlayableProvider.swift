//
//  PlayableProvider.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/23/24.
//

protocol PlayableProvider {
    @available(macOS 10.15, *)
    @available(iOS 13.0, *)
    func getPlayableFor (playableName: String) -> Playable?
}
