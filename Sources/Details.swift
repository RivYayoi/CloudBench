import SwiftUI

struct MethodView: View {
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("测试说明").font(.system(size:19,weight:.semibold))
            Text("CloudBench 1.0  ·  参考 CPU-Z Bench 17.01.64").font(.system(size:13,weight:.medium)).foregroundStyle(.secondary)
            Divider()
            Text("每个线程逐行计算 1024 × 1024 的云层图像。窗口上方展示了这套算法生成的第一帧。")
            Text("完整测试先运行多线程，再运行单线程，各 10 秒。只计入时限内完成的整行像素。")
            Text("得分 = 完成像素数 ÷ 耗时毫秒数").fontWeight(.semibold)
            Text("曲线每 0.2 秒取样一次，移入指针可查看分数。倍率为多线程得分除以单线程得分。")
            Divider()
            Text("本工具为独立实现。编译器、系统调度及电源状态会影响结果，建议用同版本 CloudBench 的成绩互相比较。").foregroundStyle(.secondary)
            HStack(spacing:18) {
                Link("CPUID 算法说明", destination:URL(string:"https://www.cpuid.com/news/51-cpu-z-1-79-new-benchmark-new-scores.html")!)
                Link("参考实现 cpuz-clouds",destination:URL(string:"https://github.com/lebowitz/cpuz-clouds")!)
            }
        }.font(.system(size:13)).lineSpacing(3).fixedSize(horizontal:false,vertical:true).padding(22).frame(width:380)
    }
}

struct HistoryView: View {
    @ObservedObject var model: BenchModel
    @State private var clear = false
    @State private var hover: UUID?
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("历史记录").font(.system(size:22,weight:.bold))
                Spacer()
                Button("完成") { model.historyOpen = false }.keyboardShortcut(.defaultAction)
            }.padding(.bottom,14)
            HStack {
                Text("测试时间与处理器")
                Spacer()
                Text("单线程").frame(width:84,alignment:.trailing)
                Text("多线程").frame(width:92,alignment:.trailing)
                Text("倍率").frame(width:82,alignment:.trailing)
                Color.clear.frame(width:14,height:1)
            }.font(.system(size:12,weight:.medium)).foregroundStyle(.secondary).padding(.horizontal,12).frame(height:34)
            Divider()
            if model.history.isEmpty {
                VStack(spacing:15) {
                    Image(systemName:"clock.arrow.circlepath").font(.system(size:32))
                    Text("完成测试后，成绩会保存在这里。")
                }.foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:2) {
                        ForEach(model.history) { item in
                            Button { model.select(item) } label: {
                                HStack(spacing:8) {
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(item.timestamp).monospacedDigit().fontWeight(.medium)
                                        Text(item.machine.name).font(.system(size:11)).foregroundStyle(.secondary)
                                            .lineLimit(1).truncationMode(.tail)
                                    }
                                    Spacer(minLength:0)
                                    Text(item.single?.display ?? "—").frame(width:84,alignment:.trailing)
                                    Text(item.multi?.display ?? "—").frame(width:92,alignment:.trailing)
                                    Text(item.factor ?? "—").frame(width:82,alignment:.trailing).foregroundStyle(.secondary)
                                    Image(systemName:"chevron.right").font(.system(size:11)).frame(width:14).foregroundStyle(.tertiary)
                                }.font(.system(size:13)).monospacedDigit().padding(.horizontal,12).frame(height:54)
                                 .contentShape(Rectangle())
                                 .background((hover == item.id || model.previous?.id == item.id) ? Color.accentColor.opacity(0.11) : .clear,
                                             in:RoundedRectangle(cornerRadius:9))
                            }.buttonStyle(.plain).help("在主窗口查看本次成绩和曲线")
                             .onHover { over in hover = over ? item.id : nil }
                        }
                    }.padding(.vertical,6)
                }
            }
            Divider()
            HStack {
                Text("仅在本机保留最近 30 次成绩").font(.system(size:12)).foregroundStyle(.secondary)
                Spacer()
                Button("清空记录",role:.destructive) { clear=true }.disabled(model.history.isEmpty)
            }.padding(.top,18)
        }.padding(24).frame(width:640,height:430)
         .onExitCommand { model.historyOpen = false }
         .alert("清空所有测试记录？",isPresented:$clear) {
            Button("取消",role:.cancel) {}
            Button("清空",role:.destructive) { model.clearHistory() }
         } message: { Text("这会删除本机保存的全部成绩和曲线，无法撤销。") }
    }
}
