import AppKit
import SwiftUI

enum Selection: Int, CaseIterable, Codable {
    case all = 3, single = 2, multi = 1
    var label: String {
        switch self {
        case .all: return "完整测试"
        case .single: return "仅单线程"
        case .multi: return "仅多线程"
        }
    }
    var seconds: Int { self == .all ? 20 : 10 }
}

struct Machine: Codable, Equatable {
    var name: String
    var cores: Int
    var threads: Int
    var architecture: String
    var os: String
    var ramGB: Int
    var summary: String { "\(cores) 核心  ·  \(threads) 线程  ·  \(ramGB) GB 内存  ·  \(architecture)" }

    private static func sys(_ key: String) -> String {
        var size = 0
        guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0 else { return "" }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname(key, &bytes, &size, nil, 0) == 0 else { return "" }
        return String(cString: bytes).split(separator:" ").joined(separator:" ")
    }
    static let current: Machine = {
        var val: Int32 = 0, len = MemoryLayout<Int32>.size
        _ = sysctlbyname("hw.physicalcpu", &val, &len, nil, 0)
        #if arch(arm64)
        let arch = "arm64"
        #else
        var translated: Int32 = 0
        _ = sysctlbyname("sysctl.proc_translated", &translated, &len, nil, 0)
        let arch = translated == 1 ? "x86_64 (Rosetta)" : "x86_64"
        #endif
        let hw = sys("machdep.cpu.brand_string")
        let p = ProcessInfo.processInfo
        let os = p.operatingSystemVersion
        return Machine(name: hw.isEmpty ? sys("hw.model") : hw, cores: val > 0 ? Int(val) : p.processorCount,
                       threads: p.activeProcessorCount, architecture: arch,
                       os: "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
                       ramGB: Int(p.physicalMemory >> 30))
    }()
}

struct Measurement: Codable {
    var rows: [UInt32]
    var seconds: Double
    var pixels: UInt64 { rows.reduce(UInt64(0)) { $0 + UInt64($1) } * 1024 }
    var score: Double { seconds > 0 ? Double(pixels) / (seconds * 1000) : 0 }
    var display: String { String(format: "%.1f", score) }
    var trace: [Double] { rows.prefix(min(Int(CB_BUCKETS), Int(seconds*5))).map { Double($0) * 1024 / 200 } }
    var done: Bool { seconds >= 10 }
    var valid: Bool { done && pixels > 0 }
}

struct Record: Identifiable, Codable {
    let id: UUID
    var date: Date
    let machine: Machine
    let selection: Selection
    var single: Measurement?
    var multi: Measurement?
    var elapsed: Double { (single?.seconds ?? 0) + (multi?.seconds ?? 0) }
    var factor: String? {
        guard let s = single, let m = multi, s.valid && m.valid else { return nil }
        return String(format: "%.2f×", m.score / s.score)
    }
    var valid: Bool {
        (selection == .single || multi?.valid == true) && (selection == .multi || single?.valid == true)
    }
    var timestamp: String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df.string(from:date)
    }
    var report: String {
        var lines = ["CloudBench 1.0  ·  \(selection.label)  ·  \(timestamp)", machine.name, machine.summary + "  ·  " + machine.os]
        if let s = single { lines.append("单线程  \(s.display)  (\(s.pixels) 像素 / 10000 ms)") }
        if let m = multi { lines.append("多线程  \(m.display)  (\(m.pixels) 像素 / 10000 ms，\(machine.threads) 线程)") }
        if let f = factor { lines.append("多线程倍率  " + f) }
        lines.append("参考 CPU-Z Bench 17.01.64 算法的独立实现，分数为像素/毫秒。建议仅与同版本 CloudBench 对比。")
        return lines.joined(separator:"\n")
    }
}

