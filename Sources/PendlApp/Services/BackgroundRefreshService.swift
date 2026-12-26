import BackgroundTasks
import Foundation
import PendlCore
import WidgetKit

enum BackgroundRefreshService {
    static func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: PendlConstants.backgroundRefreshTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleAppRefresh(task: refreshTask)
        }
    }

    static func scheduleNextRefresh(after interval: TimeInterval = 15 * 60) {
        let request = BGAppRefreshTaskRequest(identifier: PendlConstants.backgroundRefreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: max(10 * 60, interval))
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Scheduling fails silently on Simulator without entitlement or if background refresh is disabled.
        }
    }

    private static func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleNextRefresh()

        let workTask = Task {
            let store = SharedStore.shared
            let config = store.loadConfiguration()
            guard let resolved = ProfileResolver.resolve(configuration: config) else {
                task.setTaskCompleted(success: true)
                return
            }

            let repo = DepartureRepository(store: store)
            let snapshots = await repo.loadDepartures(
                for: resolved.profile.routes,
                count: 12,
                forceRefresh: true
            )
            WidgetCenter.shared.reloadAllTimelines()

            let hadSuccess = snapshots.values.contains { $0.errorMessage == nil }
            task.setTaskCompleted(success: hadSuccess || snapshots.isEmpty)
        }

        task.expirationHandler = {
            workTask.cancel()
        }
    }
}
