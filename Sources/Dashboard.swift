import SwiftUI
import AppKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red:Double((hex>>16)&255)/255, green:Double((hex>>8)&255)/255, blue:Double(hex&255)/255, opacity:1)
    }
    static let primaryBlue = Color(hex:0x2464EC)
    static let secondaryTeal = Color(hex:0x008A81)
}

struct Banner: View {
    @ObservedObject var model: BenchModel
    private var hardware: Machine { model.displayed?.machine ?? .current }
    var body: some View {
        ZStack(alignment:.topLeading) {
            if let img = Bundle.main.image(forResource:"Clouds") {
                Image(nsImage:img).resizable().scaledToFill().frame(width:800,height:206,alignment:.top).clipped()
            }
            LinearGradient(stops:[.init(color:Color(hex:0x11346A),location:0),
                                   .init(color:Color(hex:0x1852AC).opacity(0.93),location:0.39),
                                   .init(color:Color(hex:0x1366CE).opacity(0.24),location:0.80),
                                   .init(color:Color(hex:0x307DDF).opacity(0.04),location:1)],
                           startPoint:.leading,endPoint:.trailing)
            LinearGradient(colors:[.black.opacity(0.13), .clear, Color(hex:0x0A397F).opacity(0.24)],
                           startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:0) {
                HStack(spacing:10) {
                    Image(systemName:"cloud.fill").font(.system(size:25,weight:.semibold))
                    Text("CloudBench").font(.system(size:30,weight:.bold,design:.rounded))
                    Spacer()
                    Button { model.historyOpen = true } label: {
                        Label("历史记录",systemImage:"clock.arrow.circlepath")
                            .font(.system(size:13,weight:.medium)).padding(.horizontal,14).frame(height:34)
                            .background(.black.opacity(0.34),in:Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.4)))
                    }
                    .buttonStyle(.plain).disabled(model.running).help("查看本机保存的最近 30 次测试")
                }
                Text(hardware.name).font(.system(size:17,weight:.semibold))
                    .lineLimit(1).minimumScaleFactor(0.75).padding(.top,17)
                Text(hardware.summary).font(.system(size:13,weight:.medium)).opacity(0.88).padding(.top,6)
            }
            .foregroundStyle(.white).padding(.horizontal,32).padding(.top,40)
        }
        .frame(width:800,height:206)
        .background(Color(hex:0x326DBB))
        .accessibilityElement(children:.contain)
    }
}

