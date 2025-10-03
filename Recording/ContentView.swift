import SwiftUI
import AVFoundation

// 录音文件数据结构
struct SavedRecording: Identifiable, Codable {
    let id = UUID()
    let fileName: String
    let createdAt: Date
    let duration: Double
    
    var displayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return "录音 \(formatter.string(from: createdAt))"
    }
}

struct ContentView: View {
    @State private var isRecording = false
    @State private var audioRecorder: AVAudioRecorder?
    @State private var audioPlayer: AVAudioPlayer?
    @State private var audioURL: URL?
    
    // 录音计时器相关状态
    @State private var recordingTime = 0.0
    @State private var timer: Timer?
    
    // 权限状态
    @State private var permissionDenied = false
    
    // 保存录音相关状态
    @State private var savedRecordings: [SavedRecording] = []
    @State private var showSavedRecordings = false
    @State private var showSaveAlert = false
    
    // 播放速度相关状态
    @State private var playbackSpeed: Float = 1.0
    @State private var showSpeedSelector = false
    
    // 预定义的播放速度选项
    private let speedOptions: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // 0. 顶部导航栏：查看已保存录音按钮
                HStack {
                    Spacer()
                    Button(action: { showSavedRecordings = true }) {
                        HStack {
                            Image(systemName: "list.bullet")
                            Text("已保存录音 (\(savedRecordings.count))")
                        }
                        .foregroundColor(.blue)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 10)
                
                // 1. 顶部：录音时间显示
                Text(formatTime(recordingTime))
                    .font(.system(size: 36, weight: .bold))
                    .monospacedDigit()
                    .padding(.top, 30)
                    .frame(height: 60) // 固定高度防止跳变
                
                Spacer()
                
                // 2. 中部：播放、倍速、保存和清除按钮
                VStack(spacing: 12) {
                    // 第一行：播放和倍速按钮
                    HStack(spacing: 15) {
                        // 播放按钮
                        Button(action: playRecording) {
                            VStack {
                                Image(systemName: "play.fill")
                                    .font(.title2)
                                Text("播放")
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(audioURL == nil ? Color.gray : Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(15)
                        }
                        .disabled(audioURL == nil || permissionDenied)
                        
                        // 倍速控制按钮
                        Button(action: { showSpeedSelector.toggle() }) {
                            VStack {
                                Image(systemName: "speedometer")
                                    .font(.title2)
                                Text("\(String(format: "%.1fx", playbackSpeed))")
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(audioURL == nil ? Color.gray : Color.purple)
                            .foregroundColor(.white)
                            .cornerRadius(15)
                        }
                        .disabled(audioURL == nil)
                    }
                    
                    // 倍速选择器（条件显示）
                    if showSpeedSelector {
                        SpeedSelectorView(
                            selectedSpeed: $playbackSpeed,
                            speedOptions: speedOptions,
                            onSpeedChange: { speed in
                                playbackSpeed = speed
                                if audioPlayer?.isPlaying == true {
                                    audioPlayer?.rate = speed
                                }
                            }
                        )
                        .transition(.opacity)
                    }
                    
                    // 第二行：保存和清除按钮
                    HStack(spacing: 15) {
                        // 保存录音按钮
                        Button(action: saveRecording) {
                            VStack {
                                Image(systemName: "square.and.arrow.down")
                                    .font(.title2)
                                Text("保存")
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(audioURL == nil ? Color.gray : Color.orange)
                            .foregroundColor(.white)
                            .cornerRadius(15)
                        }
                        .disabled(audioURL == nil)
                        
                        // 清除录音按钮
                        Button(action: clearRecording) {
                            VStack {
                                Image(systemName: "trash.fill")
                                    .font(.title2)
                                Text("清除")
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(audioURL == nil ? Color.gray : Color.red)
                            .foregroundColor(.white)
                            .cornerRadius(15)
                        }
                        .disabled(audioURL == nil)
                    }
                }
                .padding(.horizontal)
            
            Spacer()
            
            // 3. 底部：录音按钮（按住录音，松开停止）
            ZStack {
                Circle()
                    .fill(isRecording ? Color.red.opacity(0.3) : Color.blue.opacity(0.1))
                    .frame(width: 180, height: 180)
                
                VStack(spacing: 8) {
                    Image(systemName: isRecording ? "waveform" : "mic.fill")
                        .font(.system(size: 60))
                        .foregroundColor(isRecording ? .red : .blue)
                    
                    Text(isRecording ? "正在录音..." : "按住录音")
                        .font(.headline)
                        .foregroundColor(.gray)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged({ _ in
                        startRecording()
                    })
                    .onEnded({ _ in
                        stopRecording()
                    })
            )
            .disabled(permissionDenied) // 权限被拒绝时禁用
            .padding(.bottom, 50) // 底部留白
            
            Spacer()
            }
            .padding(.horizontal)
            .onAppear {
                requestRecordPermission()
                loadSavedRecordings()
            }
            .onDisappear(perform: stopTimer)
            .alert(isPresented: $permissionDenied) {
                Alert(
                    title: Text("需要麦克风权限"),
                    message: Text("请前往设置 -> 隐私与安全性 -> 麦克风，允许此应用访问麦克风"),
                    dismissButton: .default(Text("确定"))
                )
            }
            .alert("录音已保存", isPresented: $showSaveAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text("录音已成功保存到应用中")
            }
            .sheet(isPresented: $showSavedRecordings) {
                SavedRecordingsView(
                    savedRecordings: $savedRecordings,
                    playbackSpeed: $playbackSpeed,
                    onPlayRecording: playSelectedRecording,
                    onDeleteRecording: deleteSavedRecording
                )
            }
        }
        .navigationBarHidden(true)
    }
    
    // 将秒数格式化为 00:00.00 的形式
    private func formatTime(_ time: Double) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        let milliseconds = Int((time - floor(time)) * 100)
        
        return String(format: "%02d:%02d.%02d", minutes, seconds, milliseconds)
    }
    
    // 请求录音权限
    private func requestRecordPermission() {
        AVAudioApplication.requestRecordPermission { [self] granted in
            DispatchQueue.main.async {
                if !granted {
                    permissionDenied = true
                }
            }
        }
    }
    
    // 开始录音
    private func startRecording() {
        guard !isRecording else { return }
        
        // 重置计时器
        recordingTime = 0.0
        
        // 创建临时录音文件路径
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
        let audioFilename = tempDir.appendingPathComponent("recording.m4a")
        
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 12000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        
        do {
            // 设置音频会话
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord)
            try AVAudioSession.sharedInstance().setActive(true)
            
            // 创建录音器
            audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
            audioRecorder?.record()
            isRecording = true
            audioURL = audioFilename
            
            // 启动计时器（高精度每0.01秒更新一次）
            stopTimer()
            timer = Timer.scheduledTimer(withTimeInterval: 0.01, repeats: true) { _ in
                recordingTime += 0.01
            }
            
        } catch {
            print("录音失败: \(error.localizedDescription)")
        }
    }
    
    // 停止录音
    private func stopRecording() {
        guard isRecording else { return }
        
        audioRecorder?.stop()
        isRecording = false
        
        // 停止计时器
        stopTimer()
    }
    
    // 播放录音
    private func playRecording() {
        guard let url = audioURL else { return }
        
        do {
            // 设置音频会话为播放模式
            try AVAudioSession.sharedInstance().setCategory(.playback)
            
            // 创建播放器
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.enableRate = true // 启用速度控制
            audioPlayer?.rate = playbackSpeed // 设置播放速度
            audioPlayer?.play()
        } catch {
            print("播放失败: \(error.localizedDescription)")
        }
    }
    
    // 清除录音
    private func clearRecording() {
        // 如果正在录音，先停止
        if isRecording {
            stopRecording()
        }
        
        // 如果正在播放，停止播放
        audioPlayer?.stop()
        
        // 删除录音文件
        if let url = audioURL {
            do {
                try FileManager.default.removeItem(at: url)
                print("成功删除录音文件")
            } catch {
                print("删除录音文件失败: \(error)")
            }
        }
        
        // 重置状态
        audioURL = nil
        recordingTime = 0.0
        
        // 确保计时器停止
        stopTimer()
        
        // 重置音频会话
        try? AVAudioSession.sharedInstance().setActive(false)
    }
    
    // 停止并清理计时器
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    // MARK: - 保存录音相关功能
    
    // 保存录音到app内部
    private func saveRecording() {
        guard let sourceURL = audioURL else { return }
        
        // 获取app文档目录
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            print("无法获取文档目录")
            return
        }
        
        // 创建唯一的文件名
        let fileName = "recording_\(Date().timeIntervalSince1970).m4a"
        let destinationURL = documentsPath.appendingPathComponent(fileName)
        
        do {
            // 复制临时录音文件到文档目录
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            
            // 创建录音记录
            let recording = SavedRecording(
                fileName: fileName,
                createdAt: Date(),
                duration: recordingTime
            )
            
            // 添加到已保存录音列表
            savedRecordings.append(recording)
            
            // 保存录音列表到UserDefaults
            saveSavedRecordings()
            
            // 显示保存成功提示
            showSaveAlert = true
            
            print("录音已保存: \(fileName)")
            
        } catch {
            print("保存录音失败: \(error.localizedDescription)")
        }
    }
    
    // 加载已保存的录音列表
    private func loadSavedRecordings() {
        if let data = UserDefaults.standard.data(forKey: "SavedRecordings") {
            do {
                savedRecordings = try JSONDecoder().decode([SavedRecording].self, from: data)
            } catch {
                print("加载录音列表失败: \(error)")
                savedRecordings = []
            }
        }
    }
    
    // 保存录音列表到UserDefaults
    private func saveSavedRecordings() {
        do {
            let data = try JSONEncoder().encode(savedRecordings)
            UserDefaults.standard.set(data, forKey: "SavedRecordings")
        } catch {
            print("保存录音列表失败: \(error)")
        }
    }
    
    // 播放选中的录音
    private func playSelectedRecording(_ recording: SavedRecording) {
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        
        let fileURL = documentsPath.appendingPathComponent(recording.fileName)
        
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            audioPlayer = try AVAudioPlayer(contentsOf: fileURL)
            audioPlayer?.enableRate = true // 启用速度控制
            audioPlayer?.rate = playbackSpeed // 设置播放速度
            audioPlayer?.play()
        } catch {
            print("播放录音失败: \(error.localizedDescription)")
        }
    }
    
