import MusadoraKit
import Testing

struct MusicCatalogRatingPublicAPITests {
  @Test
  func catalogRatingResponseRejectsEmptyIDs() async throws {
    let request = MusicCatalogRatingRequest(with: [], item: .song)

    await #expect(throws: MusadoraKitError.idMissing) {
      _ = try await request.response()
    }
  }
}
