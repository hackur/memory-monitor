import SwiftUI

enum ViewMode: String, CaseIterable {
    case chart = "Chart"
    case list = "List"
}

enum ProcessCount: Int, CaseIterable {
    case compact = 8
    case more = 15
    case all = 30
    
    var label: String {
        switch self {
        case .compact: return "8"
        case .more: return "15"
        case .all: return "30"
        }
    }
}

struct MenuBarView: View {
    @ObservedObject var memoryMonitor: MemoryMonitor
    @State private var selectedIndex: Int?
    @State private var showingDetail: Bool = false
    @State private var viewMode: ViewMode = .chart
    @State private var processCount: ProcessCount = .compact
    
    var body: some View {
        VStack(spacing: 0) {
            if let detail = memoryMonitor.selectedProcessDetail {
                ProcessDetailView(
                    detail: detail,
                    onBack: {
                        memoryMonitor.clearSelection()
                    }
                )
            } else {
                mainView
            }
        }
        .frame(width: 360)
    }
    
    var mainView: some View {
        VStack(spacing: 0) {
            // Header with system overview
            headerSection
            
            Divider()
            
            // Memory breakdown bar
            memoryBreakdownBar
            
            Divider()
            
            // Pie Chart + Legend
            if !memoryMonitor.topProcesses.isEmpty {
                processesSection
            }
            
            Divider()
            
            // Footer
            footerSection
        }
    }
    
    // MARK: - Header
    
    var headerSection: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Memory Usage")
                            .font(.headline)
                        