struct Plot: View {
    var samples: [Double]
    var color: Color
    var isRunning: Bool
    @State private var hover: CGFloat?
    private func index(_ width: CGFloat) -> Int? {
        guard let x = hover, !isRunning, width > 0, !samples.isEmpty else { return nil }
        return min(samples.count-1, max(0,Int(x/width*50)))
    }
    var body: some View {
        VStack(spacing:7) {
            GeometryReader { proxy in
                let selected = index(proxy.size.width)
                Canvas { ctx,size in
                    let w = size.width, h = size.height
                    let guide = GraphicsContext.Shading.color(Color.secondary.opacity(0.19))
                    for y in [CGFloat(0),0.5,1] {
                        var path = Path()
                        path.move(to:CGPoint(x:0,y:h*y))
                        path.addLine(to:CGPoint(x:w,y:h*y))
                        ctx.stroke(path,with:guide,style:StrokeStyle(lineWidth:1,dash:y==1 ? []:[3,4]))
                    }
                    guard !samples.isEmpty else { return }
                    let top = max(1,(samples.max() ?? 1)*1.18)
                    let dx = w/50
                    func point(_ i:Int) -> CGPoint {
                        CGPoint(x:(CGFloat(i)+0.5)*dx,y:h*(1-CGFloat(samples[i]/top)))
                    }
                    var line = Path()
                    line.move(to:CGPoint(x:0,y:point(0).y))
                    for i in samples.indices { line.addLine(to:point(i)) }
                    var area = line
                    let last = point(samples.count-1)
                    area.addLine(to:CGPoint(x:last.x,y:h))
                    area.addLine(to:CGPoint(x:0,y:h))
                    area.closeSubpath()
                    ctx.fill(area,with:.linearGradient(Gradient(colors:[color.opacity(0.24),color.opacity(0.015)]),
                                                       startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                    ctx.stroke(line,with:.color(color),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                    let focus = selected.map {point($0)} ?? last
                    if selected != nil {
                        var path=Path()
                        path.move(to:CGPoint(x:focus.x,y:0))
                        path.addLine(to:CGPoint(x:focus.x,y:h))
                        ctx.stroke(path,with:.color(color.opacity(0.5)),lineWidth:1)
                    }
                    ctx.fill(Path(ellipseIn:CGRect(x:focus.x-5,y:focus.y-5,width:10,height:10)),with:.color(color.opacity(0.18)))
                    ctx.fill(Path(ellipseIn:CGRect(x:focus.x-2.7,y:focus.y-2.7,width:5.4,height:5.4)),with:.color(color))
                }
                .contentShape(Rectangle())
                .onContinuousHover { evt in
                    switch evt {
                    case .active(let loc): hover = loc.x
                    case .ended: hover = nil
                    }
                }
                .overlay(alignment:.bottom) {
                    if let i=selected {
                        Text(String(format:"%.1f s   %.1f 分",Double(i+1)/5,samples[i]))
                            .font(.system(size:11,weight:.medium)).monospacedDigit()
                            .foregroundStyle(.white).padding(.horizontal,9).padding(.vertical,4)
                            .background(Color(hex:0x122641).opacity(0.89),in:Capsule()).padding(.bottom,4)
                            .allowsHitTesting(false)
                    }
                }
            }
            HStack {
                Text("0 s")
                Spacer()
                Text("5 s")
                Spacer()
                Text("10 s")
            }.font(.system(size:11,weight:.medium,design:.rounded)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children:.ignore).accessibilityLabel("每 0.2 秒的实时得分曲线")
    }
}

struct ScoreTile: View {
    var single: Bool
    var result: Measurement?
    var threads: Int
    var running: Bool
    var omitted: Bool
    var factor: String?
    @Environment(\.colorScheme) var scheme
    var tint: Color {
        if single { return scheme == .dark ? Color(hex:0x78A5FF) : .primaryBlue }
        return scheme == .dark ? Color(hex:0x4FD6C2) : .secondaryTeal
    }
    var subtitle: String {
        if omitted { return "未测试" }
        if running && result == nil { return "等待中" }
        if let result = result, !result.done {
            return String(format:"%.1f / 10 s",result.seconds)
        }
        return single ? "1 线程" : "\(threads) 线程"
    }
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:9) {
                Image(systemName:single ? "cpu" : "square.3.layers.3d")
                    .font(.system(size:16,weight:.semibold))
                    .foregroundStyle(tint)
                    .frame(width:31,height:31).background(tint.opacity(0.11),in:RoundedRectangle(cornerRadius:9))
                Text(single ? "单线程" : "多线程").font(.system(size:16,weight:.semibold))
                Spacer()
                Text(subtitle).monospacedDigit().font(.system(size:12,weight:.medium)).foregroundStyle(.secondary)
            }
            HStack(alignment:.firstTextBaseline,spacing:7) {
                if let a = result, a.seconds >= 0.1 {
                    Text(a.display).font(.system(size:45,weight:.semibold,design:.rounded))
                        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
                    Text("分").foregroundStyle(.secondary).font(.system(size:13,weight:.medium))
                } else {
                    Text("—").font(.system(size:44,weight:.medium,design:.rounded)).foregroundStyle(.tertiary)
                }
                Spacer(minLength:3)
                if !single, let ratio=factor {
                    Text(ratio).font(.system(size:13,weight:.semibold,design:.rounded)).monospacedDigit()
                        .foregroundStyle(tint).padding(.horizontal,9).padding(.vertical,4)
                        .background(tint.opacity(0.1),in:Capsule())
                        .help("多线程得分 ÷ 单线程得分")
                }
            }
            .frame(height:59).padding(.top,8)
            Plot(samples:result?.trace ?? [],color:tint,isRunning:running).frame(height:81).padding(.top,14)
        }
        .padding(.horizontal,22).padding(.top,21).padding(.bottom,17)
        .background(scheme == .light ? Color.white : Color(hex:0x252A33),in:RoundedRectangle(cornerRadius:19,style:.continuous))
        .overlay(RoundedRectangle(cornerRadius:19,style:.continuous).strokeBorder(Color.primary.opacity(0.055)))
        .shadow(color:Color(hex:0x162C53).opacity(0.075),radius:12,y:4)
    }
}

struct MainActionStyle: ButtonStyle {
    var stop: Bool
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:15,weight:.semibold)).foregroundStyle(.white)
            .frame(width:161,height:44)
            .background(stop ? Color(hex:0xCF4142) : .primaryBlue,in:RoundedRectangle(cornerRadius:13,style:.continuous))
            .brightness(configuration.isPressed ? -0.11 : 0)
            .opacity(enabled ? 1 : 0.65)
    }
}

