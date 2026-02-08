import SwiftUI

struct MenuBarView: View {
    @ObservedObject var memoryMonitor: MemoryMonitor
    @State private var selectedIndex: Int?
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Memory Usage")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        HStack(spacing: 4) {
                            Text("\(String(format: "%.1f", memoryMonitor.memoryStats.usedMemoryGB)) GB")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.blue)
                            
                            Text("/ \(String(format: "%.0f", memoryMonitor.memoryStats.totalMemoryGB)) GB")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("\(String(format: "%.1f", memoryMonitor.memoryStats.usedPercentage))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    // Progress ring
                    ZStack {
                        Circle()
                            .stroke(Color.gray.opacity(0.2), lineWidth: 3)
                        
                        Circle()
                            .trim(from: 0, to: memoryMonitor.memoryStats.usedPercentage / 100)
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [.blue, .cyan]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.easeInOut(duration: 0.5), value: memoryMonitor.memoryStats.usedPercentage)
                        
                        Text("\(Int(memoryMonitor.memoryStats.usedPercentage))")
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .frame(width: 60, height: 60)
                }
                .padding(12)
            }
            .background(Color(nsColor: .controlBackgroundColor))
            
            Divider()
            
            // Pie Chart
            if !memoryMonitor.topProcesses.isEmpty {
                VStack(spacing: 12) {
                    MemoryPieChart(
                        processes: memoryMonitor.topProcesses,
                        selectedIndex: $selectedIndex
                    )
                    .frame(height: 200)
                    .padding(12)
                    
                    // Legend
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(memoryMonitor.topProcesses.enumerated()), id: \.offset) { index, process in
                                ProcessLegendItem(
                                    process: process,
                                    color: getColor(for: index),
                                    isSelected: selectedIndex == index,
                                    onHover: { selectedIndex = index }
                                )
                            }
                        }
                        .padding(8)
                    }
                    .frame(maxHeight: 200)
                }
            }
            
            Divider()
            
            // Footer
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
        .frame(width: 340, height: 460)
    }
    
    func getColor(for index: Int) -> Color {
        let colors: [Color] = [
            .blue, .green, .red, .orange, .pink, .purple, .yellow, .cyan
        ]
        return colors[index % colors.count]
    }
}

// MARK: - Pie Chart

struct MemoryPieChart: View {
    let processes: [ProcessMemoryInfo]
    @Binding var selectedIndex: Int?
    
    var body: some View {
        ZStack {
            ForEach(Array(processes.enumerated()), id: \.offset) { index, process in
                PieSlice(
                    startAngle: getStartAngle(for: index),
                    endAngle: getEndAngle(for: index),
                    isSelected: selectedIndex == index
                )
                .fill(getColor(for: index))
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedIndex = selectedIndex == index ? nil : index
                    }
                }
                .onHover { isHovered in
                    if isHovered {
                        selectedIndex = index
                    }
                }
            }
            
            // Center circle (donut effect)
            Circle()
                .fill(Color(nsColor: .controlBackgroundColor))
                .frame(width: 80)
            
            VStack(spacing: 2) {
                Text("Total")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(processes.map { $0.memory }.reduce(0, +).memoryString)
                    .font(.headline)
                    .fontWeight(.bold)
            }
        }
        .padding()
    }
    
    func getStartAngle(for index: Int) -> Double {
        let totalMemory = processes.map { $0.memory }.reduce(0, +)
        var angle = 0.0
        
        for i in 0..<index {
            let percentage = Double(processes[i].memory) / Double(totalMemory)
            angle += percentage * 360
        }
        
        return angle
    }
    
    func getEndAngle(for index: Int) -> Double {
        let totalMemory = processes.map { $0.memory }.reduce(0, +)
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
    
    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(process.name)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                
                Text(process.memory.memoryString)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text("\(String(format: "%.1f", process.percentage))%")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.blue.opacity(0.1) : Color.clear)
        .cornerRadius(4)
        .onHover { isHovering in
            if isHovering {
                onHover()
            }
        }
    }
}

#Preview {
    MenuBarView(memoryMonitor: {
        let monitor = MemoryMonitor()
        // Simulate data for preview
        monitor.memoryStats = MemoryStats(
            totalMemory: 68_000_000_000,
            usedMemory: 42_000_000_000,
            availableMemory: 26_000_000_000,
            usedPercentage: 61.8
        )
        monitor.topProcesses = [
            ProcessMemoryInfo(name: "Chrome", bundle: "com.google.Chrome", memory: 5_000_000_000, percentage: 7.4, icon: nil),
            ProcessMemoryInfo(name: "Xcode", bundle: "com.apple.dt.Xcode", memory: 8_000_000_000, percentage: 11.8, icon: nil),
            ProcessMemoryInfo(name: "Safari", bundle: "com.apple.Safari", memory: 3_500_000_000, percentage: 5.1, icon: nil),
            ProcessMemoryInfo(name: "Finder", bundle: "com.apple.finder", memory: 2_000_000_000, percentage: 2.9, icon: nil),
            ProcessMemoryInfo(name: "Mail", bundle: "com.apple.mail", memory: 1_500_000_000, percentage: 2.2, icon: nil),
            ProcessMemoryInfo(name: "System", bundle: "kernel", memory: 22_000_000_000, percentage: 32.4, icon: nil),
        ]
        return monitor
    }())
}
