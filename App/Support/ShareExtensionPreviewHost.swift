import NoticeboardKit
import SwiftData
import SwiftUI

#if DEBUG
/// Debug only: the board with the share extension's screen presented over it, reading the sample
/// poster, much as it appears when a poster is shared from Photos. XCUITest cannot drive the
/// system share sheet, so the `-ShowShareExtension` launch argument uses this for screenshots.
/// Add `-FreezeExtraction` to hold the scan mid sweep.
struct ShareExtensionPreviewHost: View {
    @Environment(\.modelContext) private var modelContext
    @State private var isPresented = true
    @State private var failNextSave = LaunchOptions.failFirstShareSave

    var body: some View {
        BoardView()
            .sheet(isPresented: $isPresented) {
                ShareRootView(
                    model: .sample(delay: LaunchOptions.freezeExtraction ? .seconds(3600) : .seconds(2)) { draft, source, poster in
                        if failNextSave {
                            failNextSave = false
                            throw CocoaError(.fileWriteOutOfSpace)
                        }
                        modelContext.insert(draft.makeEvent(source: source, posterImage: poster))
                        try modelContext.saveKeepingAppAwake()
                    },
                    onFinish: { isPresented = false },
                    onCancel: { isPresented = false }
                )
            }
    }
}
#endif
