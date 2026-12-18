#!/bin/bash
# Mac graphical session required. Host the actual containers with synthetic child views.
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/layout.swift" <<'SWIFT'
import SwiftUI
import AppKit
struct Probe:NSViewRepresentable {
 let name:String
 func makeNSView(context:Context)->NSView {let v=NSView();v.identifier = .init(name);return v}
 func updateNSView(_ v:NSView,context:Context){}
}
enum DeskTheme {static let accent=Color.blue, mutedText=Color.gray, backgroundColors=[Color.black, .black,.black]}
enum LocalAIService {static let safetyNote="Sample"}
struct Layout:View {
 var count:Int
 var focusedHome:Bool {count>0}
 var threadScrollKey:Int {count}
 @State var showingDashboard=false
 let compactHome=false, reduceChatMotion=true, homeControlsWidth:CGFloat=1060
 struct Assistant {let isTimerRunning=false}
 let assistant=Assistant()
 let caseShortcuts=EmptyView(),dashboard=Color.gray,caseStatus=EmptyView(),timerPanel=EmptyView(),homeDock=Text("Dock")
 var homeFace:some View {Color.blue.frame(width:280,height:150)}
 var commandPanel:some View {Probe(name:"input").frame(height:46)}
 var threadContent:some View {VStack(spacing:16){ForEach(0..<count,id:\.self){i in Probe(name:"row\(i)").frame(width:200,height:40)}}}
 var body:some View {homeWorkspace}
SWIFT
sed -n '/private var homeWorkspace:/,/private var chatWorkspace:/{ /private var chatWorkspace:/!p; }; /private var focusedConversation:/,/private var dashboard:/{ /private var dashboard:/!p; }' MADeskAssistant/ContentView.swift >> "$tmp/layout.swift"
cat >> "$tmp/layout.swift" <<'SWIFT'

}
@main struct Runner {
 @MainActor static func main(){
 _ = NSApplication.shared
 for size in [CGSize(width:720,height:540),CGSize(width:1400,height:920)]{
 let host=NSHostingView(rootView:Layout(count:0))
 host.sizingOptions=[]
 let win=NSWindow(contentRect:CGRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
 win.contentView=host
 for count in [0,3,40]{
 host.rootView=Layout(count:count)
 host.layoutSubtreeIfNeeded()
 RunLoop.current.run(until:Date().addingTimeInterval(0.4))
 var frames=[String:CGRect]()
 func visit(_ v:NSView){
 if let id=v.identifier?.rawValue { frames[id]=v.convert(v.bounds,to:host) }
 for child in v.subviews {visit(child)}
 }
 visit(host)
 guard let input=frames["input"], host.bounds.contains(input), host.isFlipped else {fatalError("Input outside Home")}
 precondition(abs(input.maxY - size.height + 14) < 2)
 if count == 3 {precondition((80...130).contains(frames["row0"]!.minY))}
 if count == 40 {precondition(frames["row39"]!.maxY < input.minY && frames["row39"]!.minY > 84)}
 print("PASS",size,count)
 }
 }
 }
}
SWIFT
swiftc -parse-as-library "$tmp/layout.swift" -o "$tmp/layout"
"$tmp/layout"
