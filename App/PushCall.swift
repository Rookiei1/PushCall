import SwiftUI
import AVFoundation

extension Color {
    static let lime = Color(red: 0.78, green: 1, blue: 0.20)
    static let ink = Color(red: 0.045, green: 0.052, blue: 0.061)
}

@main
struct PushCallApp: App {
    var body: some Scene {
        WindowGroup {
            Home().preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: "en_US"))
                .tint(.lime)
        }
    }
}

struct Home: View {
    @StateObject private var book = Book.shared
    @StateObject private var coach = Coach.shared
    @StateObject private var tracker = Tracker()
    @Environment(\.scenePhase) var phase
    @State private var settings = false
    @State private var asking = false
    @State private var permissionRequested = false

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HStack {
                    Button { settings = true } label: {
                        HStack(spacing: 7) {
                            Image(systemName: book.enabled ? "alarm.fill" : "alarm")
                                .foregroundStyle(book.enabled ? Color.lime : .secondary)
                            Text(book.enabled ? String(format:"%02d:%02d",book.minute/60, book.minute%60) : "Off")
                                .font(.system(.subheadline,design:.rounded,weight:.bold)).monospacedDigit()
                        }.frame(height:44)
                    }
                    Spacer()
                    Button { settings = true } label: {
                        Image(systemName: "slider.horizontal.3").font(.title3)
                            .frame(width:44,height:44).background(.white.opacity(0.07),in:Circle())
                    }.accessibilityLabel("Settings")
                }.foregroundStyle(.white).disabled(tracker.active).opacity(tracker.active ? 0 : 1)
                Spacer()
                Dial(day: book.today, active: tracker.active, cue: tracker.cue)
                    .frame(width: min(geo.size.width - 52, geo.size.height * 0.48))
                Spacer()
                if let problem = coach.problem, !tracker.active {
                    Button { Task { await coach.repair() } } label: {
                        Label(problem, systemImage: "exclamationmark.triangle.fill").font(.subheadline.bold())
                    }.foregroundStyle(.orange).frame(height:44)
                }
                Week(book: book).opacity(tracker.active ? 0 : 1)
                    .padding(.bottom, max(20, geo.size.height * 0.052))
                Button {
                    if tracker.active { tracker.stop() }
                    else {
                        asking = true
                        Task { await tracker.start(); asking = false }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tracker.active ? "stop.fill" : "play.fill").font(.system(size:16))
                        Text(tracker.active ? "Stop" : "Start").font(.system(size:21,weight:.bold,design:.rounded))
                    }.foregroundStyle(Color.ink).frame(maxWidth:.infinity).frame(height:68)
                        .background(tracker.active ? Color.white : .lime, in: Capsule())
                }.disabled(asking).buttonStyle(.plain)
            }.padding(.horizontal,26).padding(.top,12).padding(.bottom,20)
        }
        .background(Color.ink.ignoresSafeArea())
        .sheet(isPresented:$settings) { Preferences(book:book) }
        .alert(tracker.error ?? "", isPresented: Binding(get:{tracker.error != nil},
                                                        set:{if !$0 {tracker.error = nil}})) {
            if AVCaptureDevice.authorizationStatus(for:.video) == .denied {
                Button("Settings") { UIApplication.shared.open(URL(string:UIApplication.openSettingsURLString)!) }
            }
            Button("OK", role:.cancel) {}
        }
        .task(id:phase) {
            if phase == .background { tracker.stop() }
            guard phase == .active else { return }
            book.refresh()
            #if targetEnvironment(simulator)
            if CommandLine.arguments.contains("-preview") { return }
            #endif
            if book.enabled && !permissionRequested {
                permissionRequested = true
                await coach.authorize()
            } else { await coach.update() }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in
            book.refresh()
            Task { await coach.update() }
        }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            book.refresh()
            Task { await coach.update() }
        }
    }
}

