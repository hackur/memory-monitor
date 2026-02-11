import Foundation
import Combine

// MARK: - Data Models

struct ProcessMemoryInfo: Identifiable {
    let id = UUID()
    let pid: pid_t
    let name: String
    let bundle: String
    let memory: UInt64           // Resident memory (bytes)
    let virtualMemory: UInt64    // Virtual memory (bytes)
    let percentage: Double
    let icon: NSImage?
    let threads: Int32
    let cpuUsage: Double         // CPU percentage
    let pageIns: UInt64          // Page-ins (indicates swapping)
}

struct ProcessDetailInfo {
    let pid: pid_t
    let name: String
    let bundle: String
    let path: String
    let parentPID: pid_t
    let startTime: Date?
    let residentMemory: UInt64
    let virtualMemory: UInt64
    let compressedMemory: UInt64
    let threads: Int32
    let cpuUsage: Double
    let openFiles: Int32
    let memoryRegions: Int32
    let pageIns: UInt64
    let pageFaults: UInt64
}

struct MemoryStats: Equatable {
    let totalMemory: UInt64
    let usedMemory: UInt64
    let availableMemory: UInt64
    let wiredMemory: UInt64
    let compressedMemory: UInt64
    let appMemory: UInt64
    let cachedFiles: UInt64
    let usedPercentage: Double
    let pressure: MemoryPressure
    
    var usedMemoryGB: Double {
        Double(usedMemory) / 1_073_741_824  // Use proper GiB
    }
    
    var totalMemoryGB: Double {
        Double(totalMemory) / 1_073_741_824
    }
    
    var availableMemoryGB: Double {
        Double(availableMemory) / 1_073_741_824
    }
}

enum MemoryPressure: String {
    case nominal = "Normal"
    case warn = "Elevated"
    case critical = "Critical"
    
    var color: String {
        switch self {
        case .nominal: return "green"
        case .warn: return "yellow"
        case .critical: return "red"
        }
    }
}

// MARK: - Memory Monitor

class MemoryMonitor: NSObject, ObservableObject {
    @Published var memoryStats = MemoryStats(
        totalMemory: 0,
        usedMemory: 0,
        availableMemory: 0,
        wiredMemory: 0,
        compressedMemory: 0,
        appMemory: 0,
        cachedFiles: 0,
        usedPercentage: 0,
        pressure: .nominal
    )
    
    @Published var topProcesses: [ProcessMemoryInfo] = []
    @Published var allProcesses: [ProcessMemoryInfo] = []  // Full list
    @Published var selectedProcessDetail: ProcessDetailInfo?
    @Published var processLimit: Int = 8  // User configurable
    
    private var timer: Timer?
    private let updateInterval: TimeInterval = 1.5
    
    override init() {
        super.init()
    }
    
    func startMonitoring() {
        updateMemoryInfo()
        
        timer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { [weak self] _ in
            self?.updateMemoryInfo()
        }
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }
    
