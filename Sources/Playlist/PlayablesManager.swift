//
//  PlayablesManager.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/19/24.
//

import MediaPlayer
import MyUtilLib

fileprivate let CURRENT_PLAYLIST_NAME = "** current ** "

// A PlayablesManager manages & provides the list of playables that a PlayableView lists.
// It is also an ObservableObject. This notion is useful at the GUI level, to have the ability to silently react
// when some parameter of PlayableManager changes, without having to specifically catch a notification.
// Notes:
// * We create listPlayables only once. Once created, it is cached in listPlayableDict.
// * We reuse the same listPlayables on re-sorting or re-grouping.
// * The PlayableView is rather sensitive to change in listPlayable instances.
//   I couldn't figure out the cause of the sensitivity, since we explicitly propagate changes.
//   But a number of problems were resolved once the listPlayable instances were re-used.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlayablesManager: ObservableObject {
    public let playContext: PlayContext
    public let allPlaylist: Playlist
    public private(set) var basePlaylist: Playlist
    private let playlistManager: PlaylistManager
    private let settings: PlaylistSettings
    private let playlistDb: PlaylistDb?

    private var currentPlaylist: SmartPlaylist
    private var listPlayableDict: [Int64: ListPlayable]
    private var listPlayables: [ListPlayable]?
    private var listPlayableGroupDict: [String: ListPlayableGroup]
    private var listPlayableGroups: [ListPlayableGroup]?
    private var didRegisterPlaybackObservers = false
    
    @Published public var selectedListPlayable: ListPlayable?
    @Published public var isPlaying: Bool
    @Published public var isLikedOrDisliked: PlayableLikeOrDislike
    @Published public var filterTextField: String = ""
    @Published public var localFolderPlaylistChangeCount: Int
    
    public private(set) var repeatCurrent: Bool
    public private(set) var previousListPlayable: ListPlayable?

    private var inEditMode: Bool?
    private var userPaused: Bool
    private var musicControllerInterrupted: Bool
    
    public var sortOrder: PlayableSortOrder
    @Published public private(set) var groupBy: GroupBy

    @available(iOS 16.0, *)
    public init (playContext: PlayContext, allPlaylist: Playlist, basePlaylist: Playlist, playlistManager: PlaylistManager, settings: PlaylistSettings, playlistDb: PlaylistDb? = nil) {
        self.playContext = playContext
        self.allPlaylist = allPlaylist
        self.basePlaylist = basePlaylist    // This is only a temporary setting. The actual basePlaylist will be set later.
        self.playlistManager = playlistManager
        self.settings = settings
        self.playlistDb = playlistDb
        
        self.inEditMode = false
        
        self.sortOrder = .Recommended
        self.groupBy = settings.groupByModel.currentGroupBy
        
        self.currentPlaylist = try! SmartPlaylist (name: CURRENT_PLAYLIST_NAME, description: "", basePlaylist: basePlaylist)
        self.listPlayableDict = [Int64: ListPlayable] ()
        self.listPlayables = nil
        self.listPlayableGroupDict = [String: ListPlayableGroup] ()
        self.listPlayableGroups = nil
        self.isPlaying = false
        self.repeatCurrent = false
        self.isLikedOrDisliked = .None
        self.userPaused = false
        self.musicControllerInterrupted = false
        self.localFolderPlaylistChangeCount = 0
        
        // Now properly set the basePlaylist
        self.set (basePlaylist: basePlaylist, propagateChange: false)
        
        // The following observers are always required regardless of the "play" state of a Playable.
        NotificationCenter.default.addObserver (self, selector: #selector (self.playlistSelectedChange), name: .playlistSelectedChange, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector (self.groupByChange), name: .groupByChange, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector (self.folderPlaylistChange), name: .folderPlaylistChange, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .finishedPlaying, object: nil)
        NotificationCenter.default.removeObserver (self, name: .musicControllerPlayNext, object: nil)
        NotificationCenter.default.removeObserver (self, name: .musicControllerPlayPrevious, object: nil)
        NotificationCenter.default.removeObserver (self, name: .musicControllerPause, object: nil)
        NotificationCenter.default.removeObserver (self, name: .musicControllerPlay, object: nil)
        NotificationCenter.default.removeObserver (self, name: .musicControllerInterrupted, object: nil)
        NotificationCenter.default.removeObserver (self, name: .playlistSelectedChange, object: nil)
        NotificationCenter.default.removeObserver (self, name: .groupByChange, object: nil)
        NotificationCenter.default.removeObserver (self, name: .folderPlaylistChange, object: nil)
    }
    
    public func set (basePlaylist: Playlist, propagateChange: Bool = false) {
        do {
            self.currentPlaylist = try SmartPlaylist (name: CURRENT_PLAYLIST_NAME, description: "", basePlaylist: basePlaylist)
            self.basePlaylist = basePlaylist
            
            self.filterTextField = ""
            applyFilterExpression (filterExpression: "")
            
            if propagateChange {
                self.objectWillChange.send ()
                NotificationCenter.default.post (name: .basePlaylistChange, object: nil)
            }
        } catch {
            AppLog.error ("PlayablesManager: Cannot set currentPlaylist for basePlaylist: \(basePlaylist.name)")
        }
    }
    
    public func set (filterTextField: String, propagateChange: Bool = false) {
        self.filterTextField = filterTextField
        if propagateChange {
            NotificationCenter.default.post (name: .playablesFilterTextChange, object: self.filterTextField)
        }
    }
    
    public func set (sortOrder: PlayableSortOrder, propagateChange: Bool = false) {
        if self.sortOrder == sortOrder { return }
        
        self.sortOrder = sortOrder
        self.listPlayableGroups = nil
        self.updateAll ()

        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesSortOrderChange, object: sortOrder)
        }
    }
    
    public func updateForSelectedChange (propagateChange: Bool = false) {
        guard let selectedListPlayable = self.selectedListPlayable else { return }
        
        if let isLikedValue = selectedListPlayable.playable.playableItem.getProperty (property: .Like), let isLiked = isLikedValue.bool {
            self.isLikedOrDisliked = isLiked ? .Like : .None
        }
        if self.isLikedOrDisliked == .None, let isDislikedValue = selectedListPlayable.playable.playableItem.getProperty (property: .Dislike), let isDisliked = isDislikedValue.bool, isDisliked {
            self.isLikedOrDisliked = .Dislike
        }
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesSelectedChange, object: self.selectedListPlayable)
        }
    }
    
    public func toggleRepeat (propagateChange: Bool = false) {
        self.repeatCurrent.toggle ()

        if propagateChange {
            self.objectWillChange.send ()
        }
    }
    
    public func toggleExpansion (listPlayableGroup: ListPlayableGroup, propagateChange: Bool = false) {
        listPlayableGroup.toggleExpansion ()
        
        self.updateIds ()
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesGroupExpansionChange, object: listPlayableGroup)
        }
    }
    
    public func expandOrCollapse (listPlayableGroup: ListPlayableGroup, expand: Bool = true, propagateChange: Bool = false) {
        if listPlayableGroup.isExpanded == expand { return }
        
        listPlayableGroup.set (isExpanded: expand)
        
        self.updateIds ()
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesGroupExpansionChange, object: listPlayableGroup)
        }
    }
    
    public func expandOrCollapseAllGroups (expand: Bool = true, propagateChange: Bool = false) {
        for listPlayableGroup in self.listPlayableGroups! {
            self.expandOrCollapse (listPlayableGroup: listPlayableGroup, expand: expand, propagateChange: propagateChange)
        }
    }
    
    public func basePlaylistIsStatic () -> Bool {
        return self.basePlaylist as? StaticPlaylist != nil
    }
    
    public func basePlaylistIsSmart () -> Bool {
        return self.basePlaylist as? SmartPlaylist != nil
    }

    public func setInEditMode (inEditMode: Bool) {
        if self.inEditMode != nil && self.inEditMode! == inEditMode {
            return  // Nothing to do
        }
        
        self.inEditMode = inEditMode
        if basePlaylistIsStatic () {
            self.currentPlaylist.set (basePlaylist: inEditMode ? allPlaylist : basePlaylist)
            self.listPlayables = nil
            self.listPlayableGroups = nil
        } else if self.basePlaylistIsSmart () {
            let baseSmartPlaylist = self.basePlaylist as? SmartPlaylist
            self.currentPlaylist.set (basePlaylist: inEditMode ? baseSmartPlaylist?.basePlaylist : basePlaylist)
            self.listPlayables = nil
            self.listPlayableGroups = nil
        }
        self.objectWillChange.send ()
    }
    
    private func clearGroupByData () {
        guard let listPlayables else { return }
        for listPlayable in listPlayables {
            listPlayable.setGroupByPropertyValue (value: nil)
            listPlayable.listPlayableGroup = nil
        }
    }
    
    private func updateIds () {
        guard let listPlayables else { return }
        var positionID = 0
        for listPlayable in listPlayables {
            listPlayable.positionID = positionID
            positionID += 1
        }
    }
    
    // updateAll is a multi-phase update.
    // It initially creates listPlayable array that is derived from currentPlaylist
    // Next the groupbypropertyvalue is updated, which provides the ability to sort based on the groupby value
    // After this, the listplayablegroup array is setup & the listplayablegroup value of listplayable in listplayables is setup
    // Finally the ids are updated for listplayable in listplayables
    private func updateAll () {
        self.updateListPlayables ()
        self.updateGroupByPropertyValuesAndSortPriorities ()
        self.sortListPlayables ()
        
        self.updateListPlayableGroups ()
        self.updateIds ()
    }
    
    private func getOrCreateListPlayable (positionID: Int, playable: Playable) -> ListPlayable {
        let listPlayable = listPlayableDict[playable.id]
        if let listPlayable {
            listPlayable.positionID = positionID
            // Re-update listPlayable.playable - since the new playable can be a shallow copy of the original registered with listPlayable.
            listPlayable.playable = playable
            return listPlayable
        }
        
        let newListPlayable = ListPlayable (positionID: positionID, playable: playable, playContext: playContext)
        listPlayableDict[playable.id] = newListPlayable
        return newListPlayable
    }
    
    private func getOrCreateListPlayableGroup (groupByPropertyValue: String?, from: Int, to: Int) -> ListPlayableGroup {
        let groupByPropertyValue = groupByPropertyValue ?? "nil"
        var listPlayableGroup = listPlayableGroupDict[groupByPropertyValue]
        if listPlayableGroup != nil {
            listPlayableGroup!.from = from
            listPlayableGroup!.to = to
            return listPlayableGroup!
        }
        
        listPlayableGroup = ListPlayableGroup (groupByPropertyValue: groupByPropertyValue, from: from, to: to)
        listPlayableGroupDict[groupByPropertyValue] = listPlayableGroup
        return listPlayableGroup!
    }

    // In this phase the listPlayables array is setup to from the playables of currentPlaylist
    private func updateListPlayables () {
        if nil != self.listPlayables { return }
        
        var listPlayables = [ListPlayable] ()
        
        guard let playables = self.currentPlaylist.getPlayables () else {
            self.listPlayables = listPlayables
            return
        }
        var positionID = 0
        for playable in playables {
            let listPlayable = getOrCreateListPlayable (positionID: positionID, playable: playable)
            positionID += 1
            listPlayables.append (listPlayable)
        }
        
        self.listPlayables = listPlayables
    }
    
    private func getMatchDetailsKey () -> String {
        return self.filterTextField == "" ? basePlaylist.key : CURRENT_PLAYLIST_NAME
    }
    
    private func getGroupByPropertyValue (listPlayable: ListPlayable, groupBy: GroupBy) -> String? {
        let playable = listPlayable.playable
        let playableItem = playable.playableItem
        var value: String? = nil
        if groupBy == .Automatic {
            let playlistKey = getMatchDetailsKey ()
            if let matchDetails = playable.getMatchDetails (playlistKey: playlistKey) {
                if matchDetails.type != .Error {
                    value = matchDetails.details
                }
            }
        } else if groupBy != .None {
            let groupByProperty = groupBy.getPlayableProperty ()
            value = playableItem.getProperty (property: groupByProperty, forDisplay: true)
        }
        return value
    }
    
    private func getGroupBySecondaryPropertyValue (listPlayable: ListPlayable, groupBy: GroupBy) -> String? {
        // Secondary property is only relevant for Album groupBy.
        if groupBy != .Album { return nil }
        
        // For Album groupBy, the secondary property is Track.
        let secondaryValue = listPlayable.playable.playableItem.getProperty (property: .Track)
        guard let secondaryValue else { return nil }
        if secondaryValue == "0" {
            return nil
        }
        
        let discCountString = listPlayable.playable.playableItem.getProperty (property: .DiscCount)
        guard let discCountString else { return secondaryValue }
        
        let discCount = Int (discCountString)
        guard let discCount else { return secondaryValue }
        
        if discCount <= 1 { return secondaryValue }
        
        let discNumberString = listPlayable.playable.playableItem.getProperty (property: .DiscNumber)
        guard let discNumberString else { return secondaryValue }
        
        return discNumberString + "-" + secondaryValue
    }

    // Update GroupByPropertyValues and Sort Priorities for listPlayable in listplaybles.
    private func updateGroupByPropertyValuesAndSortPriorities () {
        guard let listPlayables else { return }
        
        let groupByProperty = self.groupBy.getPlayableProperty ()
        for listPlayable in listPlayables {
            let value = getGroupByPropertyValue (listPlayable: listPlayable, groupBy: groupBy)
            let secondaryValue = getGroupBySecondaryPropertyValue (listPlayable: listPlayable, groupBy: groupBy)
            listPlayable.setGroupByPropertyValue (value: value, secondaryValue: secondaryValue)
            
            let playlistKey = getMatchDetailsKey ()
            let (unshuffledSortPriority, shuffledSortPriority) = listPlayable.calculateSortPriority (playlistKey: playlistKey, groupByProperty: groupByProperty, playlistSettings: self.settings)
            listPlayable.set (unShuffledSortPriority: unshuffledSortPriority, shuffledSortPriority:shuffledSortPriority)
        }
    }

    private func updateGroupOfListPlayables () {
        for listPlayableGroup in self.listPlayableGroups! {
            let from = listPlayableGroup.from
            let to = listPlayableGroup.to
            for listPlayable in getListPlayables (from: from, to: to) {
                listPlayable.listPlayableGroup = listPlayableGroup
            }
        }
    }
    
    // This function assumes that self.listPlayables is sorted by its groupByPropertyValue
    private func updateListPlayableGroups () {
        if nil != self.listPlayableGroups { return }
        
        self.listPlayableGroups = [ListPlayableGroup] ()
        
        guard let listPlayables else { return }
        
        var startId: Int?
        var prevPropertyValue: String?
        
        var currentId = 0
        for listPlayable in listPlayables {
            if startId == nil {
                startId = currentId
            } else if (prevPropertyValue == nil && listPlayable.groupByPropertyValue != nil) ||
                        (prevPropertyValue != nil && listPlayable.groupByPropertyValue != prevPropertyValue) {
                let listPlayableGroup = getOrCreateListPlayableGroup (groupByPropertyValue: prevPropertyValue, from: startId!, to: currentId - 1)
                self.listPlayableGroups?.append (listPlayableGroup)
                startId = currentId
            }
            prevPropertyValue = listPlayable.groupByPropertyValue
            currentId += 1
        }
        
        if startId != nil && startId! < currentId {
            let listPlayableGroup = getOrCreateListPlayableGroup (groupByPropertyValue: prevPropertyValue, from: startId!, to: currentId - 1)
            self.listPlayableGroups?.append (listPlayableGroup)
        }
        
        updateGroupOfListPlayables ()
    }
    
    public func getListPlayableGroups () -> [ListPlayableGroup] {
        if nil == listPlayableGroups {
            self.updateAll ()
        }
        return listPlayableGroups!
    }
    
    private func applyFilterExpression (filterExpression: String) {
        if !filterTextField.isEqual (self.currentPlaylist.filterExpression) {
            self.currentPlaylist.set (filterExpression: filterExpression)
            self.listPlayables = nil
            self.listPlayableGroups = nil
        }
    }
    
    // This function is only for internal use
    private func getListPlayables () -> [ListPlayable] {
        if nil == listPlayables {
            self.updateAll ()
        }

        return listPlayables!
    }

    // This function is only for internal use.
    private func getListPlayables (from: Int, to: Int) -> [ListPlayable] {
        var subListPlayables = [ListPlayable] ()
        
        guard let listPlayables else { return subListPlayables }
        let count = listPlayables.count
        guard from >= 0, to >= from, from < count, to < count else {
            return subListPlayables
        }
        
        for index in from...to {
            subListPlayables.append (listPlayables[index])
        }
        
        return subListPlayables
    }

    // This function is the public version of getListPlayables
    @discardableResult
    public func getListPlayables (filterExpression: String) -> [ListPlayable] {
        self.applyFilterExpression (filterExpression: filterExpression)
        return getListPlayables ()
    }
    
    // This is a convenience function to be used is a lightweight alternative to getListPlayables.
    public func getPlayables () -> [Playable]? {
        return self.currentPlaylist.getPlayables ()
    }

    public func getListPlayableGroups (filterExpression: String) -> [ListPlayableGroup] {
        self.applyFilterExpression (filterExpression: filterExpression)
        return getListPlayableGroups ()
    }

    private func sortListPlayables () {
        if self.listPlayables == nil { return }
        self.listPlayables = ListPlayable.sort (listPlayables: self.listPlayables, sortOrder: self.sortOrder, groupBy: self.groupBy, settings: settings)
    }
    
    private func updateIsPlaying () {
        let isPlaying = self.musicControllerInterrupted || self.selectedListPlayable != nil && self.selectedListPlayable!.playable.isPlaying (playContext: playContext)
        self.isPlaying = isPlaying
    }
    
    public func play (listPlayable: ListPlayable) {
        if listPlayable.playable.isPlaying (playContext: playContext) { return }
        
        do {
            self.selectedListPlayable = listPlayable
            try play (fromStart: true)
            updateForSelectedChange (propagateChange: true)
        } catch {
            switch error {
            case ErrorAVAudioFilePrepare.CannotInterruptOthers:
                // This is to handle the case where the audio file is not yet ready for playback, or
                // if the app is in the background and the audio session cannot be activated.
                // In such cases, prepareToPlay can fail.
                    
                // Try to play next
                playNext ()
                break
                        
            default:
                // Any other error, then we should not retry, since the error may not be recoverable.
                // Ideally, we should re-throw the error, or return a fail status. But for now we return silently,
                // as the caller wouldn't have any idea how to handle the error. Currently we do not know under
                // what situation this failure would occur
                break
            }
        }
    }
    
    public func play (fromStart: Bool, userInitiated: Bool = true) throws {
        // If paused by the user, but play is not initiated by user, then do nothing
        if userPaused && !userInitiated { return }
        
        // If nothing is selected, then select the first listPlayable
        if selectedListPlayable == nil {
            if let listPlayables, listPlayables.count > 0 {
                self.selectedListPlayable = listPlayables[0]
            }
        }
        guard let selectedListPlayable else { return }
        let selectedPlayable = selectedListPlayable.playable

        if previousListPlayable != nil && selectedListPlayable != previousListPlayable {
            previousListPlayable!.playable.stop (playContext: playContext)
        }
        
        let audioLocation = self.settings.audioLocationModel.currentAudioLocation
        let speakerType = self.settings.speakerTypeModel.currentSpeakerType
        let eqBoosts = self.settings.eqBoosts
        let vocalReductionFactor = self.settings.vocalReductionFactor
        let pitchAdjustmentFactor = self.settings.pitchAdjustmentFactor
        let speedAdjustmentFactor = self.settings.speedAdjustmentFactor
        let audioSettings = AudioSettings (audioLocation: audioLocation, speakerType: speakerType, eqBoosts: eqBoosts, vocalReductionFactor: vocalReductionFactor, pitchAdjustmentFactor: pitchAdjustmentFactor, speedAdjustmentFactor: speedAdjustmentFactor)
        
        if fromStart {
            do {
                try selectedPlayable.prepareToPlay (playContext: playContext)
            } catch {
                AppLog.error ("PlayablesManager: prepareToPlay failed for selectedPlayable: \(selectedPlayable.key.primaryID) failed")
                throw error
            }
        }
            
        selectedPlayable.play (playContext: playContext, userInitiated: userInitiated, audioSettings: audioSettings)
        self.updateIsPlaying ()
        self.updateNowPlayingInfo ()

        if self.previousListPlayable != self.selectedListPlayable || fromStart {
            self.updateLastPlayTime (listPlayable: self.previousListPlayable)
            self.previousListPlayable = self.selectedListPlayable
        }
        
        self.userPaused = false
        
        self.registerPlaybackObservers ()
    } // play
    
    @objc private func handleFinishedPlaying (notification: NSNotification) {
        self.incrementSelectedPlayCount (propagateChange: true)

        if self.repeatCurrent {
            do {
                try self.play (fromStart: true)
            } catch {
                // Unexpected error. We just played this song and playing it again failed
                AppLog.error ("PlayablesManager: Unexpected error in repeating current")
            }
        } else {
            self.playNext ()
        }
    }
    
    @objc private func handleMusicControllerPlayNext (notification: NSNotification) {
        self.playNext ()
    }
    
    @objc private func handleMusicControllerPlayPrevious (notification: NSNotification) {
        self.playCurrentOrPrevious ()
    }
    
    @objc private func handleMusicControllerInterrupted (notification: NSNotification) {
        self.musicControllerInterrupted = true
        self.isPlaying = false
    }

    @objc private func handleMusicControllerPlay (notification: NSNotification) {
        self.musicControllerInterrupted = false
        
        do {
            try self.play (fromStart: false)
            
            NotificationCenter.default.removeObserver (self, name: .musicControllerPlay, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMusicControllerPause), name: .musicControllerPause, object: nil)
        } catch {
            // Unexpected error.
            AppLog.error ("PlayablesManager: Unexpected error in handling music controller play")
        }
    }
    
    @objc private func handleMusicControllerPause (notification: NSNotification) {
        self.pause ()
        NotificationCenter.default.removeObserver (self, name: .musicControllerPause, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector (self.handleMusicControllerPlay), name: .musicControllerPlay, object: nil)
    }
    
    @objc private func handlePreviewPlayablePlay (notification: NSNotification) {
        self.pause (userInitiated: false)
    }

    @objc private func handlePreviewPlayableStop (notification: NSNotification) {
        // For now do nothing. Expect the user to re-initiate playing
    }

    public func playAt (atTime: Double) {
        guard let selectedListPlayable else { return }
        
        let audioLocation = self.settings.audioLocationModel.currentAudioLocation
        let speakerType = self.settings.speakerTypeModel.currentSpeakerType
        let eqBoosts = self.settings.eqBoosts
        let vocalReductionFactor = self.settings.vocalReductionFactor
        let pitchAdjustmentFactor = self.settings.pitchAdjustmentFactor
        let speedAdjustmentFactor = self.settings.speedAdjustmentFactor
        let audioSettings = AudioSettings (audioLocation: audioLocation, speakerType: speakerType, eqBoosts: eqBoosts, vocalReductionFactor: vocalReductionFactor, pitchAdjustmentFactor: pitchAdjustmentFactor, speedAdjustmentFactor: speedAdjustmentFactor)
        selectedListPlayable.playable.playAt (playContext: playContext, atTime: atTime, audioSettings: audioSettings)
        
        // Update NowPlayingInfo, since atTime shown needs to be updated
        self.updateNowPlayingInfo ()
    }

    public func pause (userInitiated: Bool = true) {
        guard let selectedListPlayable else { return }
        if !isPlaying {
            if !self.userPaused {
                self.userPaused = userInitiated
            }
            
            // If already paused, then there is nothing more to do
            return
        }
        
        selectedListPlayable.playable.pause (playContext: playContext, userInitiated: userInitiated)
        self.updateIsPlaying ()
        self.updateNowPlayingInfo ()
    }
    
    private func isExpanded (id: Int) -> Bool {
        guard let listPlayables else { return false }
        guard let listPlayableGroup = listPlayables[id].listPlayableGroup else { return false }
        return listPlayableGroup.isExpanded
    }
    
    private func setAndPlay (newListPlayable: ListPlayable) throws {
        guard let selectedListPlayable else {
            AppLog.info ("PlayablesManager: selectedListPlayable is nil")
            return
        }
        
        if newListPlayable != selectedListPlayable {
            // Observers are kept for the lifetime of playback session; no per-track removal.

            self.selectedListPlayable = newListPlayable
            try play (fromStart: true)
        } else {    // Else condition is true when a Playlist has only one Playable
            // In this case, we directly re-play the selection, since the List's
            // OnChange(selection) condition will not be triggered.
            try play (fromStart: true)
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
            } else if newId >= count {
                newId = count - 1
            }
        }
        
        return (newId, recircle)
    }
    
    private func playNextOrPreviousFrom (playNext: Bool, fromId: Int) {
        let listPlayables = self.getListPlayables ()
        let count = listPlayables.count
        // Defensive check
        guard count > 0, (0..<count).contains(fromId) else { return }
        
        var playId = fromId
        
        var continueLoop = true
        while continueLoop {
            repeat {
                let (newId, _) = getNextOrPreviousId (currentId: playId, count: count, playNext: playNext)
                if newId == fromId {
                    continueLoop = false
                    break
                }
                
                playId = newId
            } while !isExpanded (id: playId)
            
            do {
                try setAndPlay (newListPlayable: listPlayables[playId])
                break       // continueLoop is existed, as we found a reasonable Playable to play and no error was thrown.
            } catch {
                switch error {
                case ErrorAVAudioFilePrepare.CannotInterruptOthers:
                    // This is to handle the case where the audio file is not yet ready for playback, or
                    // if the app is in the background and the audio session cannot be activated.
                    // In such cases, prepareToPlay can fail.
                    
                    // Essentially do nothing and the "while continueLoop" continues to try and play the next/previous
                    break
                        
                default:
                    // Any other error, then we should not retry, since the error may not be recoverable.
                    // Ideally, we should re-throw the error, or return a fail status. But for now we return silently,
                    // as the caller wouldn't have any idea how to handle the error. Currently we do not know under
                    // what situation this failure would occur
                    continueLoop = false    // Time to exit continueLoop
                    break
                }
            }
        }
    }
    
    private func playNextOrPrevious (playNext: Bool) {
        guard let selectedListPlayable else {
            AppLog.info ("PlayablesManager: selectedListPlayable is nil")
            return
        }
        playNextOrPreviousFrom (playNext: playNext, fromId: selectedListPlayable.positionID)
    }
    
    public func playNext () {
        playNextOrPrevious (playNext: true)
    }
    
    public func playPrevious () {
        playNextOrPrevious (playNext: false)
    }

    public func playCurrentOrPrevious () {
        // We play previous only within the first few seconds (defined by settings.playPreviousThreshold) of the current song,
        /// otherwise restart the current song.
        if let selectedListPlayable, selectedListPlayable.playable.getCurrentTime (playContext: playContext) < settings.playPreviousThreshold {
            playPrevious ()
        } else {
            do {
                // Restart the current song
                try play (fromStart: true)
            } catch {
                // Unexpected error. We are only trying replay the current song.
                AppLog.error ("PlayablesManager: Unexpected error in repeating current")
            }
        }
    }
    
    // Returns the next (or previous) Group Id in 'Int'. The 'Bool' value represents if
    // recircling back to the top (or bottom).
    private func getNextOrPreviousGroupId (currentId: Int, listPlayables: [ListPlayable], groupBy: GroupBy, playNext: Bool) -> Int {
        
        let currentGroup = listPlayables[currentId].listPlayableGroup

        var newId = currentId
        var groupRecircle = false
        while true {
            var idRecircle = false
            (newId, idRecircle) = getNextOrPreviousId (currentId: newId, count: listPlayables.count, playNext: playNext)
            if idRecircle { groupRecircle = true }
            
            let newGroup = listPlayables[newId].listPlayableGroup
            if newGroup != currentGroup {
                if isExpanded (id: newId) { break }
            } else if groupRecircle {
                break       // Avoid infinite loop
            }
        }
        return newId
    }
    
    private func getTopGroupId (currentId: Int, listPlayables: [ListPlayable]) -> Int {
        
        guard let currentGroup = listPlayables[currentId].listPlayableGroup else {
            AppLog.error ("PlayablesManager: Unexpected currentGroup nil")
            return currentId    // Not sure what to do if currentGroup is nil. Unexpected condition
        }
        
        return currentGroup.from
    }

    private func playNextOrPreviousGroup (playNext: Bool) {
        guard let selectedListPlayable else {
            AppLog.info ("PlayablesManager: selectedPlayable is nil")
            return
        }
        
        let listPlayables = self.getListPlayables ()
        let count = listPlayables.count
        if count <= 0 { return }
        
        var newId = getNextOrPreviousGroupId (currentId: selectedListPlayable.positionID, listPlayables: listPlayables, groupBy: groupBy, playNext: playNext)
        if !playNext {
            // If !playNext (i.e. playPrevious), we need to traverse to the top of the group
            newId = getTopGroupId (currentId: newId, listPlayables: listPlayables)
        }
        do {
            try setAndPlay (newListPlayable: listPlayables[newId])
        } catch {
           switch error {
           case ErrorAVAudioFilePrepare.CannotInterruptOthers:
               // This is to handle the case where the audio file is not yet ready for playback, or
               // if the app is in the background and the audio session cannot be activated.
               // In such cases, prepareToPlay can fail.
                    
               // We try to play the next/previous song.
               //
               // Note:
               // If the user asked to play the previous group, then
               // we will end up trying to play from the last song of the previous to previous group.
               // This is an odd side-effect.
               playNextOrPreviousFrom (playNext: playNext, fromId: newId)
               break
               
           default:
               // Any other error, then we should not retry, since the error may not be recoverable.
               // Ideally, we should re-throw the error, or return a fail status. But for now we return silently,
               // as the caller wouldn't have any idea how to handle the error. Currently we do not know under
               // what situation this failure would occur
               //
               // Do nothing.
               break
           }
        }
    }
    
    public func hasGroups () -> Bool {
        if self.groupBy == .None { return false }
        
        let isBasePlaylistStatic = self.basePlaylist as? StaticPlaylist != nil
        if self.groupBy == .Automatic && isBasePlaylistStatic && self.filterTextField.isEmpty { return false }
        return true
    }
    
    public func playNextGroup () {
        if self.hasGroups () {
            playNextOrPreviousGroup (playNext: true)
        }
    }
    
    public func playPreviousGroup () {
        if self.hasGroups () {
            playNextOrPreviousGroup (playNext: false)
        }
    }
    
    // This is not relevant for MPMusicPlayerController. It has its own mind.
    // TBD: Move code into PlayableItem & then let each Item type decide to update accordingly.
    private func updateNowPlayingInfo () {
        guard let selectedListPlayable else { return }

        // Merge with existing info so we don't lose fields (e.g., artwork) set previously
        var nowPlayingInfo = MPNowPlayingInfoCenter.default ().nowPlayingInfo ?? [String: Any]()

        // Static metadata
        nowPlayingInfo[MPMediaItemPropertyTitle] = selectedListPlayable.playable.playableItem.getTitle ()
        nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = selectedListPlayable.playable.playableItem.getProperty (property: .Album)
        nowPlayingInfo[MPMediaItemPropertyArtist] = selectedListPlayable.playable.playableItem.getProperty (property: .Artist)

        // Duration and timing
        let duration = selectedListPlayable.playable.getDuration ()
        let currentTime = selectedListPlayable.playable.getCurrentTime (playContext: playContext)
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = duration
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime

        // Playback state (critical for OS play/pause button state)
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = self.isPlaying ? 1.0 : 0.0
        nowPlayingInfo[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0

#if os(iOS)
        // Extracted from: https://stackoverflow.com/questions/66056233/how-to-set-artwork-image-for-mpnowplayinginfocenter
        if let uiImage = selectedListPlayable.playable.playableItem.getUIImage () {
            nowPlayingInfo[MPMediaItemPropertyArtwork] = MPMediaItemArtwork (boundsSize: uiImage.size) { size in
                // Extension used here to return newly sized image
                uiImage.imageWith (newSize: size)
            }
        }
#endif

        MPNowPlayingInfoCenter.default ().nowPlayingInfo = nowPlayingInfo
    }
    
    public func getSelectedLikedImageName () -> String {
        return self.isLikedOrDisliked == .Like ? "hand.thumbsup.fill" : "hand.thumbsup"
    }
    
    public func getSelectedDislikedImageName () -> String {
        return self.isLikedOrDisliked == .Dislike ? "hand.thumbsdown.fill" : "hand.thumbsdown"
    }

    public func toggleSelectedLike (propagateChange: Bool = false) {
        let listPlayable = self.selectedListPlayable
        listPlayable?.playable.playableItem.toggleLike ()
        self.isLikedOrDisliked = self.isLikedOrDisliked == .Like ? .None : .Like
        
        playlistManager.reactToPropertyValueChange (playableProperties: [.Like, .Dislike])
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesSelectedLikeDislikeChange, object: nil)
        }
    }
    
    public func toggleSelectedDislike (propagateChange: Bool = false) {
        guard let listPlayable = self.selectedListPlayable else { return }
        listPlayable.playable.playableItem.toggleDislike ()
        
        self.isLikedOrDisliked = self.isLikedOrDisliked == .Dislike ? .None : .Dislike
        
        playlistManager.reactToPropertyValueChange (playableProperties: [.Like, .Dislike])
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesSelectedLikeDislikeChange, object: nil)
        }
    }
    
    public func incrementSelectedPlayCount (propagateChange: Bool = false) {
        guard let listPlayable = self.selectedListPlayable else { return }
        listPlayable.playable.playableItem.incrementPlayCount ()

        playlistManager.reactToPropertyValueChange (playableProperties: [.PlayCount])
        
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .playablesSelectedLikeDislikeChange, object: nil)
        }
    }
    
    public func isSelectedDRMProtected () -> Bool {
        guard let listPlayable = self.selectedListPlayable else { return false }
        return listPlayable.playable.playableItem.isDRMProtected
    }
    
    // Update the last play time for the current playlist.
    // Side effect: AutoGeneratedPlaylist may be created if filterExpression is set.
    private func updateLastPlayTime (listPlayable: ListPlayable?) {
        var lastPlaylist = self.basePlaylist
        
        // If filterExpression is set, then we need to work with a AutoGeneratedPlaylist.
        if let filterExpression = self.currentPlaylist.filterExpression, !filterExpression.isEmpty {
            if settings.createAutoGeneratedPlaylists {
                do {
                    let playlistName = "\(basePlaylist.name) - \(filterExpression)"
                    var autoGeneratedPlaylist: Playlist? = self.playlistManager.getNativePlaylist (playlistName: playlistName)
                    if autoGeneratedPlaylist == nil {
                        // Create a new AutoGeneratedPlaylist
                        autoGeneratedPlaylist = try self.playlistManager.createAutoGeneratedPlaylist (name: playlistName, basePlaylist: self.basePlaylist, filterExpression: filterExpression, propagateChange: true)
                    }
                    lastPlaylist = autoGeneratedPlaylist!
                } catch {
                    AppLog.error ("PlayablesManager: Cannot create Autogenerated Playlist. Error: \(error)")
                }
            }
        }
        
        // Set the last play time for the playlist.
        let dbKey = lastPlaylist.getDbKey ()
        do {
            let lastPlayTime = try playlistDb?.updatePlaylistLastPlayTime (dbKey: dbKey)
            lastPlaylist.set (lastPlayTime: lastPlayTime, propagateChange: true)
        }
        catch {
            AppLog.error ("PlayablesManager: Error updating last play time for playlist: \(lastPlaylist.name): \(error)")
        }
        
        // Set the last playtime for the playable
        // public func getCurrentTime () -> TimeInterval { return 0 }
        if let listPlayable {
            let playable = listPlayable.playable
            let playableItem = playable.playableItem
            let playableCurrentTime = playableItem.getCurrentTime (playContext: playContext)
            
            // Update last play time of playable if current time is above the threshold time
            if playableCurrentTime > settings.playPreviousThreshold {
                do {
                    let lastPlayablePlayTime = try playlistDb?.updatePlayableLastPlayTime (playableKey: playable.key)
                    playableItem.set (lastPlayTime: lastPlayablePlayTime)
                }
                catch {
                    AppLog.error ("PlayablesManager: Error updating last play time for playable: \(playable.playableItem.getTitle ()): \(error)")
                }
            }
        }
    }
    
    public func setProperty (playables: [Playable], playableProperty: PlayableProperty, value: String) {
        for playable in playables {
            do {
                try playable.playableItem.setProperty (property: playableProperty, value: value)
            } catch {
                AppLog.error ("PlayablesManager: Cannot set property \(playableProperty) for \(playable.playableItem.getTitle ()) to \(value)")
            }
        }
        
    }
    
    @objc func playlistSelectedChange (notification: NSNotification) {
        guard let selectedId = playlistManager.selectedId else { return }
        
        if let basePlaylist = playlistManager.getPlaylist (id: selectedId) {
            self.set (basePlaylist: basePlaylist, propagateChange: true)
        }
    }

    @objc func groupByChange (notification: NSNotification) {
        if self.groupBy == settings.groupByModel.currentGroupBy { return }
        
        self.groupBy = settings.groupByModel.currentGroupBy
        self.listPlayableGroups = nil
        clearGroupByData ()
        updateAll ()
    }
    
    @objc func folderPlaylistChange (notification: NSNotification) {
        guard let localFolderPlaylist = playlistManager.localFolderPlaylist else { return }
        guard let folderPlaylistChangeStruct = notification.object as? FolderPlaylistChangeStruct else { return }
        let folderPlaylistID = folderPlaylistChangeStruct.folderPlaylistID
        if localFolderPlaylist.id == folderPlaylistID {
            self.localFolderPlaylistChangeCount += 1
            self.listPlayables = nil
            self.listPlayableGroups = nil
        }
    }
    
    private func registerPlaybackObservers () {
        if !didRegisterPlaybackObservers {
            // In this function, we register only the Pause observer and not the Play observer - assumption is that we are preparing to play.
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleFinishedPlaying), name: .finishedPlaying, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMusicControllerPause), name: .musicControllerPause, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMusicControllerPlayNext), name: .musicControllerPlayNext, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMusicControllerPlayPrevious), name: .musicControllerPlayPrevious, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMusicControllerInterrupted), name: .musicControllerInterrupted, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handlePreviewPlayablePlay), name: .previewPlayablePlay, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handlePreviewPlayableStop), name: .previewPlayableStop, object: nil)
            didRegisterPlaybackObservers = true
        }
    }
    
    private func unregisterPlaybackObservers () {
        if didRegisterPlaybackObservers {
            NotificationCenter.default.removeObserver (self, name: .finishedPlaying, object: nil)
            NotificationCenter.default.removeObserver (self, name: .musicControllerPlayNext, object: nil)
            NotificationCenter.default.removeObserver (self, name: .musicControllerPlayPrevious, object: nil)
            NotificationCenter.default.removeObserver (self, name: .musicControllerPause, object: nil)
            NotificationCenter.default.removeObserver (self, name: .musicControllerPlay, object: nil)
            NotificationCenter.default.removeObserver (self, name: .musicControllerInterrupted, object: nil)
            NotificationCenter.default.removeObserver (self, name: .previewPlayablePlay, object: nil)
            NotificationCenter.default.removeObserver (self, name: .previewPlayableStop, object: nil)
            didRegisterPlaybackObservers = false
        }
    }
}

public extension Notification.Name {
    static let basePlaylistChange = Notification.Name ("basePlaylistChange")
    static let playablesSortOrderChange = Notification.Name ("playablesSortOrderChange")
    static let playablesGroupExpansionChange = Notification.Name ("playablesGroupExpansionChange")
    static let playablesSelectedChange = Notification.Name ("playablesSelectedChange")
    static let playablesSelectedLikeDislikeChange = Notification.Name ("playablesSelectedLikeDislikeChange")
    static let playablesSelectedPlayCountChange = Notification.Name ("playablesSelectedPlayCountChange")
    static let playablesFilterTextChange = Notification.Name ("playablesFilterTextChange")
}

#if os(iOS)
// Extracted from: https://stackoverflow.com/questions/66056233/how-to-set-artwork-image-for-mpnowplayinginfocenter
extension UIImage {
    func imageWith (newSize: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer (size: newSize)
        let image = renderer.image { _ in
            self.draw (in: CGRect.init (origin: CGPoint.zero, size: newSize))
        }
        return image.withRenderingMode (self.renderingMode)
    }
}
#endif

