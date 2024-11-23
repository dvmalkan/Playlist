//
//  PlayablesManager.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/19/24.
//

import Foundation
import MyUtilLib
import SetExpression
import MediaPlayer

fileprivate let CURRENT_PLAYLIST_NAME = "current"

/// A PlayablesManager manages & provides the list of playables that a PlayableView lists.
/// The PlayablesManager is kept separate from PlaylistManager, since different panels listen to their respective changes.
@available(macOS 10.15, *)
@available(iOS 17, *)
public class PlayablesManager: ObservableObject {
    public let allPlaylist: StaticPlaylist
    public private(set) var basePlaylist: Playlist
    private let settings: PlaylistSettings
    
    private var currentPlaylist: DynamicPlaylist
    
    @Published public var currentPlayable: Playable?
    @Published public var isPlaying: Bool
    public private(set) var previousPlayable: Playable?

    private var playableViewObserver: PlayableViewObserver?
    
    private var inEditMode: Bool?

    @available(iOS 17.0, *)
    public init (allPlaylist: StaticPlaylist, basePlaylist: Playlist, settings: PlaylistSettings) {
        self.allPlaylist = allPlaylist
        self.basePlaylist = basePlaylist
        self.settings = settings
        
        self.inEditMode = false
        self.currentPlaylist = DynamicPlaylist (name: CURRENT_PLAYLIST_NAME, basePlaylist: basePlaylist)
        self.isPlaying = false
        playableViewObserver = PlayableViewObserver (playablesManager: self)
    }
    