                        // Pressure indicator
                        pressureIndicator
                    }
                    
                    HStack(spacing: 4) {
                        Text("\(String(format: "%.1f", memoryMonitor.memoryStats.usedMemoryGB)) GB")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.blue)
                        
                        Text("of \(String(format: "%.0f", memoryMonitor.memoryStats.totalMemoryGB)) GB")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    HStack(spacing: 12) {
                        Label("\(memoryMonitor.memoryStats.availableMemory.memoryString) free", systemImage: "checkmark.circle")
                            .font(.caption2)
                            .foregroundColor(.green)
                        
                        if memoryMonitor.memoryStats.compressedMemory > 100_000_000 {
                            Label("\(memoryMonitor.memoryStats.compressedMemory.memoryString) compressed", systemImage: "archivebox")
                                .font(.caption2)
                                .foregroundColor(.orange)
                        }
                    }
                }
                
                Spacer()
                
                // Progress ring
                progressRing
            }
            .padding(12)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    var pressureIndicator: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(pressureColor)
                .frame(width: 8, height: 8)
            Text(memoryMonitor.memoryStats.pressure.rawValue)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(pressureColor.opacity(0.15))
        .cornerRadius(4)
    }
    
    var pressureColor: Color {
        switch memoryMonitor.memoryStats.pressure {
        case .nominal: return .green
        case .warn: return .orange
        case .critical: return .red
        }
    }
    
    var progressRing: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: 4)
            
            Circle()
                .trim(from: 0, to: memoryMonitor.memoryStats.usedPercentage / 100)
                .stroke(
                    LinearGradient(
                        gradient: Gradient(colors: gradientColors),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.5), value: memoryMonitor.memoryStats.usedPercentage)
            
            VStack(spacing: 0) {
                Text("\(Int(memoryMonitor.memoryStats.usedPercentage))")
                    .font(.system(size: 18, weight: .bold))
                Text("%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 60, height: 60)
    }
    
    var gradientColors: [Color] {
        let pct = memoryMonitor.memoryStats.usedPercentage
        if pct > 85 {
            return [.red, .orange]
        } else if pct > 70 {
            return [.orange, .yellow]
        } else {
            return [.blue, .cyan]
        }
    }
    
    // MARK: - Memory Breakdown Bar
    
    var memoryBreakdownBar: some View {
        VStack(spacing: 6) {
            GeometryReader { geometry in
                HStack(spacing: 1) {
                    // App Memory
                    Rectangle()
                        .fill(Color.blue)
                        .frame(width: barWidth(for: memoryMonitor.memoryStats.appMemory, in: geometry))
                    
                    // Wired
                    Rectangle()
                        .fill(Color.red.opacity(0.8))
                        .frame(width: barWidth(for: memoryMonitor.memoryStats.wiredMemory, in: geometry))
                    
                    // Compressed
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: barWidth(for: memoryMonitor.memoryStats.compressedMemory, in: geometry))
                    
                    // Cached
                    Rectangle()
                        .fill(Color.yellow.opacity(0.7))
                        .frame(width: barWidth(for: memoryMonitor.memoryStats.cachedFiles, in: geometry))
                    
                    // Free
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                }
            }
            .frame(height: 8)
            .cornerRadius(4)
            
            // Legend
            HStack(spacing: 12) {
                legendItem(color: .blue, label: "App", value: memoryMonitor.memoryStats.appMemory)
                legendItem(color: .red.opacity(0.8), label: "Wired", value: memoryMonitor.memoryStats.wiredMemory)
                legendItem(color: .orange, label: "Compressed", value: memoryMonitor.memoryStats.compressedMemory)
                legendItem(color: .yellow.opacity(0.7), label: "Cached", value: memoryMonitor.memoryStats.cachedFiles)
            }
            .font(.caption2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
    
    func barWidth(for value: UInt64, in geometry: GeometryProxy) -> CGFloat {
        let total = memoryMonitor.memoryStats.totalMemory
        guard total > 0 else { return 0 }
        return geometry.size.width * CGFloat(value) / CGFloat(total)
    }
    
    func legendItem(color: Color, label: String, value: UInt64) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(label): \(value.memoryString)")
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Processes Section
    
    var processesSection: some View {
        VStack(spacing: 8) {
            // Controls row
            HStack(spacing: 8) {
                // View mode picker
                Picker("", selection: $viewMode) {
                    ForEach(ViewMode.allCases, id: \.self) { mode in
                        Image(systemName: mode == .chart ? "chart.pie.fill" : "list.bullet")
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 70)
                
                Spacer()
                
                // Process count picker
                Picker("", selection: $processCount) {
                    ForEach(ProcessCount.allCases, id: \.self) { count in
                        Text(count.label).tag(count)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 100)
                .onChange(of: processCount) { newValue in
                    memoryMonitor.setProcessLimit(newValue.rawValue)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            
            // Header
            HStack {
                Text("\(memoryMonitor.topProcesses.count) Apps")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                Spacer()
                Text(topAppsTotal.memoryString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            
            if viewMode == .chart {
                // Pie chart view
                MemoryPieChart(
                    processes: memoryMonitor.topProcesses,
                    selectedIndex: $selectedIndex
                )
                .frame(height: 140)
                .padding(.horizontal, 8)
                
                // Process list under chart
                ScrollView {
                    processListContent
                }
                .frame(maxHeight: 160)
            } else {
                // List-only view (more space for processes)
                ScrollView {
                    processListContent
                }
                .frame(maxHeight: 340)
            }
        }
    }
    
    var processListContent: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(memoryMonitor.topProcesses.enumerated()), id: \.offset) { index, process in
                ProcessLegendItem(
                    process: process,
                    color: getColor(for: index),
                    isSelected: selectedIndex == index,
                    onHover: { selectedIndex = index },
                    onTap: {
                        memoryMonitor.selectProcess(process)
                    }
                )
            }
        }
        .padding(.horizontal, 8)
    }
    
    var topAppsTotal: UInt64 {
        memoryMonitor.topProcesses.map { $0.memory }.reduce(0, +)
    }
    
    // MARK: - Footer
    
    var footerSection: some View {
        HStack(spacing: 8) {
            Button(action: {
                NSApplication.shared.terminate(nil)
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "xmark.circle.fill")
                    Text("Quit")
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            
            Spacer()
            
            Text("Updated \(Date(), style: .time)")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    func getColor(for index: Int) -> Color {
        let colors: [Color] = [
            .blue, .green, .red, .orange, .pink, .purple, .yellow, .cyan
        ]
        return colors[index % colors.count]
    }
}

// MARK: - Process Detail View

struct ProcessDetailView: View {
    let detail: ProcessDetailInfo
    let onBack: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.caption)
                }
                .buttonStyle(.borderless)
                
                Spacer()
                
                Text(detail.name)
                    .font(.headline)
                
                Spacer()
                
                Text("PID \(detail.pid)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            
            Divider()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Memory Section
                    DetailSection(title: "Memory") {
                        DetailRow(label: "Resident", value: detail.residentMemory.memoryStringDetailed)
                        DetailRow(label: "Virtual", value: detail.virtualMemory.memoryStringDetailed)
                        DetailRow(label: "Memory Regions", value: "\(detail.memoryRegions)")
                        DetailRow(label: "Page Ins", value: "\(detail.pageIns)")
                        DetailRow(label: "Page Faults", value: "\(detail.pageFaults)")
                    }
                    
                    // Process Section
                    DetailSection(title: "Process") {
                        DetailRow(label: "Threads", value: "\(detail.threads)")
                        DetailRow(label: "Open Files", value: "\(detail.openFiles)")
                        DetailRow(label: "Parent PID", value: "\(detail.parentPID)")
                        if let startTime = detail.startTime {
                            DetailRow(label: "Running", value: startTime.uptimeString)
                        }
                    }
                    
                    // Info Section
                    DetailSection(title: "Info") {
                        DetailRow(label: "Bundle", value: detail.bundle, selectable: true)
                        if !detail.path.isEmpty {
                            DetailRow(label: "Path", value: detail.path, selectable: true)
                        }
                    }
                }
                .padding(12)
            }
            
            Divider()
            
            // Actions
            HStack(spacing: 12) {
                Button(action: {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.ActivityMonitor")!)
                }) {
                    Label("Activity Monitor", systemImage: "gauge")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                
                Spacer()
            }
            .padding(8)
            .background(Color(nsColor: .controlBackgroundColor))
        }
        .frame(height: 500)
    }
}

struct DetailSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.secondary)
                .textCase(.uppercase)
            
            VStack(spacing: 6) {
                content
            }
            .padding(10)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(8)
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String
    var selectable: Bool = false
    
    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            if selectable {
                Text(value)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            } else {
                Text(value)
                    .font(.caption)
                    .fontWeight(.medium)
            }
        }
    }
}

