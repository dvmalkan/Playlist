//
//  SettingActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 9/7/26.
//
import Foundation

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetGroupBySettingsAction: BaseAction {
    private let groupByString: String

    public override var name: String { "Group By: \(groupByString)" }
    
    public init (groupByString: String) {
        self.groupByString = groupByString
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        try playlistSettings.set (currentGroupByString: self.groupByString, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetEqBassBoostAction: BaseAction {
    private let eqBassBoost: Float

    public override var name: String { "EQ Bass Boost: \(eqBassBoost)" }
    
    public init (eqBassBoost: Float) {
        self.eqBassBoost = eqBassBoost
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (eqBassBoost: eqBassBoost, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetEqMidBoostAction: BaseAction {
    private let eqMidBoost: Float

    public override var name: String { "EQ Mid Boost: \(eqMidBoost)" }
    
    public init (eqMidBoost: Float) {
        self.eqMidBoost = eqMidBoost
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (eqMidBoost: eqMidBoost, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetEqTrebleBoostAction: BaseAction {
    private let eqTrebleBoost: Float

    public override var name: String { "EQ Treble Boost: \(eqTrebleBoost)" }
    
    public init (eqTrebleBoost: Float) {
        self.eqTrebleBoost = eqTrebleBoost
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (eqTrebleBoost: eqTrebleBoost, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetVocalReductionFactorAction: BaseAction {
    private let vocalReductionFactor: Float

    public override var name: String { "Vocal Reduction Factor: \(vocalReductionFactor)" }
    
    public init (vocalReductionFactor: Float) {
        self.vocalReductionFactor = vocalReductionFactor
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (vocalReductionFactor: vocalReductionFactor, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetPitchAdjustmentFactorAction: BaseAction {
    private let pitchAdjustmentFactor: Float

    public override var name: String { "Pitch Adjustment Factor: \(pitchAdjustmentFactor)" }
    
    public init (pitchAdjustmentFactor: Float) {
        self.pitchAdjustmentFactor = pitchAdjustmentFactor
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (pitchAdjustmentFactor: pitchAdjustmentFactor, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetSpeedAdjustmentFactorAction: BaseAction {
    private let speedAdjustmentFactor: Float

    public override var name: String { "Speed Adjustment Factor: \(speedAdjustmentFactor)" }
    
    public init (speedAdjustmentFactor: Float) {
        self.speedAdjustmentFactor = speedAdjustmentFactor
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (speedAdjustmentFactor: speedAdjustmentFactor, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetPrioritizePlayHistoryAction: BaseAction {
    private let prioritizePlayHistory: Bool

    public override var name: String { "Prioritize Play History: \(prioritizePlayHistory)" }
    
    public init (prioritizePlayHistory: Bool) {
        self.prioritizePlayHistory = prioritizePlayHistory
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (prioritizePlayHistory: prioritizePlayHistory, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetPrioritizeLikeDislikeAction: BaseAction {
    private let prioritizeLikeDislike: Bool

    public override var name: String { "Prioritize Like Dislike: \(prioritizeLikeDislike)" }
    
    public init (prioritizeLikeDislike: Bool) {
        self.prioritizeLikeDislike = prioritizeLikeDislike
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (prioritizeLikeDislike: prioritizeLikeDislike, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetSortShuffleFactorAction: BaseAction {
    private let sortShuffleFactor: Double

    public override var name: String { "Set Sort Shuffle Factor: \(sortShuffleFactor)" }
    
    public init (sortShuffleFactor: Double) {
        self.sortShuffleFactor = sortShuffleFactor
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.set (sortShuffleFactor: sortShuffleFactor, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetCreateAutoGeneratedPlaylistAction: BaseAction {
    private let createAutoGeneratedPlaylist: Bool

    public override var name: String { "Create Auto Generated Playlist: \(createAutoGeneratedPlaylist)" }
    
    public init (createAutoGeneratedPlaylist: Bool) {
        self.createAutoGeneratedPlaylist = createAutoGeneratedPlaylist
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.createAutoGeneratedPlaylists = createAutoGeneratedPlaylist
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetLoadAppleMusicPlaylistsAction: BaseAction {
    private let loadAppleMusicPlaylists: Bool

    public override var name: String { "Load Apple Music Playlists: \(loadAppleMusicPlaylists)" }
    
    public init (loadAppleMusicPlaylists: Bool) {
        self.loadAppleMusicPlaylists = loadAppleMusicPlaylists
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.loadAppleMusicPlaylists = loadAppleMusicPlaylists
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetLoadSampleDatasetAction: BaseAction {
    private let loadSampleDataset: Bool

    public override var name: String { "Load Sample Dataset: \(loadSampleDataset)" }
    
    public init (loadSampleDataset: Bool) {
        self.loadSampleDataset = loadSampleDataset
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.loadSampleDataset = loadSampleDataset
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetLogDiagnosticsAction: BaseAction {
    private let logDiagnostics: Bool

    public override var name: String { "Log Diagnostics: \(logDiagnostics)" }
    
    public init (logDiagnostics: Bool) {
        self.logDiagnostics = logDiagnostics
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        playlistSettings.logDiagnostics = logDiagnostics
    }
}