    func selectProcess(_ process: ProcessMemoryInfo) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let detail = self?.getProcessDetail(pid: process.pid, name: process.name, bundle: process.bundle)
            DispatchQueue.main.async {
                self?.selectedProcessDetail = detail
            }
        }
    }
    
    func clearSelection() {
        selectedProcessDetail = nil
    }
    
    func setProcessLimit(_ limit: Int) {
        processLimit = limit
        topProcesses = Array(allProcesses.prefix(limit))
    }
    
    private func updateMemoryInfo() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let stats = self?.getMemoryStats() ?? MemoryStats(
                totalMemory: 0,
                usedMemory: 0,
                availableMemory: 0,
                wiredMemory: 0,
                compressedMemory: 0,
                appMemory: 0,
                cachedFiles: 0,
                usedPercentage: 0,
                pressure: .nominal
            )
            
            let processes = self?.getAllProcessesByMemory() ?? []
            let limit = self?.processLimit ?? 8
            
            DispatchQueue.main.async {
                self?.memoryStats = stats
                self?.allProcesses = processes
                self?.topProcesses = Array(processes.prefix(limit))
            }
        }
    }
    
    // MARK: - System Memory Stats
    
    private func getMemoryStats() -> MemoryStats {
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        
        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        
        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        
        guard result == KERN_SUCCESS else {
            return MemoryStats(totalMemory: 0, usedMemory: 0, availableMemory: 0,
                             wiredMemory: 0, compressedMemory: 0, appMemory: 0,
                             cachedFiles: 0, usedPercentage: 0, pressure: .nominal)
        }
        
        let physicalMemory = ProcessInfo.processInfo.physicalMemory
        
        let freeMemory = UInt64(vmStats.free_count) * UInt64(pageSize)
        let activeMemory = UInt64(vmStats.active_count) * UInt64(pageSize)
        let inactiveMemory = UInt64(vmStats.inactive_count) * UInt64(pageSize)
        let wiredMemory = UInt64(vmStats.wire_count) * UInt64(pageSize)
        let compressedMemory = UInt64(vmStats.compressor_page_count) * UInt64(pageSize)
        let cachedFiles = UInt64(vmStats.external_page_count) * UInt64(pageSize)
        
        // App Memory = Active + Inactive - Cached
        let appMemory = activeMemory + inactiveMemory - cachedFiles
        
        let usedMemory = activeMemory + inactiveMemory + wiredMemory
        let usedPercentage = (Double(usedMemory) / Double(physicalMemory)) * 100
        
        // Memory pressure calculation
        let pressure: MemoryPressure
        let freePercentage = (Double(freeMemory) / Double(physicalMemory)) * 100
        if freePercentage < 5 || compressedMemory > physicalMemory / 4 {
            pressure = .critical
        } else if freePercentage < 15 || compressedMemory > physicalMemory / 8 {
            pressure = .warn
        } else {
            pressure = .nominal
        }
        
        return MemoryStats(
            totalMemory: physicalMemory,
            usedMemory: usedMemory,
            availableMemory: freeMemory + inactiveMemory,
            wiredMemory: wiredMemory,
            compressedMemory: compressedMemory,
            appMemory: appMemory,
            cachedFiles: cachedFiles,
            usedPercentage: min(usedPercentage, 100),
            pressure: pressure
        )
    }
    
    // MARK: - Process List
    
    private func getAllProcessesByMemory() -> [ProcessMemoryInfo] {
        var processes: [ProcessMemoryInfo] = []
        
        let workspace = NSWorkspace.shared
        let runningApps = workspace.runningApplications
        
        for app in runningApps {
            guard let processIdentifier = app.processIdentifier as pid_t? else { continue }
            
            var info = proc_taskinfo()
            let infoSize = MemoryLayout<proc_taskinfo>.size
            let result = proc_pidinfo(processIdentifier, PROC_PIDTASKINFO, 0, &info, Int32(infoSize))
            
            guard result == infoSize else { continue }
            
            let memoryUsage = UInt64(info.pti_resident_size)
            let virtualMemory = UInt64(info.pti_virtual_size)
            let memoryPercentage = (Double(memoryUsage) / Double(memoryStats.totalMemory)) * 100
            
            // CPU calculation (simplified)
            let cpuUsage = Double(info.pti_total_user + info.pti_total_system) / 1_000_000_000.0
            
            if memoryUsage > 0 {
                processes.append(ProcessMemoryInfo(
                    pid: processIdentifier,
                    name: app.localizedName ?? "Unknown",
                    bundle: app.bundleIdentifier ?? "unknown.bundle",
                    memory: memoryUsage,
                    virtualMemory: virtualMemory,
                    percentage: memoryPercentage,
                    icon: app.icon,
                    threads: info.pti_threadnum,
                    cpuUsage: cpuUsage,
                    pageIns: UInt64(info.pti_pageins)
                ))
            }
        }
        
        return processes.sorted { $0.memory > $1.memory }
    }
    
    // MARK: - Process Detail
    
    private func getProcessDetail(pid: pid_t, name: String, bundle: String) -> ProcessDetailInfo? {
        var info = proc_taskinfo()
        let infoSize = MemoryLayout<proc_taskinfo>.size
        let result = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, Int32(infoSize))
        
        guard result == infoSize else { return nil }
        
        // Get process path (MAXPATHLEN * 4 = 4096)
        var pathBuffer = [CChar](repeating: 0, count: 4096)
        proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        let path = String(cString: pathBuffer)
        
        // Get BSD info for parent PID and start time
        var bsdInfo = proc_bsdinfo()
        let bsdSize = MemoryLayout<proc_bsdinfo>.size
        let bsdResult = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, Int32(bsdSize))
        
        var parentPID: pid_t = 0
        var startTime: Date? = nil
        
        if bsdResult == bsdSize {
            parentPID = pid_t(bsdInfo.pbi_ppid)
            startTime = Date(timeIntervalSince1970: TimeInterval(bsdInfo.pbi_start_tvsec))
        }
        
        // Get file descriptor count
        var fdInfo = proc_fdinfo()
        let fdCount = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fdInfo, Int32(MemoryLayout<proc_fdinfo>.size))
        let openFiles = fdCount / Int32(MemoryLayout<proc_fdinfo>.size)
        
        // Get region count (VM regions)
        var regionCount: Int32 = 0
        var regionInfo = proc_regioninfo()
        let regionSize = MemoryLayout<proc_regioninfo>.size
        var address: UInt64 = 0
        while true {
            let regionResult = proc_pidinfo(pid, PROC_PIDREGIONINFO, address, &regionInfo, Int32(regionSize))
            if regionResult <= 0 { break }
            regionCount += 1
            address = regionInfo.pri_address + regionInfo.pri_size
            if address == 0 { break }
        }
        
        return ProcessDetailInfo(
            pid: pid,
            name: name,
            bundle: bundle,
            path: path,
            parentPID: parentPID,
            startTime: startTime,
            residentMemory: UInt64(info.pti_resident_size),
            virtualMemory: UInt64(info.pti_virtual_size),
            compressedMemory: 0, // Not easily available per-process
            threads: info.pti_threadnum,
            cpuUsage: Double(info.pti_total_user + info.pti_total_system) / 1_000_000_000.0,
            openFiles: max(openFiles, 0),
            memoryRegions: regionCount,
            pageIns: UInt64(info.pti_pageins),
            pageFaults: UInt64(info.pti_faults)
        )
    }
}

// MARK: - Helper Extensions

extension UInt64 {
    var memoryString: String {
        let bytes = Double(self)
        
        if bytes >= 1_073_741_824 {  // 1 GiB
            return String(format: "%.1f GB", bytes / 1_073_741_824)
        } else if bytes >= 1_048_576 {  // 1 MiB
            return String(format: "%.0f MB", bytes / 1_048_576)
        } else if bytes >= 1024 {
            return String(format: "%.0f KB", bytes / 1024)
        } else {
            return String(format: "%.0f B", bytes)
        }
    }
    
    var memoryStringDetailed: String {
        let bytes = Double(self)
        
        if bytes >= 1_073_741_824 {
            return String(format: "%.2f GB", bytes / 1_073_741_824)
        } else if bytes >= 1_048_576 {
            return String(format: "%.1f MB", bytes / 1_048_576)
        } else if bytes >= 1024 {
            return String(format: "%.1f KB", bytes / 1024)
        } else {
            return String(format: "%.0f B", bytes)
        }
    }
}

extension Date {
    var uptimeString: String {
        let interval = Date().timeIntervalSince(self)
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        
        if hours > 24 {
            let days = hours / 24
            return "\(days)d \(hours % 24)h"
        } else if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}