struct Dashboard: View {
    @ObservedObject var model: BenchModel
    @Environment(\.colorScheme) var scheme
    var status: some View {
        HStack(spacing:8) {
            if let run=model.live {
                let progress = min(1,run.elapsed / Double(run.selection.seconds))
                Text(model.stopping ? "正在停止" : model.measuringSingle ? "单线程测试中" : "多线程测试中").fontWeight(.medium)
                ProgressView(value:progress).progressViewStyle(.linear).frame(maxWidth:.infinity).tint(Color.primaryBlue)
                Text(String(format:"%.1f / %d s",run.elapsed,run.selection.seconds)).monospacedDigit()
            } else if let msg = model.notation {
                Image(systemName:"stop.circle")
                Text(msg)
            } else if let done=model.previous {
                Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.secondaryTeal)
                Text(done.id == model.history.first?.id ? "最近一次" : "历史成绩")
                Text(done.timestamp).monospacedDigit()
            } else {
                Image(systemName:"info.circle")
                Text("准备就绪，建议先关闭其他高负载应用")
            }
            if !model.running {
                Spacer(minLength:8)
                Button { model.copyResult() } label: {
                    Label(model.copied ? "已复制" : "复制结果",systemImage:model.copied ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(model.previous == nil ? Color.secondary : (scheme == .light ? Color.primaryBlue : Color(hex:0x85AAFF)))
                }.buttonStyle(.plain).disabled(model.previous == nil).help("复制本次成绩和机器配置 (⌘C)")
            }
        }.foregroundStyle(.secondary).font(.system(size:13)).frame(height:52).padding(.horizontal,5)
    }
    var controls: some View {
        HStack(spacing:13) {
            Picker("测试项目",selection:$model.mode) {
                ForEach(Selection.allCases, id:\.self) { item in Text(item.label).tag(item) }
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).fixedSize().disabled(model.running)
            Label("\(model.mode.seconds) 秒",systemImage:"timer").font(.system(size:13)).foregroundStyle(.secondary)
            Spacer()
            Button {
                if model.running { model.stop() } else { model.run() }
            } label: {
                Label(model.running ? "停止测试" : model.previous == nil ? "开始测试" : "重新测试",
                      systemImage:model.running ? "stop.fill" : "play.fill")
            }
            .buttonStyle(MainActionStyle(stop:model.running))
            .keyboardShortcut(model.running ? .cancelAction : KeyboardShortcut("r",modifiers:.command))
            .disabled(model.stopping).help(model.running ? "停止测试 (Esc)" : "开始测试 (⌘R)")
        }
    }
    var body: some View {
        let r = model.displayed
        VStack(spacing:0) {
            Banner(model:model)
            VStack(spacing:0) {
                HStack(spacing:16) {
                    ScoreTile(single:true,result:r?.single,threads:1,running:model.running,
                              omitted:r?.selection == .multi,factor:nil)
                    ScoreTile(single:false,result:r?.multi,threads:r?.machine.threads ?? Machine.current.threads,
                              running:model.running,omitted:r?.selection == .single,factor:r?.factor)
                }
                status
                Divider()
                controls.padding(.top,19)
                HStack(spacing:6) {
                    Button { model.infoOpen = true } label: {
                        Label("参考 CPU-Z Bench 17.01.64  ·  非官方实现",systemImage:"info.circle")
                    }
                    .buttonStyle(.plain).help("测试原理与计分方式")
                    .popover(isPresented:$model.infoOpen,arrowEdge:.bottom) { MethodView() }
                    Spacer()
                    Text((r?.machine ?? Machine.current).os)
                }.font(.system(size:12)).foregroundStyle(.secondary).padding(.top,19).padding(.bottom,19)
            }
            .padding(.horizontal,26).padding(.top,-38)
        }
        .frame(width:800)
        .background(scheme == .light ? Color(hex:0xF3F6FB) : Color(hex:0x181B22))
        .ignoresSafeArea()
        .sheet(isPresented:$model.historyOpen) { HistoryView(model:model) }
        .alert("测试提示",isPresented:Binding(get:{model.error != nil}, set:{ if !$0 { model.error=nil } })) {
            Button("好",role:.cancel) {}
        } message:{ Text(model.error ?? "") }
    }
}