    // 删除已保存的录音
    private func deleteSavedRecording(_ recording: SavedRecording) {
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        
        let fileURL = documentsPath.appendingPathComponent(recording.fileName)
        
        do {
            // 删除文件
            try FileManager.default.removeItem(at: fileURL)
            
            // 从列表中移除
            savedRecordings.removeAll { $0.id == recording.id }
            
            // 更新UserDefaults
            saveSavedRecordings()
            
            print("录音已删除: \(recording.fileName)")
            
        } catch {
            print("删除录音失败: \(error.localizedDescription)")
        }
    }
}

// MARK: - 已保存录音列表视图
struct SavedRecordingsView: View {
    @Binding var savedRecordings: [SavedRecording]
    @Binding var playbackSpeed: Float
    let onPlayRecording: (SavedRecording) -> Void
    let onDeleteRecording: (SavedRecording) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationView {
            List {
                if savedRecordings.isEmpty {
                    HStack {
                        Spacer()
                        VStack(spacing: 16) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 50))
                                .foregroundColor(.gray)
                            Text("暂无录音")
                                .font(.title2)
                                .foregroundColor(.gray)
                            Text("录制完成后，点击保存按钮\n即可将录音保存到这里")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 50)
                        Spacer()
                    }
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(savedRecordings.sorted(by: { $0.createdAt > $1.createdAt })) { recording in
                        SavedRecordingRow(
                            recording: recording,
                            onPlay: { onPlayRecording(recording) },
                            onDelete: { onDeleteRecording(recording) }
                        )
                    }
                }
            }
            .navigationTitle("已保存录音")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack {
                        Image(systemName: "speedometer")
                            .foregroundColor(.purple)
                        Text("\(String(format: "%.1fx", playbackSpeed))")
                            .foregroundColor(.purple)
                            .font(.caption)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - 录音行视图
struct SavedRecordingRow: View {
    let recording: SavedRecording
    let onPlay: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(recording.displayName)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                HStack {
                    Text("时长: \(formatDuration(recording.duration))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text(formatDate(recording.createdAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Button(action: onPlay) {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                .buttonStyle(PlainButtonStyle())
                
                Button(action: onDelete) {
                    Image(systemName: "trash.circle.fill")
                        .font(.title2)
                        .foregroundColor(.red)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.vertical, 4)
    }
    
    private func formatDuration(_ duration: Double) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - 倍速选择器视图
struct SpeedSelectorView: View {
    @Binding var selectedSpeed: Float
    let speedOptions: [Float]
    let onSpeedChange: (Float) -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            Text("播放速度")
                .font(.caption)
                .foregroundColor(.secondary)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(speedOptions, id: \.self) { speed in
                    Button(action: {
                        selectedSpeed = speed
                        onSpeedChange(speed)
                    }) {
                        Text("\(formatSpeed(speed))x")
                            .font(.caption)
                            .foregroundColor(selectedSpeed == speed ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selectedSpeed == speed ? Color.purple : Color.gray.opacity(0.2))
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.gray.opacity(0.1))
        )
        .animation(.easeInOut(duration: 0.2), value: selectedSpeed)
    }
    
    private func formatSpeed(_ speed: Float) -> String {
        if speed == 1.0 {
            return "1"
        } else if speed < 1.0 {
            return String(format: "%.1f", speed)
        } else {
            return String(format: "%.1f", speed)
        }
    }
}

#Preview {
    ContentView()
}
