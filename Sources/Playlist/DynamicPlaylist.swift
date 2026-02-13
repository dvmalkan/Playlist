//
//  DynamicPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//

import SwiftUI
import SetExpression

/// A dynamic playlist that is based on a base playlist and a filter expression.
@available(macOS 11.0, *)
@available(iOS 15.0, *)
public class DynamicPlaylist: Playlist {
    public private(set) var basePlaylist: Playlist?
    public private(set) var filterExpression: String?
    
    // Property Set that this Playlist's Playables have been matched against. Generated from MatchDetails.
    private var matchProperties: Set<PlayableProperty>
    // The list of propertyNames that can be discerned by examining the filterExpression. These are then added into matchProperties.
    private var expressionPropertyNames: [String]
    
    // Set this to true, if a matchProperty value changes
    private var refreshRequiredDueToChangeInMatchProperty: Bool
    
    // The basePlaylist and filterExpression parameers are optional because ..
    // when loading from a database, a DynamicPlaylist is first created without these properties, and then they are set later.
    public init (name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true) throws {
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
        self.matchProperties = []
        self.expressionPropertyNames = []
        self.refreshRequiredDueToChangeInMatchProperty = false
        
        try super.init (name: name, description: description, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted)
    }
    
    // TBD: Check for circular dependency
    public func setBasePlaylist (basePlaylist: Playlist?) {
        self.basePlaylist = basePlaylist
        self.playables = nil
    }
    
    public func setFilterExpression (filterExpression: String?) {
        self.filterExpression = filterExpression
        self.playables = nil
    }
    
    public override func getPlayables () -> [Playable]? {
        print ("Getting Playables for \(self.name)")
        let basePlaylist = self.basePlaylist
        let baseTimeStamp = basePlaylist?.playablesTimeStamp
        if self.playables == nil || self.playablesTimeStamp == nil || (baseTimeStamp != nil && self.playablesTimeStamp! < baseTimeStamp! || refreshRequiredDueToChangeInMatchProperty) {
            updatePlayables ()
            updatePlayablesTimeStamp ()
            updateMatchProperties ()
            refreshRequiredDueToChangeInMatchProperty = false
        }
        
        return self.playables
    }
    
    private func updatePlayables () {
        guard let basePlaylist = self.basePlaylist else { return }
        guard let basePlayables = basePlaylist.getPlayables () else { return }
        
        // Shallow copy basePlayables into playables.
        self.playables = basePlayables.map { return Playable (playable: $0) }
        guard let playables = self.playables else { return }
        
        guard let filterExpression = filterExpression else { return }
        let processor = SetExpressionProcessor (inputExpression: filterExpression)

        self.playables = playables.filter {
            let (result, matchDetails) = try! processor.evaluate (setElement: $0)
            $0.matchDetails = MatchDetails.Combine ($0.matchDetails, matchDetails, preferSecond: true)
            return result
        }
        self.expressionPropertyNames = processor.getPropertyNamesFromExpression ()
    }
    
    private func updateMatchProperties () {
        guard let playables else { return }
        
        self.matchProperties = []
        
        let playableProperties = PlayableProperty.getAllForPropertySetExpression ()
        for propertyName in self.expressionPropertyNames {
            for playableProperty in playableProperties {
                let comparisonResult = playableProperty.rawValue.localizedCaseInsensitiveCompare (propertyName)
                if comparisonResult != ComparisonResult.orderedSame { continue }
                
                self.matchProperties.insert (playableProperty)
                break
                }
        }
        
        for playable in playables {
            if let matchPropertyStrings = playable.matchDetails?.properties {
                var matchProperties: Set<PlayableProperty> = []
                for matchPropertyString in matchPropertyStrings {
                    if let playableProperty = PlayableProperty (rawValue: matchPropertyString) {
                        matchProperties.insert (playableProperty)
                    }
                }
                self.matchProperties = self.matchProperties.union (matchProperties)
            }
        }
    }
    
    func reactToPropertyValueChange (playableProperties: [PlayableProperty]) {
        if self.refreshRequiredDueToChangeInMatchProperty { return }
        
        outerLoop: for playableProperty in playableProperties {
            for matchProperty in matchProperties {
                if playableProperty == matchProperty {
                    self.refreshRequiredDueToChangeInMatchProperty = true
                    break outerLoop
                }
            }
        }
        
    }
    
    public func filter (playables: [Playable]?) -> [Playable]? {
        return nil
    }
    
    // SetElement::evaluateAtomicOperand
    public override func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        if let baseName = basePlaylist?.name,
           baseName.localizedStandardContains (operand) {
            return OperandEvalResult.True (MatchDetails (details: "Matched base playlist \(baseName)"))
        }
        return super.evaluateAtomicOperand (operand: operand)
    }

    public static func getDynamicImage () -> Image {
        return Image (systemName: "music.quarternote.3")
    }
    
#if os(iOS)
    public static func getDynamicUIImage () -> UIImage? {
        return UIImage (systemName: "music.quarternote.3")
    }
#endif

    public override func getDefaultImage () -> Image? {
        return DynamicPlaylist.getDynamicImage ()
    }

#if os(iOS)
    public override func getDefaultUIImage () -> UIImage? {
        return DynamicPlaylist.getDynamicUIImage ()
    }
#endif
}

@available(macOS 10.15, *)
@available(iOS 15.0, *)
class PersistentDynamicPlaylist: DynamicPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, name: String, description: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description)
    }
    
    // Initializer when creating a new dynamic playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist, filterExpression: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        guard let basePlaylistId = basePlaylist.persistentID else {
            throw ErrorPlaylistCreate.InvalidBasePlaylist ("Base playlist must have a persistent ID.")
        }
        
        let persistentID = try playlistDb.saveDynamicPlaylist (dbKey: name, basePlaylistId: basePlaylistId, filterExpression: filterExpression)
        self.set (persistentID: persistentID)
        
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
        self.set (createTime: createTime)
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renameLocalPlaylist (key: oldName, newName: newName)
    }
    
    override public func setFilterExpression (filterExpression: String?) {
        super.setFilterExpression (filterExpression: filterExpression)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.updateDynamicPlaylistFilterExpression (dbKey: dbKey, filterExpression: filterExpression)
    }
    
    // Call super's setFilterExpression rather than this one, to avoid saving the filter expression back into the database.
    func setFilterExpressionOnLoad (filterExpression: String?) {
        super.setFilterExpression (filterExpression: filterExpression)
    }
        
    // Call super's setBasePlaylist rather than this one, to avoid saving the playlist back into the database.
    func setBasePlaylistOnLoad (basePlaylist: Playlist?) {
        super.setBasePlaylist( basePlaylist: basePlaylist)
    }
}
