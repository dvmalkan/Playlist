import Testing
@testable import Playlist

@Suite("Playlist")
struct Playlist {
    
    private func getAllPlaylist () -> StaticPlaylist {
        return extractMusicItemsFromPath (path:"/Users/deepakmalkan/Music/Music/Media.localized")
    }
    
    private func getPlaylistManager () -> PlaylistManager {
        let allPlaylist = getAllPlaylist ()
        
        return PlaylistManager (allPlaylist: allPlaylist)
    }
    
    @Test func testAllPlaylist () async throws {
        let allPlaylist = getAllPlaylist ()
        #expect (allPlaylist.getPlayables() != nil)
    }
    
    @Test func testPlaylistManager () async throws {
        let playlistManager = getPlaylistManager ()
        #expect (playlistManager != nil)
    }
    
    @Test func testDynamicPlaylist () async throws {
        let playlistManager = getPlaylistManager ()
        #expect (playlistManager != nil)
        
        let allPlaylist = playlistManager.allPlaylist
        #expect (allPlaylist != nil)
        
        if #available(iOS 15, *) {
            await allPlaylist.loadMetadata ()
        } else {
            // No fallback on earlier versions
            #expect (Bool(false))
        }
        
        let dynamicPlaylist = DynamicPlaylist (name: "Lata", basePlaylist: allPlaylist, filterExpression: "Lata")
        let dynamicPlayables = dynamicPlaylist.getPlayables ()
        #expect(dynamicPlayables != nil)
        #expect(dynamicPlayables!.count > 0)
        
        let playable = dynamicPlayables![0]
        #expect(playable != nil)
        playable.play ()
    }
    
    private func openOrCreateDb () throws -> PlaylistDb {
        let playlistDb = PlaylistDb (dbName: "/Users/deepakmalkan/testdata/playlistdb")
        try playlistDb.openOrCreate ()
        
        return playlistDb
    }
    
    @Test func testCreateDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
        
    }
    
    @Test func testCreateEmptyStaticPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createStaticPlaylist (playlistName: "sss")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateEmptyDynamicPlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "ddd")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testCreateStaticPlaylistDb1 () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    @Test func testCreateStaticPlaylistDb2 () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createStaticPlaylist (playlistName: "s1")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            try playlistDb.createStaticPlaylist (playlistName: "s2")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s2", playableName: "track01")
            try playlistDb.addStaticPlaylistPlayable (playlistName: "s2", playableName: "track03")
            
            try playlistDb.removeStaticPlaylistPlayable (playlistName: "s1", playableName: "track02")
            
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testCreateDynamicPlaylistDb1 () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "d1")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d1", filterExpression: "dd1")
            
            try playlistDb.createStaticPlaylist (playlistName: "d2")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }
    
    @Test func testCreateDynamicPlaylistDb2 () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "d1", filterExpression: "dd1")
            
            try playlistDb.createStaticPlaylist (playlistName: "d2")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "d2", filterExpression: "dd2")
            playlistDb.close ()
        } catch {
        #expect (Bool(false))
        }
    }

    @Test func testRenamePlaylistDb () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "r1")
            try playlistDb.renamePlaylist(playlistName: "r1", newName: "new_r1")
            playlistDb.close ()
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testUpdateFilterExpression () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "f1")
            try playlistDb.insertDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "fff")
            try playlistDb.updateDynamicPlaylistFilterExpression (playlistName: "f1", filterExpression: "u_fff")
        } catch {
            #expect (Bool(false))
        }
    }
    
    @Test func testDeleteDynamicPlaylist () async throws {
        do {
            let playlistDb = try openOrCreateDb ()
            try playlistDb.createDynamicPlaylist (playlistName: "f1", filterExpression: "ff1")
            try playlistDb.createDynamicPlaylist (playlistName: "f2", filterExpression: "ff2")
            
            try playlistDb.deletePlaylist(playlistName: "f1")
        } catch {
            #expect (Bool(false))
        }
    }
}
