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
    @State private var guide = false
    @State private var selfie = true
    @State private var asking = false
    @State private var permissionRequested = false

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                if tracker.active {
                    Workout(selfie:selfie,frame:tracker.frame,day:book.today)
                } else {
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
                    if book.today.reps > 0 { ScoreShare(day:book.today) }
                    Button { settings = true } label: {
                        Image(systemName: "slider.horizontal.3").font(.title3)
                            .frame(width:44,height:44).background(.white.opacity(0.07),in:Circle())
                    }.accessibilityLabel("Settings")
                }.foregroundStyle(.white)
                Spacer()
                Dial(day: book.today)
                    .frame(width: min(geo.size.width - 52, geo.size.height * 0.37))
                Spacer()
                if let problem = coach.problem, !tracker.active {
                    Button { Task { await coach.repair() } } label: {
                        Label(problem, systemImage: "exclamationmark.triangle.fill").font(.subheadline.bold())
                    }.foregroundStyle(.orange).frame(height:44)
                }
                Week(book: book)
                    .padding(.bottom,16)
                Picker("Camera mode",selection:$selfie) {
                    Text("Selfie").tag(true)
                    Text("Side view").tag(false)
                }.pickerStyle(.segmented).disabled(asking)
                Button { guide = true } label: {
                    Label(selfie ? "Screen up under your face" : "Phone upright beside you",systemImage:"questionmark.circle")
                        .font(.subheadline.bold()).frame(height:44)
                }.padding(.bottom,6)
                }
                Button {
                    if tracker.active { tracker.stop() }
                    else {
                        asking = true
                        Task { await tracker.start(selfie:selfie); asking = false }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tracker.active ? "stop.fill" : "play.fill").font(.system(size:16))
                        Text(tracker.active ? "Stop" : "Start camera").font(.system(size:21,weight:.bold,design:.rounded))
                    }.foregroundStyle(Color.ink).frame(maxWidth:.infinity).frame(height:68)
                        .background(tracker.active ? Color.white : .lime, in: Capsule())
                }.disabled(asking).buttonStyle(.plain)
            }.padding(.horizontal,26).padding(.top,12).padding(.bottom,20)
        }
        .background(Color.ink.ignoresSafeArea())
        .sheet(isPresented:$guide) { SetupGuide() }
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
            if CommandLine.arguments.contains("-preview") {
                if CommandLine.arguments.contains("-guide") { guide = true }
                if CommandLine.arguments.contains("-settings") { settings = true }
                return
            }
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
                if day.done {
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

struct Workout: View {
    let selfie: Bool
    var detected: Bool { selfie ? frame?.face != nil : frame?.angle != nil }
    let frame: PoseFrame?
    let day: Day
    private static let edges: [(Joint,Joint)] = [
        (.leftShoulder,.rightShoulder),(.leftHip,.rightHip),
        (.leftShoulder,.leftElbow),(.leftElbow,.leftWrist),
        (.rightShoulder,.rightElbow),(.rightElbow,.rightWrist),
        (.leftShoulder,.leftHip),(.rightShoulder,.rightHip),
        (.leftHip,.leftKnee),(.leftKnee,.leftAnkle),
        (.rightHip,.rightKnee),(.rightKnee,.rightAnkle),
        (.nose,.neck),(.neck,.leftShoulder),(.neck,.rightShoulder)
    ]
    var body: some View {
        VStack(spacing:12) {
            HStack(alignment:.lastTextBaseline) {
                Text("\(day.reps)").font(.system(size:48,weight:.heavy,design:.rounded))
                Text("/ \(day.goal)").foregroundStyle(.secondary)
                Spacer()
                if selfie {
                    Text(detected ? "FACE IN VIEW" : "SELFIE").foregroundStyle(detected ? Color.lime : Color.orange)
                } else if let angle = frame?.angle {
                    Text("ELBOW  \(angle)°").foregroundStyle(Color.lime)
                } else {
                    Text("SETUP").foregroundStyle(.orange)
                }
            }.font(.headline).monospacedDigit()
            GeometryReader { box in
                ZStack {
                    if let frame {
                        Image(decorative:frame.image,scale:1)
                            .resizable().aspectRatio(contentMode:.fit)
                            .overlay {
                                Canvas { ctx,size in
                                    if let face = frame.face {
                                        let rect = CGRect(x:face.minX*size.width,y:(1-face.maxY)*size.height,
                                                          width:face.width*size.width,height:face.height*size.height)
                                        ctx.stroke(Path(roundedRect:rect,cornerRadius:22),with:.color(Color.lime),lineWidth:3)
                                    }
                                    let color = frame.angle == nil ? Color.orange : Color.lime
                                    let pts = frame.points.mapValues { p in
                                        CGPoint(x:p.x*size.width/CGFloat(frame.image.width),
                                                y:p.y*size.height/CGFloat(frame.image.height))
                                    }
                                    var path = Path()
                                    for (a,b) in Self.edges {
                                        guard let p = pts[a], let q = pts[b] else { continue }
                                        path.move(to:p)
                                        path.addLine(to:q)
                                    }
                                    ctx.stroke(path,with:.color(.black.opacity(0.55)),lineWidth:6)
                                    ctx.stroke(path,with:.color(color),lineWidth:3)
                                    for p in pts.values {
                                        let dot = Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8))
                                        ctx.fill(dot,with:.color(.white))
                                        ctx.stroke(dot,with:.color(color),lineWidth:2)
                                    }
                                }
                            }
                    } else { ProgressView("Starting camera…") }
                }.frame(width:box.size.width,height:box.size.height)
            }.background(.black,in:RoundedRectangle(cornerRadius:20))
                .clipShape(RoundedRectangle(cornerRadius:20))
            Text(frame?.cue ?? "Get into position")
                .font(.title3.bold()).foregroundStyle(detected ? Color.lime : Color.orange)
                .lineLimit(1).minimumScaleFactor(0.7)
            if selfie {
                ProgressView(value:frame?.travel ?? 0).tint(.lime)
                HStack {
                    Button { Book.shared.undoRep() } label: { Image(systemName:"minus.circle").font(.title2).frame(width:44,height:44) }
                        .accessibilityLabel("Remove one rep").disabled(day.reps == 0)
                    Text("Phone flat, screen up. Keep your face in view.").font(.subheadline).multilineTextAlignment(.center)
                        .frame(maxWidth:.infinity)
                    Button { Book.shared.record() } label: { Image(systemName:"plus.circle").font(.title2).frame(width:44,height:44) }
                        .accessibilityLabel("Add one rep")
                }
            } else if frame?.angle == nil {
                Text("Prop your phone upright 2–3 m (6–10 ft) to your side. Face the screen toward your body. Keep hands and hips in view.")
                    .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    .frame(height:68)
            } else {
                Label("Tracking • Down and up = 1 rep",systemImage:"figure.strengthtraining.traditional")
                    .font(.subheadline).frame(height:68)
            }
        }.padding(.bottom,12)
    }
}