    public func set (basePlaylist: Playlist, propagateChange: Bool = false) {
        if self.basePlaylist == basePlaylist {
            return
        }
        
        self.basePlaylist = basePlaylist
        self.currentPlaylist = DynamicPlaylist (name: CURRENT_PLAYLIST_NAME, basePlaylist: basePlaylist)
        self.currentPlayable = nil
        
        if propagateChange {
            objectWillChange.send ()
        }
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
            self.currentPlaylist.setBasePlaylist (basePlaylist: inEditMode ? allPlaylist : basePlaylist)
        } else if self.basePlaylistIsDynamic () {
            let baseDynamicPlaylist = self.basePlaylist as? DynamicPlaylist
            self.currentPlaylist.setBasePlaylist (basePlaylist: inEditMode ? baseDynamicPlaylist?.basePlaylist : basePlaylist)
        }
        objectWillChange.send ()
    }
    
    private func updateSelectionIds () {
        guard let currentPlayables = self.currentPlaylist.getPlayables () else { return }
        
        var selectionId = 0
        for playable in currentPlayables {
            playable.selectionId = selectionId
            selectionId += 1
        }
    }
    
    public func getCurrentPlayables () -> [Playable] {
        return self.currentPlaylist.getPlayables () ?? [Playable] ()
    }
    
    public func getCurrentPlayables (filterText: String) -> [Playable] {
        if !filterText.isEqual (self.currentPlaylist.filterExpression) {
            self.currentPlaylist.setFilterExpression (filterExpression: filterText)
            updateSelectionIds ()
        }
        
        return getCurrentPlayables ()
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
    public func sortCurrentPlayables (sortOrder: PlayableSortOrder? = nil, groupBy: GroupBy? = nil, propagateChange: Bool = false) {
        if sortOrder != nil {
            currentPlaylist.sortOrder = sortOrder!
        }
        if groupBy != nil {
            currentPlaylist.groupBy = groupBy!
        }
        currentPlaylist.sort ()
        
        updateSelectionIds ()
        
        if propagateChange {
            objectWillChange.send ()
        }
    }
    
    private func updateIsPlaying () {
        self.isPlaying = self.currentPlayable != nil && self.currentPlayable!.isPlaying ()
    }
    
    public func play (fromStart: Bool) {
        guard let currentPlayable = self.currentPlayable else { return }
        
        if self.isPlaying && currentPlayable != previousPlayable {
            previousPlayable!.stop ()
        }
        if fromStart {
            currentPlayable.playAt (atTime: 0.0)
        }
            
        currentPlayable.play ()
        
        updateIsPlaying ()
        if self.previousPlayable != self.currentPlayable {
            updateNowPlayingInfo ()
            self.previousPlayable = self.currentPlayable
        }
        currentPlayable.addObserver (observer: playableViewObserver!)
    }
    
    public func pause () {
        if currentPlayable != nil {
            currentPlayable!.pause ()
            updateIsPlaying ()
        }
    }
    private func setAndPlay (newSelection: Playable) {
        let selection = self.currentPlayable
        if newSelection != selection {
            if nil != selection {
                selection!.removeObserver (observer: playableViewObserver!)
            }
            
            self.currentPlayable = newSelection
            play (fromStart: true)

            self.settings.set (lastPlayable: selection)
        } else {    // Else condition is true when a Playlist has only one Playable
            // In this case, we directly re-play the selection, since the List's
            // OnChange(selection) condition will not be triggered.
            play (fromStart: true)
        }
    }
    
    // Returns the next (or previous) Id in 'Int'. The 'Bool' value represents
    // if recircling back to the top (or bottom)
    private func getNextOrPreviousId (currentId: Int, count: Int, playNext: Bool) -> (Int, Bool) {
        var newId = playNext ? currentId + 1 : currentId - 1
        
        var recircle = false
        if playNext {
            if newId >= count {
                newId = 0
                recircle = true
            }
        } else {
            if newId < 0 {
                newId = count - 1
                recircle = true
            }
        }
        
        return (newId, recircle)
    }
    
    private func playNextOrPrevious (playNext: Bool) {
        if self.currentPlayable == nil {
            debugPrint ("Current Playable is nil")
            return
        }
        
        let playables = self.getCurrentPlayables ()
        let count = playables.count
        if count <= 0 { return }
        
        let (newId, _) = getNextOrPreviousId (currentId: currentPlayable!.selectionId, count: count, playNext: playNext)
        setAndPlay (newSelection: playables[newId])
    }
    
    public func playNext () {
        playNextOrPrevious (playNext: true)
    }

    public func playPrevious () {
        playNextOrPrevious (playNext: false)
    }
    
    // Returns the next (or previous) Group Id in 'Int'. The 'Bool' value represents if
    // recircling back to the top (or bottom).
    private func getNextOrPreviousGroupId (currentId: Int, playables: [Playable], groupBy: GroupBy, playNext: Bool) -> (Int, Bool) {
        
        let property = groupBy.getPlayableProperty ()
        let currentPropValue = playables[currentId].playableItem.getProperty (property: property)

        var newId = currentId
        var recircle = false
        while true {
            (newId, recircle) = getNextOrPreviousId (currentId: newId, count: playables.count, playNext: playNext)
            if recircle { return (newId, recircle) }
            
            let newPropValue = playables[newId].playableItem.getProperty (property: property)
            
            if currentPropValue == nil && newPropValue == nil { continue }
            if currentPropValue == nil || newPropValue == nil { break }
            
            let compare = currentPropValue!.localizedCaseInsensitiveCompare (newPropValue!)
            if compare == ComparisonResult.orderedSame { continue }
            
            break
        }
        return (newId, false)
    }
    
    private func getTopGroupId (currentId: Int, playables: [Playable], groupBy: GroupBy) -> Int {
        
        let property = groupBy.getPlayableProperty ()
        let currentPropValue = playables[currentId].playableItem.getProperty (property: property)

        var prevId = currentId
        var newId = currentId
        var recircle = false
        while true {
            (newId, recircle) = getNextOrPreviousId (currentId: prevId, count: playables.count, playNext: false)
            if recircle { return prevId }
            
            let newPropValue = playables[newId].playableItem.getProperty (property: property)
            
            if currentPropValue == nil && newPropValue == nil {
                prevId = newId
                continue
            }
            if currentPropValue == nil || newPropValue == nil { break }
            
            let compare = currentPropValue!.localizedCaseInsensitiveCompare (newPropValue!)
            if compare == ComparisonResult.orderedSame {
                prevId = newId
                continue
            }
            
            break
        }
        return prevId
    }

    private func playNextOrPreviousGroup (playNext: Bool, groupByModel: GroupByModel) {
        if currentPlayable == nil {
            debugPrint ("Current Playable is nil")
            return
        }
        
        let playables = self.getCurrentPlayables ()
        let count = playables.count
        if count <= 0 { return }
        
        let (newId, _) = getNextOrPreviousGroupId (currentId: currentPlayable!.selectionId, playables: playables, groupBy: groupByModel.currentGroupBy, playNext: playNext)
        if playNext {
            setAndPlay (newSelection: playables[newId])
            return
        }
        
        // If !playNext, we need to traverse to the top of the group
        let topId = getTopGroupId (currentId: newId, playables: playables, groupBy: groupByModel.currentGroupBy)
        setAndPlay (newSelection: playables[topId])
    }
    
    public func playNextGroup (groupByModel: GroupByModel) {
        playNextOrPreviousGroup (playNext: true, groupByModel: groupByModel)
    }
    
    public func playPreviousGroup (groupByModel: GroupByModel) {
        playNextOrPreviousGroup (playNext: false, groupByModel: groupByModel)
    }
    
    private func updateNowPlayingInfo () {
        guard let playable = self.currentPlayable else { return }
        var nowPlayingInfo = [String : Any]()
        nowPlayingInfo[MPMediaItemPropertyTitle] = playable.name
        nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = playable.playableItem.getProperty (property: .Album)
        nowPlayingInfo[MPMediaItemPropertyArtist] = playable.playableItem.getProperty (property: .Artist)
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = playable.getDuration ()

        // Extracted from: https://stackoverflow.com/questions/66056233/how-to-set-artwork-image-for-mpnowplayinginfocenter
        let uiImage = playable.playableItem.getUIImage ()
        if uiImage != nil {
            nowPlayingInfo[MPMediaItemPropertyArtwork] =
            MPMediaItemArtwork (boundsSize: uiImage!.size) { size in
                // Extension used here to return newly sized image
                return uiImage!.imageWith (newSize: size)
            }
        }
        /*
         nowPlayingInfo[MPMediaItemPropertyArtist] = "artist name"
         */
        
        MPNowPlayingInfoCenter.default ().nowPlayingInfo = nowPlayingInfo
    }
}

// Extracted from: https://stackoverflow.com/questions/66056233/how-to-set-artwork-image-for-mpnowplayinginfocenter
extension UIImage {
    func imageWith (newSize: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer (size: newSize)
        let image = renderer.image { _ in
            self.draw (in: CGRect.init(origin: CGPoint.zero, size: newSize))
        }
        return image.withRenderingMode (self.renderingMode)
    }
}



@available(iOS 17, *)
private class PlayableViewObserver: PlayableObserver {
    var playablesManager: PlayablesManager
    
    init (playablesManager: PlayablesManager) {
        self.playablesManager = playablesManager
    }
    
    func playableFinishedPlaying () {
        playablesManager.playNext ()
    }
}
