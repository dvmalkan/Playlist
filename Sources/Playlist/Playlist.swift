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
public class Playlist: SetElement, Hashable, Identifiable {
    public private(set) var name: String

    public let id = UUID ()
    public let isReadOnly: Bool
    public var selectionId: Int?
    public var sortOrder: PlayableSortOrder?
    public var organizeBy: PlayableProperty?

    var playables: [Playable]?
    private(set) var playablesTimeStamp: Double?      // Set when playables is changed

    public init (name: String, isReadOnly: Bool = false, selectionId: Int? = nil, sortOrder: PlayableSortOrder? = nil, organizeBy: PlayableProperty? = nil, playables: [Playable]? = nil) {
        self.name = name
        self.isReadOnly = isReadOnly
        self.selectionId = selectionId
        self.sortOrder = sortOrder
        self.organizeBy = organizeBy
        self.playables = playables
    }
    
    public func setName (newName: String) {
        self.name = newName
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image? {
        return nil
    }
    
    public func getPlayables () -> [Playable]? {
        return self.playables
    }
    
    func updatePlayablesTimeStamp () {
        self.playablesTimeStamp = NSDate ().timeIntervalSince1970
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
    
    private func shuffle (organizeBy: PlayableProperty) -> [Playable]? {
        guard let playables = self.getPlayables () else {
            return nil  // Nothing to shuffle
        }
        
        let nilPropValue = "NIL"
        var organizedDict = [String: [Playable]] ()
        var uniqueProperties = [String] ()
        for playable in playables {
            let property = playable.playableItem.getProperty (property: organizeBy) ?? nilPropValue
            if organizedDict[property] == nil {
                uniqueProperties.append (property)
                
                var organizedPlayables = [Playable] ()
                organizedDict[property] = organizedPlayables
            }
            organizedDict[property]!.append (playable)
        }
        
        for (property, _) in organizedDict {
            organizedDict[property]!.shuffle ()
        }
        
        uniqueProperties.shuffle ()
        
        var shuffledPlayables = [Playable] ()
        for property in uniqueProperties {
            let organizedPlayables = organizedDict[property]
            for playable in organizedPlayables! {
                shuffledPlayables.append (playable)
            }
        }
        
        return shuffledPlayables
    }
    
    private func shufflePlayables () {
        guard let organizeBy = self.organizeBy else {
            self.playables?.shuffle ()
            return
        }
        
        switch organizeBy {
        case .Album:
            fallthrough
        case .Artist:
            fallthrough
        case .Composer:
            fallthrough
        case .Genre:
            fallthrough
        case .Year:
            self.playables = shuffle (organizeBy: organizeBy)
        default:
            self.playables?.shuffle ()
        }
    }
    
    public func sort () {
        guard let sortOrder = self.sortOrder else { return }
        guard let playables = self.getPlayables () else { return }
        
        switch sortOrder {
        case .Ascending:
            self.playables = playables.sorted { Playlist.comparePlayables (playable0: $0, playable1: $1, organizeBy: self.organizeBy) == ComparisonResult.orderedAscending }
        case .Descending:
            self.playables = playables.sorted { Playlist.comparePlayables (playable0: $0, playable1: $1, organizeBy: self.organizeBy) == ComparisonResult.orderedDescending }
        case .Shuffle:
            shufflePlayables ()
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
    
    @discardableResult
    public func getDuration () -> TimeInterval {
        guard let playables = playables else {
            return 0
        }
        
        var duration: TimeInterval = 0
        for playable in playables {
            duration = duration + playable.getDuration ()
        }
        
        return duration
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: Playlist, rhs: Playlist) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (id)
    }
}
