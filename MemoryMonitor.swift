import Foundation
import Combine

// MARK: - Data Models

struct ProcessMemoryInfo: Identifiable {
    let id = UUID()
    let name: String
    let bundle: String
    let memory: UInt64 // in bytes
    let percentage: Double
    let icon: NSImage?
}

struct MemoryStats: Equatable {
    let totalMemory: UInt64
    let usedMemory: UInt64
    let availableMemory: UInt64
    let usedPercentage: Double
    
    var usedMemoryGB: Double {
        Double(usedMemory) / 1_000_000_000
    }
    
    var totalMemoryGB: Double {
        Double(totalMemory) / 1_000_000_000
    }
}

// MARK: - Memory Monitor

class MemoryMonitor: NSObject, ObservableObject {
    @Published var memoryStats = MemoryStats(
        totalMemory: 0,
        usedMemory: 0,
        availableMemory: 0,
        usedPercentage: 0
    )
    
    @Published var topProcesses: [ProcessMemoryInfo] = []
    
    private var timer: Timer?
    private let updateInterval: TimeInterval = 1.5
    private let topProcessCount = 8
    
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
    
    private func updateMemoryInfo() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let stats = self?.getMemoryStats() ?? MemoryStats(
                totalMemory: 0,
                usedMemory: 0,
                availableMemory: 0,
                usedPercentage: 0
            )
            
            let processes = self?.getTopProcessesByMemory() ?? []
            
            DispatchQueue.main.async {
                self?.memoryStats = stats
                self?.topProcesses = processes
            }
        }
    }
    
    // MARK: - System Information Fetching
    
    private func getMemoryStats() -> MemoryStats {
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        
        var vmStats = vm_statistics64_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size/MemoryLayout<integer_t>.size)
        
        let result = withUnsafeMutablePointer(to: &vmStats) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
        
        guard result == KERN_SUCCESS else {
            return MemoryStats(totalMemory: 0, usedMemory: 0, availableMemory: 0, usedPercentage: 0)
        }
        
        let physicalMemory = ProcessInfo.processInfo.physicalMemory
        
        let freeMemory = UInt64(vmStats.free_count) * UInt64(pageSize)
        let activeMemory = UInt64(vmStats.active_count) * UInt64(pageSize)
        let inactiveMemory = UInt64(vmStats.inactive_count) * UInt64(pageSize)
        let wiredMemory = UInt64(vmStats.wire_count) * UInt64(pageSize)
        
        let usedMemory = activeMemory + inactiveMemory + wiredMemory
        let usedPercentage = (Double(usedMemory) / Double(physicalMemory)) * 100
        
        return MemoryStats(
            totalMemory: physicalMemory,
            usedMemory: usedMemory,
            availableMemory: freeMemory,
            usedPercentage: min(usedPercentage, 100)
        )
    }
    
    private func getTopProcessesByMemory() -> [ProcessMemoryInfo] {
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
            let memoryPercentage = (Double(memoryUsage) / Double(memoryStats.totalMemory)) * 100
            
            if memoryUsage > 0 {
                processes.append(ProcessMemoryInfo(
                    name: app.localizedName ?? "Unknown",
                    bundle: app.bundleIdentifier ?? "unknown.bundle",
                    memory: memoryUsage,
                    percentage: memoryPercentage,
                    icon: app.icon
                ))
            }
        }
        
        // Sort by memory usage and return top processes
        return processes
            .sorted { $0.memory > $1.memory }
            .prefix(topProcessCount)
            .map { $0 }
    }
}

// MARK: - Helper Extensions

extension UInt64 {
    var memoryString: String {
        let bytes = Double(self)
        
        if bytes >= 1_000_000_000 {
            return String(format: "%.1f GB", bytes / 1_000_000_000)
        } else if bytes >= 1_000_000 {
            return String(format: "%.0f MB", bytes / 1_000_000)
        } else if bytes >= 1_000 {
            return String(format: "%.0f KB", bytes / 1_000)
        } else {
            return String(format: "%.0f B", bytes)
        }
    }
}
