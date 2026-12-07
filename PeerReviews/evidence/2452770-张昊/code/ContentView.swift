import SwiftUI
import Playgrounds

/// 应用承载入口：把 App 级仓储、采集与管理依赖注入名片夹根界面。
struct ContentView: View {

    let repository: CardRepository
    let captureServices: CardCaptureServices?
    let management: CardManagementServices

    /// 保留既有内存仓储构造方式；不传采集或管理依赖时只使用内存预览依赖。
    init(
        repository: CardRepository,
        captureServices: CardCaptureServices? = nil,
        management: CardManagementServices? = nil
    ) {
        self.repository = repository
        self.captureServices = captureServices
        self.management = management ?? CardManagementServices.makePreview(repository: repository)
    }

    var body: some View {
        CardHolderView(
            repository: repository,
            captureServices: captureServices,
            management: management
        )
        .tint(AppColor.action)
    }
}

#Preview {
    ContentView(repository: InMemoryCardRepository())
}

#Playground {
    _ = 1 + 2
}
