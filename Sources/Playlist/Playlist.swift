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
public class Playlist: SetElement, Identifiable {
    public var name: String
    public let isReadOnly: Bool
    public let isPersistent: Bool
    public var selectionId: Int?

    public var sortOrder: PlayableSortOrder?
    public var organizeBy: PlayableProperty?

    fileprivate var playables: [Playable]?
    
    public init (name: String, isReadOnly: Bool = false, isPersistent: Bool = true, selectionId: Int? = nil, sortOrder: PlayableSortOrder? = nil, organizeBy: PlayableProperty? = nil, playables: [Playable]? = nil) {
        self.name = name
        self.isReadOnly = isReadOnly
        self.isPersistent = isPersistent
        self.selectionId = selectionId
        self.sortOrder = sortOrder
        self.organizeBy = organizeBy
        self.playables = playables
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image? {
        return nil
    }
    
    public func getPlayables () -> [Playable]? {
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
    
    public func sort () {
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
        if self.name.localizedStandardContains (operand) {
            return EvalResult.True("Matched \(self.name)")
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

public class StaticPlaylist: Playlist {
    
    public init (name: String, isReadOnly: Bool = false, isPersistent: Bool = true, playables: [Playable]? = nil) {
        super.init (name: name, isReadOnly: isReadOnly, isPersistent: isPersistent)
        
        self.playables = playables
    }
    
    public func getPlayableFor (playableName: String) -> Playable? {
        if self.playables == nil { return nil }
        
        for playable in self.playables! {
            if playable.name == playableName {
                return playable
            }
        }
        
        return nil
    }
    
    public func hasPlayable (playable: Playable) -> Bool {
        return getPlayableFor (playableName: playable.name) != nil
    }

    public func addPlayable (playable: Playable) {
        if hasPlayable(playable: playable) { return }
        
        if self.playables == nil {
            self.playables = [Playable] ()
        }
        
        self.playables!.append (playable)
    }
    
    public func removePlayable (playable: Playable) {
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
    
    @available(iOS 15, *)
    @available(macOS 12, *)
    public func loadMetadata () async {
        guard let playables = self.getPlayables () else { return }
        for playable in playables {
            await playable.playableItem.loadMetadata ()
        }
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getImage () -> Image {
        return Image (systemName: "music.note.list")
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return StaticPlaylist.getImage ()
    }
}

public class DynamicPlaylist: Playlist {
    private var basePlaylist: Playlist?
    private(set) var filterExpression: String?
    
    public init (name: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil) {
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
        
        super.init (name: name, isReadOnly: false)
    }
    
    public func setBasePlaylist (basePlaylist: Playlist?) {
        self.basePlaylist = basePlaylist
        self.playables = nil
    }
    
    public func setFilterExpression (filterExpression: String?) {
        self.filterExpression = filterExpression
        self.playables = nil
    }
    
    public override func getPlayables () -> [Playable]? {
        if self.playables == nil {
            updateCurrentPlayables ()
        }
        
        return self.playables
    }
    
    private func updateCurrentPlayables () {
        guard let basePlaylist = self.basePlaylist else { return }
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
    
    public func filter (playables: [Playable]?) -> [Playable]? {
        return nil
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getImage () -> Image {
        return Image (systemName: "camera.filters")
    }

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return DynamicPlaylist.getImage ()
    }
}