struct Dial: View {
    let day: Day
    let active: Bool
    let cue: String
    var progress: Double { min(1,Double(day.reps) / Double(day.goal)) }

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.085),lineWidth:14)
            Circle().trim(from:0,to:progress)
                .stroke(Color.lime,style:StrokeStyle(lineWidth:14,lineCap:.round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration:0.25),value:progress)
            if progress == 0 { Circle().fill(Color.lime).frame(width:14,height:14).frame(maxHeight:.infinity,alignment:.top).offset(y:-7) }
            ForEach(0..<60,id:\.self) { i in
                Capsule().fill(.white.opacity(i % 5 == 0 ? 0.46 : 0.16))
                    .frame(width:1.5,height:i % 5 == 0 ? 9 : 5)
                    .frame(maxHeight:.infinity,alignment:.top).padding(.top,20)
                    .rotationEffect(.degrees(Double(i) * 6))
            }
            VStack(spacing:0) {
                if active {
                    Text(cue).font(.headline).foregroundStyle(Color.lime)
                } else if day.done {
                    Image(systemName:"checkmark").font(.title2.bold()).foregroundStyle(Color.lime)
                } else {
                    Text("TODAY").tracking(2.6).font(.caption.bold()).foregroundStyle(.secondary)
                }
                Text(String(day.reps)).font(.system(size:110,weight:.bold,design:.rounded))
                    .monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.4)
                Text("of \(day.goal)").font(.system(.title3,design:.rounded,weight:.semibold))
                    .foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity).padding(.horizontal,40).minimumScaleFactor(0.6).lineLimit(1)
        }.aspectRatio(1,contentMode:.fit).padding(9)
            .accessibilityElement(children:.combine)
    }
}

struct Week: View {
    @ObservedObject var book: Book
    var body: some View {
        HStack(spacing:0) {
            ForEach(-6...0,id:\.self) { offset in
                let date = Calendar.current.date(byAdding:.day,value:offset,to:book.now)!
                let day = book.day(date)
                VStack(spacing:10) {
                    Text(date,format:.dateTime.weekday(.narrow))
                        .font(.system(.caption,design:.rounded,weight:.bold))
                        .foregroundStyle(offset == 0 ? Color.lime : Color.secondary)
                    ZStack {
                        Circle().stroke(.white.opacity(0.13),lineWidth:2)
                        if day.done {
                            Circle().fill(Color.lime)
                            Image(systemName:"checkmark").font(.caption2.bold()).foregroundStyle(Color.ink)
                        } else {
                            Circle().trim(from:0,to:Double(day.reps)/Double(day.goal))
                                .stroke(Color.lime,style:StrokeStyle(lineWidth:2,lineCap:.round))
                                .rotationEffect(.degrees(-90))
                            if offset == 0 { Circle().fill(Color.lime).frame(width:5,height:5) }
                        }
                    }.frame(width:22,height:22)
                }.frame(maxWidth:.infinity)
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel(Text("\(date.formatted(.dateTime.weekday(.wide))), \(day.reps) of \(day.goal)"))
            }
        }
    }
}

struct Preferences: View {
    @ObservedObject var book: Book
    @Environment(\.dismiss) var dismiss
    @State private var goal: Int
    @State private var time: Date
    @State private var enabled: Bool
    @State private var player: AVAudioPlayer?

    init(book: Book) {
        self.book = book
        _goal = State(initialValue:book.goal)
        _enabled = State(initialValue:book.enabled)
        _time = State(initialValue:Calendar.current.date(bySettingHour:book.minute/60,
                     minute:book.minute%60, second:0, of:Date()) ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Daily goal  \(goal)",value:$goal,in:1...500)
                Section {
                    Toggle("Voice alarm",isOn:$enabled)
                    if enabled {
                        DatePicker("Time",selection:$time,displayedComponents:.hourAndMinute)
                        Button {
                            if let url = Bundle.main.url(forResource:"Coach",withExtension:"caf") {
                                player = try? AVAudioPlayer(contentsOf:url)
                                player?.play()
                            }
                        } label: { Label("Preview",systemImage:"speaker.wave.2") }
                    }
                }
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") {
                        let cal = Calendar.current
                        book.configure(goal:goal, minute:cal.component(.hour,from:time)*60 + cal.component(.minute,from:time),
                                       enabled:enabled)
                        dismiss()
                    }
                }
            }
        }.onDisappear { player?.stop() }.presentationDetents([.medium,.large])
    }
}
