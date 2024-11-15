//
//  PlayablesManager.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/19/24.
//

import Foundation
import MyUtilLib
import SetExpression

fileprivate let WORKING_PLAYLIST_NAME = "working"

/// A PlayablesManager manages & provides the list of playables that a PlayableView lists.
/// The PlayablesManager is kept separate from PlaylistManager, since different panels listen to their respective changes.
@available(macOS 10.15, *)
@available(iOS 17, *)
public class PlayablesManager: ObservableObject {
    public let allPlaylist: StaticPlaylist
    public private(set) var basePlaylist: Playlist
    public private(set) var startPlayable: Playable?
    
    private var workingPlaylist: DynamicPlaylist
    private var inEditMode: Bool?
    
    @available(iOS 17.0, *)
    public init (allPlaylist: StaticPlaylist, basePlaylist: Playlist) {
        self.allPlaylist = allPlaylist
        self.basePlaylist = basePlaylist
        self.inEditMode = false
        self.workingPlaylist = DynamicPlaylist (name: WORKING_PLAYLIST_NAME, basePlaylist: basePlaylist)
    }
    
    public func set (basePlaylist: Playlist, propagateChange: Bool = false) {
        if self.basePlaylist == basePlaylist {
            return
        }
        
        self.basePlaylist = basePlaylist
        self.workingPlaylist = DynamicPlaylist (name: WORKING_PLAYLIST_NAME, basePlaylist: basePlaylist)
        self.startPlayable = nil
        
        if propagateChange {
            objectWillChange.send ()
        }
    }
    
    public func set (startPlayable: Playable?) {
        self.startPlayable = startPlayable
    }
    
    public func basePlaylistIsStatic () -> Bool {
        return self.basePlaylist as? StaticPlaylist != nil
    }
    
    public func basePlaylistIsDynamic () -> Bool {
        return self.basePlaylist as? DynamicPlaylist != nil
    }

    public func setInEditMode (inEditMode: Bool) {
        if self.inEditMode != nil && self.inEditMode! == inEditMode {
            return  // Nothing to do
        }
        
        self.inEditMode = inEditMode
        if basePlaylistIsStatic () {
            self.workingPlaylist.setBasePlaylist (basePlaylist: inEditMode ? allPlaylist : basePlaylist)
        } else if self.basePlaylistIsDynamic () {
            let baseDynamicPlaylist = self.basePlaylist as? DynamicPlaylist
            self.workingPlaylist.setBasePlaylist (basePlaylist: inEditMode ? baseDynamicPlaylist?.basePlaylist : basePlaylist)
        }
        objectWillChange.send ()
    }
    
    private func updateSelectionIds () {
        guard let workingPlayables = self.workingPlaylist.getPlayables () else { return }
        
        var selectionId = 0
        for playable in workingPlayables {
            playable.selectionId = selectionId
            selectionId += 1
        }
    }
    
    public func getWorkingPlayables () -> [Playable] {
        return self.workingPlaylist.getPlayables () ?? [Playable] ()
    }
    
    public func getWorkingPlayables (filterText: String) -> [Playable] {
        if !filterText.isEqual (self.workingPlaylist.filterExpression) {
            self.workingPlaylist.setFilterExpression (filterExpression: filterText)
            updateSelectionIds ()
        }
        
        return getWorkingPlayables ()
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
        
    @available(iOS 17.0, *)
    public func sortWorkingPlayables (sortOrder: PlayableSortOrder, groupBy: GroupBy, propagateChange: Bool = false) {
        workingPlaylist.sortOrder = sortOrder
        workingPlaylist.groupBy = groupBy
        workingPlaylist.sort ()
        
        updateSelectionIds ()
        
        if propagateChange {
            objectWillChange.send ()
        }
    }
}