// MARK: - Pie Chart with Mouse Tracking

struct MemoryPieChart: View {
    let processes: [ProcessMemoryInfo]
    @Binding var selectedIndex: Int?
    
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let outerRadius = size / 2 - 8
            let innerRadius: CGFloat = 35
            
            ZStack {
                // Draw all slices
                ForEach(Array(processes.enumerated()), id: \.offset) { index, _ in
                    PieSlice(
                        startAngle: getStartAngle(for: index),
                        endAngle: getEndAngle(for: index),
                        isSelected: selectedIndex == index
                    )
                    .fill(getColor(for: index))
                    .scaleEffect(selectedIndex == index ? 1.05 : 1.0)
                    .animation(.easeInOut(duration: 0.1), value: selectedIndex)
                }
                
                // Center circle (donut hole)
                Circle()
                    .fill(Color(nsColor: .windowBackgroundColor))
                    .frame(width: innerRadius * 2, height: innerRadius * 2)
                
                // Center text
                VStack(spacing: 2) {
                    if let idx = selectedIndex, idx < processes.count {
                        Text(processes[idx].name)
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        Text(processes[idx].memory.memoryString)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.blue)
                    } else {
                        Text("Hover to")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("inspect")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: innerRadius * 2 - 10)
                
                // Invisible mouse tracking overlay
                MouseTrackingView { location in
                    if let loc = location {
                        selectedIndex = hitTest(
                            point: loc,
                            center: center,
                            outerRadius: outerRadius,
                            innerRadius: innerRadius
                        )
                    }
                }
            }
        }
        .padding(8)
    }
    
    // Hit test: determine which slice (if any) contains the point
    func hitTest(point: CGPoint, center: CGPoint, outerRadius: CGFloat, innerRadius: CGFloat) -> Int? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        
        // Must be within donut ring
        guard distance >= innerRadius && distance <= outerRadius else {
            return nil
        }
        
        // Calculate angle in degrees (0° = right, counterclockwise)
        var angle = atan2(dy, dx) * 180 / .pi
        // Convert to our coordinate system (0° = top, clockwise)
        angle = angle + 90
        if angle < 0 { angle += 360 }
        if angle >= 360 { angle -= 360 }
        
        // Find which slice contains this angle
        for index in 0..<processes.count {
            var startAngle = getStartAngle(for: index) + 90  // Adjust from -90 start
            var endAngle = getEndAngle(for: index) + 90
            
            // Normalize to 0-360
            while startAngle < 0 { startAngle += 360 }
            while endAngle < 0 { endAngle += 360 }
            while startAngle >= 360 { startAngle -= 360 }
            while endAngle >= 360 { endAngle -= 360 }
            
            if startAngle <= endAngle {
                if angle >= startAngle && angle < endAngle {
                    return index
                }
            } else {
                // Slice wraps around 0°
                if angle >= startAngle || angle < endAngle {
                    return index
                }
            }
        }
        
        return nil
    }
    
    func getStartAngle(for index: Int) -> Double {
        let totalMemory = processes.map { $0.memory }.reduce(0, +)
        guard totalMemory > 0 else { return 0 }
        var angle = -90.0
        
        for i in 0..<index {
            let percentage = Double(processes[i].memory) / Double(totalMemory)
            angle += percentage * 360
        }
        
        return angle
    }
    
    func getEndAngle(for index: Int) -> Double {
        let totalMemory = processes.map { $0.memory }.reduce(0, +)
        guard totalMemory > 0 else { return 0 }
        let percentage = Double(processes[index].memory) / Double(totalMemory)
        return getStartAngle(for: index) + (percentage * 360)
    }
    
    func getColor(for index: Int) -> Color {
        let colors: [Color] = [
            .blue, .green, .red, .orange, .pink, .purple, .yellow, .cyan
        ]
        return colors[index % colors.count]
    }
}