private final class Session: @unchecked Sendable {
    let task: OpaquePointer
    let initial: Record
    init?(_ selection: Selection) {
        let machine = Machine.current
        guard let t = cb_create(Int32(machine.threads), Int32(selection.rawValue)) else { return nil }
        task = t
        initial = Record(id: UUID(), date: Date(), machine: machine, selection: selection)
    }
    deinit { cb_release(task) }
    func sample(_ phase: Int32) -> Measurement? {
        var rows = [UInt32](repeating:0, count:Int(CB_BUCKETS))
        let elapsed = cb_read(task, phase, &rows)
        if elapsed == 0 { return nil }
        return Measurement(rows: rows, seconds: Double(elapsed) / 1e9)
    }
    func snapshot() -> Record {
        var r = initial
        r.multi = sample(0)
        r.single = sample(1)
        return r
    }
}

final class BenchModel: ObservableObject {
    @Published var mode: Selection = .all
    @Published private(set) var history: [Record] = []
    @Published private(set) var previous: Record?
    @Published private(set) var live: Record?
    @Published private(set) var stopping = false
    @Published var notation: String?
    @Published var copied = false
    @Published var error: String?
    @Published var historyOpen = false
    @Published var infoOpen = false
    private let storage = "CloudBench.Results.v1.scalar"
    private var session: Session?
    private var refresh: Timer?
    private var power: NSObjectProtocol?
    private var lastCopy = UUID()
    var running: Bool { live != nil }
    var displayed: Record? { live ?? previous }
    var measuringSingle: Bool { live?.single != nil || (running && mode == .single) }
    init() {
        if let data = UserDefaults.standard.data(forKey: storage),
           let records = try? JSONDecoder().decode([Record].self, from: data) {
            history = records.filter { $0.valid }
            previous = history.first { $0.machine == Machine.current }
        }
    }
    func run() {
        guard session == nil else { return }
        guard let s = Session(mode) else { error = "无法为测试分配资源，请稍后重试。"; return }
        session = s
        notation = nil
        copied = false
        stopping = false
        live = s.initial
        power = ProcessInfo.processInfo.beginActivity(options:[.userInitiated, .idleSystemSleepDisabled], reason:"运行 CPU 性能测试")
        let timer = Timer(timeInterval: 0.16, repeats:true) { [weak self, weak s] _ in
            guard let self = self, let s = s, self.session === s else { return }
            self.live = s.snapshot()
        }
        refresh = timer
        RunLoop.main.add(timer, forMode:.common)
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let status = cb_run(s.task)
            DispatchQueue.main.async {
                self?.finish(s, status: status)
            }
        }
    }
    private func finish(_ s: Session, status: Int32) {
        guard session === s else { return }
        refresh?.invalidate()
        refresh = nil
        if let token = power { ProcessInfo.processInfo.endActivity(token); power = nil }
        var r = s.snapshot()
        r.date = Date()
        if stopping || status == 1 {
            notation = previous != nil ? "已停止，保留上次成绩" : "已停止，未保存成绩"
        } else if status != 0 || !r.valid {
            error = status == -2 ? "像素计算自检失败，本次结果未保存。" : "测试未能正常完成，请关闭其他高负载应用后重试。"
        } else {
            previous = r
            history = Array(([r] + history).prefix(30))
            if let data = try? JSONEncoder().encode(history) {
                UserDefaults.standard.set(data,forKey:storage)
            }
        }
        session = nil
        stopping = false
        live = nil
    }
    func stop() {
        guard let s = session else { return }
        stopping = true
        cb_cancel(s.task)
    }
    func select(_ r: Record) {
        guard !running else { return }
        previous = r
        mode = r.selection
        copied = false
        notation = nil
        historyOpen = false
    }
    func clearHistory() {
        guard !running else { return }
        history = []
        previous = nil
        copied = false
        notation = nil
        UserDefaults.standard.removeObject(forKey:storage)
    }
    func copyResult() {
        guard let r = previous, !running else { return }
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setString(r.report, forType:.string) else { return }
        copied = true
        let id = UUID()
        lastCopy = id
        DispatchQueue.main.asyncAfter(deadline:.now()+1.8) { [weak self] in
            if self?.lastCopy == id { self?.copied = false }
        }
    }
}
