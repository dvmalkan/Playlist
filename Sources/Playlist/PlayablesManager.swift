//
//  PlayablesManager.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/19/24.
//

import MediaPlayer
import MyUtilLib

fileprivate let CURRENT_PLAYLIST_NAME = "current"

// A PlayablesManager manages & provides the list of playables that a PlayableView lists.
// Notes:
// * We create listPlayables only once. Once created, it is cached in listPlayableDict.
// * We reuse the same listPlayables on resorting or regrouping.
// * The PlayableView is rather sensitive to change in listPlayable instances.
//   I could figure out the cause of the sensitivity, since we explicitly propagate changes. But a number of problems were resolved once the
//   listPlayable instances were re-used.
@available(macOS 12.0, *)
@available(iOS 17, *)
public class PlayablesManager: ObservableObject {
    // Mark it as an unsafe shared instance, to avoid compilation error & provides the simplest solution.
    // It works since we restrict "set" access to a single R/W PlayablesView, with rest of the views having only R/O access.
    // As a result, concurrent R/O access should be safe. The concurrent access is through
    // multiple GUI scenes - one from the primary device (such as a phone), and the others from the Car (CarPlay) and the Notification Center.
    // The last two uniformly operate through NowPlayableCommandHandler
    nonisolated(unsafe) private static var sharedInstance: PlayablesManager?
    
    public let allPlaylist: Playlist
    public private(set) var basePlaylist: Playlist
    private let playlistManager: PlaylistManager
    private let settings: PlaylistSettings
    private let playlistDb: PlaylistDb?

    private var currentPlaylist: DynamicPlaylist
    private var listPlayableDict: [UUID: ListPlayable]
    private var listPlayables: [ListPlayable]?
    private var listPlayableGroupDict: [String: ListPlayableGroup]
    private var listPlayableGroups: [ListPlayableGroup]?
    private var didRegisterPlaybackObservers = false
    
    @Published public var selectedListPlayable: ListPlayable?
    @Published public var isPlaying: Bool
    @Published public var isLikedOrDisliked: PlayableLikeOrDislike
    @Published public var filterText: String = ""
    @Published public var localFolderPlaylistChangeCount: Int
    
    public private(set) var repeatCurrent: Bool
    public private(set) var previousListPlayable: ListPlayable?

    private var inEditMode: Bool?
    private var userInitiatedPause: Bool
    
    public var sortOrder: PlayableSortOrder
    @Published public private(set) var groupBy: GroupBy

