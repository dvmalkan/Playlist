//
//  Playlist.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import Foundation
import SwiftUI
import SetExpression

/// Base class. A Playlist has a name and an array of Playable instances. There are two types of Playlists.
/// The first is a traditional Playlist which is a static array of 0 or more Playables.
/// The second is a dynamic Playlist which is specified by a Filter (SetExpression) which on evaluation generates an array of 0 or more Playables.
///  Each of these two types of Playlists can be saved on disk. The base class by itself cannot be saved on disk.
@available(macOS 10.15, *)
@available(iOS 15, *)
public class Playlist: SetElement, Identifiable {
    var name: String
    let isReadOnly: Bool
    var selectionId: Int?

    var sortOrder: SortOrder?
    var organizeBy: PlayableProperty?

    fileprivate var playables: [Playable]?

    init (name: String, isReadOnly: Bool) {
        self.name = name
        self.isReadOnly = isReadOnly
    }
    
    init (name: String) {
        self.name = name
        self.isReadOnly = false
    }
        
    @available(macOS 11.0, *)
    func getImage () -> Image? {
        return nil
    }
    
    func getPlayables () -> [Playable]? {
        return playables
    }
    
    private static func comparePlayables (playable0: Playable, playable1: Playable, organizeBy: PlayableProperty?) -> ComparisonResult {
        let propValue0 = (organizeBy != nil) ? playable0.playableItem.getProperty (property: organizeBy!) : nil
        let propValue1 = (organizeBy != nil) ? playable1.playableItem.getProperty (property: organizeBy!) : nil
        
        var compare = ComparisonResult.orderedSame
        if propValue0 == nil {
            if propValue1 == nil {
                compare = ComparisonResult.orderedSame
            } else {
                compare = ComparisonResult.orderedAscending
            }
        }
        else if propValue1 == nil { compare = ComparisonResult.orderedDescending }
        else { compare = propValue0!.localizedCaseInsensitiveCompare (propValue1!) }
        
        if compare == ComparisonResult.orderedSame {
            compare = playable0.name.localizedCaseInsensitiveCompare (playable1.name)
        }
        
        return compare
    }
    
    func sort () {
        guard let sortOrder = self.sortOrder else { return }
        guard let playables = self.getPlayables () else { return }
        
        switch sortOrder {
        case .Ascending:
            self.playables = playables.sorted { Playlist.comparePlayables (playable0: $0, playable1: $1, organizeBy: organizeBy) == ComparisonResult.orderedAscending }
        case .Descending:
            self.playables = playables.sorted { Playlist.comparePlayables (playable0: $0, playable1: $1, organizeBy: organizeBy) == ComparisonResult.orderedDescending }
        case .Shuffle:
            self.playables?.shuffle ()
        }
    }
    
    public func evaluateAtomicOperand (operand: String) -> EvalResult {
        if name.localizedStandardContains (operand) {
            return EvalResult.True("Matched \(name)")
        }
        return EvalResult.False
    }

    public func evaluateRangeOperand (from: Int, to: Int) -> EvalResult {
        return EvalResult.False
    }
    
    public func evaluatePropertyAtomicOperand (property: String, value: String) -> EvalResult {
        return EvalResult.False
    }
}

@available(macOS 10.15, *)
@available(iOS 15, *)
public class StaticPlaylist: Playlist {
    override init (name: String) {
        super.init (name: name)
    }
    
    init (name: String, isReadOnly: Bool, playables: [Playable]) {
        super.init (name: name, isReadOnly: isReadOnly)
        
        self.playables = playables
    }
    
    func hasPlayable (playable: Playable) -> Bool {
        if self.playables == nil { return false }
        
        for currentPlayable in self.playables! {
            if currentPlayable.name == playable.name {
                return true
            }
        }
        return false
    }
    
    func addPlayable (playable: Playable) {
        if hasPlayable(playable: playable) { return }
        
        if self.playables == nil {
            self.playables = [Playable] ()
        }
        
        self.playables!.append (playable)
    }
    
    func removePlayable (playable: Playable) {
        if self.playables == nil {
            return
        }
        
        for index in 0..<self.playables!.count {
            if playables![index].name == playable.name {
                playables!.remove (at: index)
                return
            }
        }
        
    }
    
    @available(macOS 12, *)
    func loadMetadata () async {
        guard let playables = self.getPlayables () else { return }
        for playable in playables {
            await playable.playableItem.loadMetadata ()
        }
    }
    
    @available(macOS 11.0, *)
    static func getImage () -> Image {
        return Image (systemName: "music.note.list")
    }
    
    @available(macOS 11.0, *)
    override func getImage () -> Image? {
        return StaticPlaylist.getImage ()
    }
}

@available(macOS 10.15, *)
@available(iOS 15.0, *)
public class DynamicPlaylist: Playlist {
    private var basePlaylist: Playlist
    private(set) var filterExpression: String?
    
    init (name: String, basePlaylist: Playlist) {
        self.basePlaylist = basePlaylist
        
        super.init (name: name)
    }
    
    init (name: String, basePlaylist: Playlist, filterExpression: String?) {
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
        
        super.init (name: name)
    }
    
    func setBasePlaylist (basePlaylist: Playlist) {
        self.basePlaylist = basePlaylist
        self.playables = nil
    }
    
    func setFilterExpression (filterExpression: String?) {
        self.filterExpression = filterExpression
        self.playables = nil
    }
    
    override func getPlayables () -> [Playable]? {
        if self.playables == nil {
            updateCurrentPlayables ()
        }
        
        return self.playables
    }
    
    private func updateCurrentPlayables () {
        guard let basePlayables = basePlaylist.getPlayables () else { return }
        if filterExpression == nil {
            self.playables = basePlayables
            return
        }
        
        guard let filterExpression = filterExpression else { return }
        let processor = SetExpressionProcessor (inputExpression: filterExpression)

        self.playables = basePlayables.filter {
            let (result, message) = try! processor.evaluate (setElement: $0)
            $0.filterMessage = message
            return result
        }
    }
    
    func filter (playables: [Playable]?) -> [Playable]? {
        return nil
    }
    
    @available(macOS 11.0, *)
    static func getImage () -> Image {
        return Image (systemName: "camera.filters")
    }

    @available(macOS 11.0, *)
    override func getImage () -> Image? {
        return DynamicPlaylist.getImage ()
    }
}