struct ScoreShare: View {
    let day: Day
    @State private var card: UIImage?
    var body: some View {
        Button {
            let renderer = ImageRenderer(content: ScoreCard(day:day))
            renderer.scale = 3
            card = renderer.uiImage
        } label: {
            Image(systemName:"square.and.arrow.up").font(.title3)
                .frame(width:44,height:44)
        }.accessibilityLabel("Share today’s push-ups")
        .sheet(isPresented:Binding(get:{ card != nil },set:{ if !$0 { card = nil } })) {
            if let card { ShareSheet(image:card) }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let image: UIImage
    func makeUIViewController(context:Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:[image],applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}

struct ScoreCard: View {
    let day: Day
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            HStack {
                Image("PushMark").resizable().frame(width:46,height:46).clipShape(RoundedRectangle(cornerRadius:12))
                Text("PushCall").font(.system(size:24,weight:.heavy,design:.rounded))
                Spacer()
                Text(Date.now.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier:"en_US"))))
                    .font(.headline)
            }
            Spacer()
            Text("\(day.reps)").font(.system(size:154,weight:.black,design:.rounded))
                .tracking(-6).foregroundStyle(Color.lime).lineLimit(1).minimumScaleFactor(0.45)
            Text("PUSH-UPS").font(.system(size:36,weight:.black,design:.rounded))
            Spacer()
            GeometryReader { box in
                Capsule().fill(.white.opacity(0.16))
                Capsule().fill(Color.lime).frame(width:box.size.width*min(1,CGFloat(day.reps)/CGFloat(max(1,day.goal))))
            }.frame(height:9)
            HStack {
                Text("Daily goal  /  \(day.goal)")
                Spacer()
                if day.done { Label("Complete",systemImage:"checkmark.circle.fill").foregroundStyle(Color.lime) }
            }.font(.subheadline.bold()).padding(.top,14)
        }.padding(28).frame(width:360,height:450).background(Color.ink).foregroundStyle(.white)
    }
}

struct SetupGuide: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    HStack(spacing:16) {
                        Image("PushMark").resizable().frame(width:76,height:76).clipShape(RoundedRectangle(cornerRadius:18))
                        Text("Count with a selfie").font(.title2.bold())
                    }
                    Label("Tap Start camera. Lay your phone flat on the floor, screen up under your face.",systemImage:"1.circle.fill")
                    Label("Look down at the selfie preview. Hold still at the top until you see Lower down.",systemImage:"2.circle.fill")
                    Label("Lower and push back up. Keep your head steady. The bar tracks how close you are. Tap + or − to correct the count.",systemImage:"3.circle.fill")
                    Divider()
                    Text("Side view").font(.headline)
                    Text("For a skeleton overlay, prop your phone upright 2–3 m to your side. Keep your shoulder, elbow, wrist and hip in view.").font(.subheadline)
                    Label("Orange lines? Move farther back, brighten the room or turn sideways.",systemImage:"lightbulb")
                    Text("Frames stay on this device. Your score card contains no camera images.").font(.footnote).foregroundStyle(.secondary)
                    Link("Privacy policy",destination:URL(string:"https://github.com/Rookiei1/PushCall/blob/main/PRIVACY.md")!)
                    Link("Support",destination:URL(string:"https://github.com/Rookiei1/PushCall/blob/main/SUPPORT.md")!)
                }.padding(24).labelStyle(.titleAndIcon)
            }.navigationTitle("How to count").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}
