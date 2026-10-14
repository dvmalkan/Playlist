//
//  SmartPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//

import SwiftUI
import SetExpression

fileprivate let DEFAULT_IMAGE_NAME = "music.quarternote.3"

/// A smart playlist that is based on a base playlist and a filter expression.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class SmartPlaylist: Playlist {
    public private(set) var basePlaylist: Playlist?
    public private(set) var filterExpression: String?
    
    // Property Set that this Playlist's Playables have been matched against. Generated from MatchDetails.
    private var matchProperties: Set<PlayableProperty>
    // The list of propertyNames that can be discerned by examining the filterExpression. These are then added into matchProperties.
    private var expressionPropertyNames: [String]
    
    // Set this to true, if a matchProperty value changes or basePlaylist changes
    private var needsRefresh: Bool
    
    // The basePlaylist and filterExpression parameers are optional because ..
    // when loading from a database, a SmartPlaylist is first created without these properties, and then they are set later.
    public init (name: String, description: String, basePlaylist: Playlist? = nil, filterExpression: String? = nil, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true) throws {
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
        self.matchProperties = []
        self.expressionPropertyNames = []
        self.needsRefresh = true
        
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted)
        
        NotificationCenter.default.addObserver (self, selector: #selector (self.handlePlaylistChange), name: .playlistChange, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .playlistChange, object: nil)
    }

    @objc func handlePlaylistChange (notification: NSNotification) {
        if needsRefresh { return }
        
        if let playlist: Playlist = notification.object as? Playlist {
            if playlist == self.basePlaylist {
                self.needsRefresh = true
                NotificationCenter.default.post (name: .playlistChange, object: self)
            }
        }
    }
        
    // TBD: Check for circular dependency
    public func set (basePlaylist: Playlist?) {
        self.basePlaylist = basePlaylist
        self.playables = nil
    }
    
    public func set (filterExpression: String?) {
        self.filterExpression = filterExpression
        self.playables = nil
    }
    
    public override func getPlayables () -> [Playable]? {
        let basePlaylist = self.basePlaylist
        let baseTimeStamp = basePlaylist?.playablesTimeStamp
        if self.playables == nil || self.playablesTimeStamp == nil || (baseTimeStamp != nil && self.playablesTimeStamp! < baseTimeStamp! || needsRefresh) {
            updatePlayables ()
            updatePlayablesTimeStamp ()
            updateMatchProperties ()
            needsRefresh = false
        }
        
        return self.playables
    }
    
    private func updatePlayables () {
        guard let basePlaylist = self.basePlaylist else { return }
        guard let basePlayables = basePlaylist.getPlayables () else { return }
        
        self.playables = basePlayables.map { return $0 }
        guard let playables = self.playables else { return }
        
        guard let filterExpression = filterExpression else { return }
        
        let propertyDefinitions = PlayableProperty.getPlayablePropertyDefinitions ()
        let processor = SetExpressionProcessor (inputExpression: filterExpression, propertyDefinitions: propertyDefinitions)

        self.playables = playables.filter {
            let (result, matchDetails) = try! processor.evaluate (setElement: $0)
            let matchDetails0 = $0.getMatchDetails (playlistKey: self.key)
            $0.set (playlistKey: self.key, matchDetails: MatchDetails.Combine (matchDetails0, matchDetails, preferSecond: true))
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
            let matchDetails = playable.getMatchDetails (playlistKey: self.key)
            if let matchPropertyStrings = matchDetails?.properties {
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
    
    public func reactToPropertyValueChange (playableProperties: [PlayableProperty]) {
        if self.needsRefresh { return }
        
        outerLoop: for playableProperty in playableProperties {
            for matchProperty in matchProperties {
                if playableProperty == matchProperty {
                    self.needsRefresh = true
                    break outerLoop
                }
            }
        }
        
    }
    
    // SetElement::evaluateAtomicOperand
    public override func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        if let baseName = basePlaylist?.name,
           baseName.localizedStandardContains (operand) {
            return OperandEvalResult.True (MatchDetails (details: "Matched base playlist \(baseName)"))
        }
        return super.evaluateAtomicOperand (operand: operand)
    }

    public static func getDefaultImage () -> Image {
        return Image (systemName: DEFAULT_IMAGE_NAME)
    }
    
#if os(iOS)
    public static func getDefaultUIImage () -> UIImage? {
        return UIImage (systemName: DEFAULT_IMAGE_NAME)
    }
#endif
} // SmartPlaylist

@available(macOS 13.0, *)
@available(iOS 16.0, *)
class PersistentSmartPlaylist: SmartPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, name: String, description: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description)
    }
    
    // Initializer when creating a new smart playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist, filterExpression: String) throws {
        self.playlistDb = playlistDb
        
        try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
        
        guard let basePlaylistId = basePlaylist.persistentID else {
            throw ErrorPlaylist.CreateError ("Base playlist must have a persistent ID.")
        }
        
        let persistentID = try playlistDb.saveSmartPlaylist (dbKey: name, basePlaylistRowId: basePlaylistId, filterExpression: filterExpression)
        self.set (persistentID: persistentID)
        
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
        self.set (createTime: createTime)
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renameLocalPlaylist (key: oldName, newName: newName)
    }
    
    override public func set (filterExpression: String?) {
        super.set (filterExpression: filterExpression)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.updateSmartPlaylistFilterExpression (dbKey: dbKey, filterExpression: filterExpression)
    }
    
    // Call super's setFilterExpression rather than this one, to avoid saving the filter expression back into the database.
    func setFilterExpressionOnLoad (filterExpression: String?) {
        super.set (filterExpression: filterExpression)
    }
        
    // Call super's setBasePlaylist rather than this one, to avoid saving the playlist back into the database.
    func setBasePlaylistOnLoad (basePlaylist: Playlist?) {
        super.set( basePlaylist: basePlaylist)
    }
} // PersistentSmartPlaylist