// MARK: - NSViewRepresentable for Mouse Tracking

struct MouseTrackingView: NSViewRepresentable {
    let onMouseMove: (CGPoint?) -> Void
    
    func makeNSView(context: Context) -> MouseTrackingNSView {
        let view = MouseTrackingNSView()
        view.onMouseMove = onMouseMove
        return view
    }
    
    func updateNSView(_ nsView: MouseTrackingNSView, context: Context) {
        nsView.onMouseMove = onMouseMove
    }
}

class MouseTrackingNSView: NSView {
    var onMouseMove: ((CGPoint?) -> Void)?
    private var trackingArea: NSTrackingArea?
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        
        trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        
        if let area = trackingArea {
            addTrackingArea(area)
        }
    }
    
    override func mouseMoved(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        // Flip Y coordinate (NSView has origin at bottom-left, SwiftUI at top-left)
        let flippedLocation = CGPoint(x: location.x, y: bounds.height - location.y)
        onMouseMove?(flippedLocation)
    }
    
    override func mouseEntered(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let flippedLocation = CGPoint(x: location.x, y: bounds.height - location.y)
        onMouseMove?(flippedLocation)
    }
    
    override func mouseExited(with event: NSEvent) {
        onMouseMove?(nil)
    }
}

// MARK: - Pie Slice

struct PieSlice: Shape {
    let startAngle: Double
    let endAngle: Double
    let isSelected: Bool
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        
        let start = CGPoint(
            x: center.x + radius * cos(CGFloat(startAngle) * .pi / 180),
            y: center.y + radius * sin(CGFloat(startAngle) * .pi / 180)
        )
        
        path.move(to: center)
        path.addLine(to: start)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(startAngle),
            endAngle: .degrees(endAngle),
            clockwise: false
        )
        path.addLine(to: center)
        
        return path
    }
}

// MARK: - Legend Item

struct ProcessLegendItem: View {
    let process: ProcessMemoryInfo
    let color: Color
    let isSelected: Bool
    let onHover: () -> Void
    let onTap: () -> Void
    
    var body: some View {
        HStack(spacing: 8) {
            // App icon or color dot
            if let icon = process.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 16, height: 16)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 12, height: 12)
            }
            
            VStack(alignment: .leading, spacing: 1) {
                Text(process.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                HStack(spacing: 8) {
                    Text(process.memory.memoryString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    if process.threads > 1 {
                        Text("\(process.threads) threads")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            Text("\(String(format: "%.1f", process.percentage))%")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            
            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? color.opacity(0.1) : Color.clear)
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onHover { isHovering in
            if isHovering {
                onHover()
            }
        }
        .onTapGesture {
            onTap()
        }
    }
}

#Preview {
    MenuBarView(memoryMonitor: {
        let monitor = MemoryMonitor()
        return monitor
    }())
}
