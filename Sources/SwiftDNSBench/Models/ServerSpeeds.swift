import Foundation

/// One server's results across every saved DNS Benchmark run.
struct ServerSpeed {
    var latest: ServerResult // from the newest run that tested it: name, address, protocol, color
    var average: Double      // mean of each run's `score`; a run where it never answered counts at that run's timeout
    var answered: Double     // mean of each run's `successRate`
    var tests: Int

    /// Keyed by server id. `runs` is newest first, as `LibraryStore.runs` is.
    static func all(in runs: [BenchmarkRun]) -> [UUID: ServerSpeed] {
        var scoreSums: [UUID: Double] = [:]
        var rateSums: [UUID: Double] = [:]
        var speeds: [UUID: ServerSpeed] = [:]
        for run in runs where run.kind == .dnsBenchmark {
            for result in run.results where result.attempts > 0 {
                scoreSums[result.id, default: 0] += result.successes > 0 ? result.score : Double(run.timeoutMs)
                rateSums[result.id, default: 0] += result.successRate
                speeds[result.id, default: ServerSpeed(latest: result, average: 0, answered: 0, tests: 0)].tests += 1
            }
        }
        for (id, speed) in speeds {
            let tests = Double(speed.tests)
            speeds[id]?.average = scoreSums[id, default: 0] / tests
            speeds[id]?.answered = rateSums[id, default: 0] / tests
        }
        return speeds
    }
}