    @available(iOS 17.0, *)
    private init (allPlaylist: Playlist, basePlaylist: Playlist, playlistManager: PlaylistManager, settings: PlaylistSettings, playlistDb: PlaylistDb? = nil) {
        self.allPlaylist = allPlaylist
        self.basePlaylist = basePlaylist    // This is only a temporary setting. The actual basePlaylist will be set later.
        self.playlistManager = playlistManager
        self.settings = settings
        self.playlistDb = playlistDb
        
        self.inEditMode = false
        
        self.sortOrder = .Recommended
        self.groupBy = settings.groupByModel.currentGroupBy
        
        self.currentPlaylist = try! DynamicPlaylist (name: CURRENT_PLAYLIST_NAME, description: "", basePlaylist: basePlaylist)
        self.listPlayableDict = [UUID: ListPlayable] ()
        self.listPlayables = nil
        self.listPlayableGroupDict = [String: ListPlayableGroup] ()
        self.listPlayableGroups = nil
        self.isPlaying = false
        self.repeatCurrent = false
        self.isLikedOrDisliked = .None
        self.userInitiatedPause = false
        self.localFolderPlaylistChangeCount = 0
        
        // Now properly set the basePlaylist
        self.set (basePlaylist: basePlaylist, propagateChange: false)
        
        NotificationCenter.default.addObserver (self, selector: #selector (self.groupByChange), name: .groupByChange, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector (self.folderPlaylistChange), name: .folderPlaylistChange, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .finishedPlaying, object: nil)
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPlayNext, object: nil)
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPlayPrevious, object: nil)
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPause, object: nil)
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPlay, object: nil)
        NotificationCenter.default.removeObserver (self, name: .groupByChange, object: nil)
        NotificationCenter.default.removeObserver (self, name: .folderPlaylistChange, object: nil)
    }
    
    @discardableResult
    public static func sharedInit (allPlaylist: Playlist, basePlaylist: Playlist, playlistManager: PlaylistManager, settings: PlaylistSettings, playlistDb: PlaylistDb) -> PlayablesManager {
        if sharedInstance == nil {
            sharedInstance = PlayablesManager (allPlaylist: allPlaylist, basePlaylist: basePlaylist, playlistManager: playlistManager, settings: settings, playlistDb: playlistDb)
        }
        
        return sharedInstance!
    }
    
    public static func shared () -> PlayablesManager {
        return sharedInstance!
    }

    public func set (basePlaylist: Playlist, propagateChange: Bool = false) {
        self.filterText = ""
        if let autoGeneratedPlaylist = basePlaylist as? AutoGeneratedPlaylist {
            self.basePlaylist = autoGeneratedPlaylist.basePlaylist!
            if let filterExpression = autoGeneratedPlaylist.filterExpression, !filterExpression.isEmpty {
                self.filterText = filterExpression
            }
        } else {
            self.basePlaylist = basePlaylist
        }
        
        self.currentPlaylist = try! DynamicPlaylist (name: CURRENT_PLAYLIST_NAME, description: "", basePlaylist: self.basePlaylist)
        setfilterExpression (filterText: filterText)

        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .basePlaylistChange, object: nil)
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
    
    public func basePlaylistIsDynamic () -> Bool {
        return self.basePlaylist as? DynamicPlaylist != nil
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
        } else if self.basePlaylistIsDynamic () {
            let baseDynamicPlaylist = self.basePlaylist as? DynamicPlaylist
            self.currentPlaylist.set (basePlaylist: inEditMode ? baseDynamicPlaylist?.basePlaylist : basePlaylist)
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
        
        let newListPlayable = ListPlayable (positionID: positionID, playable: playable)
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
    
    private func getGroupByPropertyValue (listPlayable: ListPlayable, groupBy: GroupBy) -> String? {
        let playable = listPlayable.playable
        let playableItem = playable.playableItem
        var value: String? = nil
        let matchDetails = playable.matchDetails
        if groupBy == .Automatic {
            if matchDetails != nil && matchDetails?.type != .Error {
                value = playable.matchDetails?.details
            }
        } else if groupBy != .None {
            let groupByProperty = groupBy.getPlayableProperty ()
            value = playableItem.getProperty (property: groupByProperty)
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
            
            let (unshuffledSortPriority, shuffledSortPriority) = listPlayable.calculateSortPriority (groupByProperty: groupByProperty, playlistSettings: self.settings)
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
    
    private func setfilterExpression (filterText:String) {
        if !filterText.isEqual (self.currentPlaylist.filterExpression) {
            self.currentPlaylist.set (filterExpression: filterText)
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
        if count < from { return subListPlayables }
        
        for index in from...to {
            subListPlayables.append (listPlayables[index])
        }
        
        return subListPlayables
    }

    // This function is the public version of getListPlayables
    @discardableResult
    public func getListPlayables (filterText: String) -> [ListPlayable] {
        self.setfilterExpression (filterText: filterText)
        return getListPlayables ()
    }
    
    // This is a convenience function to be used is a lightweight alternative to getListPlayables.
    public func getPlayables () -> [Playable]? {
        return self.currentPlaylist.getPlayables ()
    }

    public func getListPlayableGroups (filterText: String) -> [ListPlayableGroup] {
        self.setfilterExpression (filterText: filterText)
        return getListPlayableGroups ()
    }

    private func sortListPlayables () {
        if self.listPlayables == nil { return }
        self.listPlayables = ListPlayable.sort (listPlayables: self.listPlayables, sortOrder: self.sortOrder, groupBy: self.groupBy, settings: settings)
    }
    
    private func updateIsPlaying () {
        let isPlaying = self.selectedListPlayable != nil && self.selectedListPlayable!.playable.isPlaying ()
        self.isPlaying = isPlaying
    }
    
    public func play (fromStart: Bool, userInitiated: Bool = true) {
        // If paused by the user, but play is not initiated by user, then do nothing
        if userInitiatedPause && !userInitiated { return }
        
        guard let selectedListPlayable else { return }
        let selectedPlayable = selectedListPlayable.playable
        
        if previousListPlayable != nil && selectedListPlayable != previousListPlayable {
            previousListPlayable!.playable.stop ()
        }
        
        let audioLocation = self.settings.audioLocationModel.currentAudioLocation
        let speakerType = self.settings.speakerTypeModel.currentSpeakerType
        let eqBoosts = self.settings.eqBoosts
        let audioSettings = AudioSettings (audioLocation: audioLocation, speakerType: speakerType, eqBoosts: eqBoosts)
        
        if fromStart {
            selectedPlayable.prepareToPlay ()
        }
            
        selectedPlayable.play (userInitiated: userInitiated, audioSettings: audioSettings)
        self.updateIsPlaying ()
        self.updateNowPlayingInfo ()

        if self.previousListPlayable != self.selectedListPlayable || fromStart {
            self.updateLastPlayTime (listPlayable: self.previousListPlayable)
            self.previousListPlayable = self.selectedListPlayable
        }
        
        self.userInitiatedPause = false
        
        self.registerPlaybackObservers ()
    }
    
    @objc private func handleFinishedPlaying (notification: NSNotification) {
        self.incrementSelectedPlayCount (propagateChange: true)

        if self.repeatCurrent {
            self.play (fromStart: true)
        } else {
            self.playNext ()
        }
    }
    
    @objc private func handleMediaControllerPlayNext (notification: NSNotification) {
        self.playNext ()
    }
    
    @objc private func handleMediaControllerPlayPrevious (notification: NSNotification) {
        self.playPrevious ()
    }
    
    @objc private func handleMediaControllerPlay (notification: NSNotification) {
        self.play (fromStart: false)
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPlay, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector(self.handleMediaControllerPause), name: .mediaControllerPause, object: nil)
    }
    
    @objc private func handleMediaControllerPause (notification: NSNotification) {
        self.pause ()
        NotificationCenter.default.removeObserver (self, name: .mediaControllerPause, object: nil)
        NotificationCenter.default.addObserver (self, selector: #selector (self.handleMediaControllerPlay), name: .mediaControllerPlay, object: nil)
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
        let audioSettings = AudioSettings (audioLocation: audioLocation, speakerType: speakerType, eqBoosts: eqBoosts)
        selectedListPlayable.playable.playAt (atTime: atTime, audioSettings: audioSettings)
        
        // Update NowPlayingInfo, since atTime shown needs to be updated
        self.updateNowPlayingInfo ()
    }

    public func pause (userInitiated: Bool = true) {
        guard let selectedListPlayable else { return }
        if !isPlaying { return }                // If already paused, then there is nothing to do
        
        selectedListPlayable.playable.pause (userInitiated: userInitiated)
        self.updateIsPlaying ()
        self.updateNowPlayingInfo ()
        self.userInitiatedPause = userInitiated
    }
    
    private func isExpanded (id: Int) -> Bool {
        guard let listPlayables else { return false }
        guard let listPlayableGroup = listPlayables[id].listPlayableGroup else { return false }
        return listPlayableGroup.isExpanded
    }
    
    private func setAndPlay (newListPlayable: ListPlayable) {
        guard let selectedListPlayable else {
            AppLog.info ("selectedListPlayable is nil")
            return
        }
        
        if newListPlayable != selectedListPlayable {
            // Observers are kept for the lifetime of playback session; no per-track removal.

            self.selectedListPlayable = newListPlayable
            play (fromStart: true)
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
            } else if newId >= count {
                newId = count - 1
            }
        }
        
        return (newId, recircle)
    }
    
    private func playNextOrPrevious (playNext: Bool) {
        guard let selectedListPlayable else {
            AppLog.info ("selectedListPlayable is nil")
            return
        }
        
        let listPlayables = self.getListPlayables ()
        let count = listPlayables.count
        if count <= 0 { return }
        
        var playId = selectedListPlayable.positionID
        repeat {
            let (newId, _) = getNextOrPreviousId (currentId: playId, count: count, playNext: playNext)
            if newId == selectedListPlayable.positionID { break }
            
            playId = newId
        } while !isExpanded (id: playId)
                 
        setAndPlay (newListPlayable: listPlayables[playId])
    }
    
    public func playNext () {
        playNextOrPrevious (playNext: true)
    }

    public func playPrevious () {
        // We play previous only within the first few seconds (defined by settings.playPreviousThreshold) of the current song,
        /// otherwise restart the current song.
        if let selectedListPlayable, selectedListPlayable.playable.getCurrentTime () < settings.playPreviousThreshold {
            playNextOrPrevious (playNext: false)
        } else {
            // Restart the current song
            play (fromStart: true)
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
            AppLog.error ("Unexpected currentGroup nil")
            return currentId    // Not sure what to do if currentGroup is nil. Unexpected condition
        }
        
        return currentGroup.from
    }

    private func playNextOrPreviousGroup (playNext: Bool) {
        guard let selectedListPlayable else {
            AppLog.info ("selectedPlayable is nil")
            return
        }
        
        let listPlayables = self.getListPlayables ()
        let count = listPlayables.count
        if count <= 0 { return }
        
        let newId = getNextOrPreviousGroupId (currentId: selectedListPlayable.positionID, listPlayables: listPlayables, groupBy: groupBy, playNext: playNext)
        if playNext {
            setAndPlay (newListPlayable: listPlayables[newId])
            return
        }
        
        // If !playNext (i.e. playPrevious), we need to traverse to the top of the group
        let topId = getTopGroupId (currentId: newId, listPlayables: listPlayables)
        setAndPlay (newListPlayable: listPlayables[topId])
    }
    
    public func playNextGroup () {
        playNextOrPreviousGroup (playNext: true)
    }
    
    public func playPreviousGroup () {
        playNextOrPreviousGroup (playNext: false)
    }
    
    // This is not relevant for MPMusicPlayerController. It has its own mind.
    // TBD: Move code into PlayableItem & then let each Item type decide to update accordingly.
    private func updateNowPlayingInfo () {
        guard let selectedListPlayable else { return }

        // Merge with existing info so we don't lose fields (e.g., artwork) set previously
        var nowPlayingInfo = MPNowPlayingInfoCenter.default ().nowPlayingInfo ?? [String: Any]()

        // Static metadata
        nowPlayingInfo[MPMediaItemPropertyTitle] = selectedListPlayable.playable.playableItem.getTitle ()
        nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = selectedListPlayable.playable.playableItem.getProperty(property: .Album)
        nowPlayingInfo[MPMediaItemPropertyArtist] = selectedListPlayable.playable.playableItem.getProperty(property: .Artist)

        // Duration and timing
        let duration = selectedListPlayable.playable.getDuration ()
        let currentTime = selectedListPlayable.playable.getCurrentTime ()
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = duration
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime

        // Playback state (critical for OS play/pause button state)
        // nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = self.isPlaying ? 1.0 : 0.0
        // nowPlayingInfo[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0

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
    
    public func isSelectedLikedImageName () -> String {
        return self.isLikedOrDisliked == .Like ? "hand.thumbsup.fill" : "hand.thumbsup"
    }
    
    public func isSelectedDislikedImageName () -> String {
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
    
    // Update the last play time for the current playlist.
    // Side effect: AutoGeneratedPlaylist may be created if filterExpression is set.
    private func updateLastPlayTime (listPlayable: ListPlayable?) {
        var lastPlaylist = self.basePlaylist
        
        // If filterExpression is set, then we need to work with a AutoGeneratedPlaylist.
        if let filterExpression = self.currentPlaylist.filterExpression, !filterExpression.isEmpty {
            let playlistName = "\(basePlaylist.name) - \(filterExpression)"
            var autoGeneratedPlaylist: Playlist? = self.playlistManager.getNativePlaylist (playlistName: playlistName)
            if autoGeneratedPlaylist == nil {
                // Create a new AutoGeneratedPlaylist
                autoGeneratedPlaylist = try! self.playlistManager.createAutoGeneratedPlaylist (name: playlistName, basePlaylist: self.basePlaylist, filterExpression: filterExpression, propagateChange: true)
            }
            lastPlaylist = autoGeneratedPlaylist!
        }
        
        // Set the last play time for the playlist.
        let dbKey = lastPlaylist.getDbKey ()
        do {
            let lastPlayTime = try playlistDb?.updatePlaylistLastPlayTime (dbKey: dbKey)
            lastPlaylist.set (lastPlayTime: lastPlayTime, propagateChange: true)
        }
        catch {
            AppLog.error ("Error updating last play time for playlist: \(lastPlaylist.name): \(error)")
        }
        
        // Set the last playtime for the playable
        // public func getCurrentTime () -> TimeInterval { return 0 }
        if let listPlayable {
            let playable = listPlayable.playable
            let playableItem = playable.playableItem
            let playableCurrentTime = playableItem.getCurrentTime ()
            
            // Update last play time of playable if current time is above the threshold time
            if playableCurrentTime > settings.playPreviousThreshold {
                do {
                    let lastPlayablePlayTime = try playlistDb?.updatePlayableLastPlayTime (playableKey: playable.key)
                    playableItem.set (lastPlayTime: lastPlayablePlayTime)
                }
                catch {
                    AppLog.error ("Error updating last play time for playable: \(playable.playableItem.getTitle ()): \(error)")
                }
            }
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
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMediaControllerPause), name: .mediaControllerPause, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMediaControllerPlayNext), name: .mediaControllerPlayNext, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handleMediaControllerPlayPrevious), name: .mediaControllerPlayPrevious, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handlePreviewPlayablePlay), name: .previewPlayablePlay, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.handlePreviewPlayableStop), name: .previewPlayableStop, object: nil)
            didRegisterPlaybackObservers = true
        }
    }
    
    private func unregisterPlaybackObservers () {
        if didRegisterPlaybackObservers {
            NotificationCenter.default.removeObserver (self, name: .finishedPlaying, object: nil)
            NotificationCenter.default.removeObserver (self, name: .mediaControllerPlayNext, object: nil)
            NotificationCenter.default.removeObserver (self, name: .mediaControllerPlayPrevious, object: nil)
            NotificationCenter.default.removeObserver (self, name: .mediaControllerPause, object: nil)
            NotificationCenter.default.removeObserver (self, name: .mediaControllerPlay, object: nil)
            NotificationCenter.default.removeObserver (self, name: .previewPlayablePlay, object: nil)
            NotificationCenter.default.removeObserver (self, name: .previewPlayableStop, object: nil)
            didRegisterPlaybackObservers = false
        }
    }
    
    // TBD - need to call stopPlaybackSession. There isn't a notion of a session yet.
    public func stopPlaybackSession () {
        selectedListPlayable?.playable.stop ()
        updateIsPlaying ()
        unregisterPlaybackObservers ()
    }
}

public extension Notification.Name {
    static let basePlaylistChange = Notification.Name ("basePlaylistChange")
    static let playablesSortOrderChange = Notification.Name ("playablesSortOrderChange")
    static let playablesGroupExpansionChange = Notification.Name ("playablesGroupExpansionChange")
    static let playablesSelectedChange = Notification.Name ("playablesSelectedChange")
    static let playablesSelectedLikeDislikeChange = Notification.Name ("playablesSelectedLikeDislikeChange")
    static let playablesSelectedPlayCountChange = Notification.Name ("playablesSelectedPlayCountChange")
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

