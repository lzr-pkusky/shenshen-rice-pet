import Foundation
func rec(_ group:String,_ type:String,_ extra:[String:Any]=[:])->[String:Any]{
    var p=extra;p["type"]=type;return ["type":group,"payload":p]
}
var checks=0
func verify(_ condition:@autoclosure ()->Bool,_ title:String){
    precondition(condition(),title);checks+=1
}
var t=TurnState()
func event(_ type:String,_ extra:[String:Any]=[:]){t.observe(rec("event_msg",type,extra))}
func item(_ type:String,_ extra:[String:Any]=[:]){t.observe(rec("response_item",type,extra))}
event("task_started",["turn_id":"t","model_context_window":100])
event("stream_error",["message":"stream interrupted"]);verify(t.state=="failed","stream failure visible")
event("agent_message_delta");verify(t.state=="token" && t.error.isEmpty,"stream recovers")
item("function_call",["name":"exec_command","call_id":"a","arguments":"{\"cmd\":\"pytest -q\"}"])
verify(t.state=="tool" && t.detail=="pytest -q","tool name and command")
event("exec_approval_request",["call_id":"b","command":["git","push"]])
event("agent_message_delta");verify(t.state=="waiting" && t.detail.contains("git push"),"approval outranks tokens")
item("function_call_output",["call_id":"a","output":"{\"exit_code\":0}"]);verify(t.state=="waiting","other output cannot resolve approval")
event("approval_resolved",["call_id":"b"]);verify(t.state=="resume","resume")
item("function_call",["name":"request_user_input_async","call_id":"q"]);item("function_call_output",["call_id":"q","output":"queued"]);verify(t.state=="waiting","async remains blocked")
event("user_message");verify(t.state=="resume","answer resumes")
t.observe(rec("token_usage_record","",["turn_token_usage":["total_tokens":321]]))
event("token_count",["info":["last_token_usage":["input_tokens":33,"total_tokens":20],"model_context_window":100]])
verify(t.tokens==321 && t.contextUsed==33,"usage not double counted")
event("stream_error");event("task_complete");verify(!t.active && t.state=="done","complete after retry")
verify(Set(t.rewards)==Set(["t/test/a","t/done","t/recovered"]),"event-based rewards")
event("task_started",["turn_id":"new"]);event("turn_failed",["message":"fatal"]);event("agent_message_delta");verify(t.terminalFailure && !t.active,"terminal failure remains")
event("task_started",["turn_id":"retry"]);verify(t.error.isEmpty && t.active,"fresh turn")
let fm=FileManager.default
let root=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer{try? fm.removeItem(at:root)}
let df=DateFormatter();df.dateFormat="yyyy/MM/dd"
let folder=root.appendingPathComponent(df.string(from:Date()));try! fm.createDirectory(at:folder,withIntermediateDirectories:true)
let a=UUID().uuidString,b=UUID().uuidString
func append(_ id:String,_ obj:[String:Any]){
    let path=folder.appendingPathComponent(id+".jsonl")
    if !fm.fileExists(atPath:path.path){fm.createFile(atPath:path.path,contents:nil)}
    let h=try! FileHandle(forWritingTo:path);defer{try? h.close()};try! h.seekToEnd()
    try! h.write(contentsOf:JSONSerialization.data(withJSONObject:obj)+Data([10]))
}
func meta(_ id:String,_ parent:String="")->[String:Any] {["type":"session_meta","payload":["id":id,"cwd":"/demo/Project","parent_thread_id":parent]]}
append(a,meta(a));append(b,meta(b,a))
var board=Board(cards:[],rewards:[],connected:false)
let mon=Monitor(root:root){board=$0};mon.poll()
append(a,rec("event_msg","task_started",["turn_id":"a1"]));append(a,rec("event_msg","request_user_input"))
append(b,rec("event_msg","task_started",["turn_id":"b1"]));mon.poll()
verify(board.cards.count==2 && board.cards[0].id==a && board.cards[1].thread==a,"queued chat and child deep link")
append(a,rec("event_msg","approval_resolved"));mon.poll(now:Date().addingTimeInterval(320))
verify(board.cards.allSatisfy{$0.state=="stale"},"inactivity signaled without fabricated terminal failure")
mon.poll(now:Date().addingTimeInterval(1201))
verify(board.cards.isEmpty,"20-minute interrupted sessions release control")
append(b,rec("event_msg","agent_message_delta"));mon.poll()
verify(board.cards.contains{$0.id==b && $0.state=="token"},"progress reactivates an expired session")
append(a,rec("event_msg","task_complete"));mon.poll()
verify(board.rewards.count==1,"one live completion");mon.poll();verify(board.rewards.isEmpty,"no replay credit")
let c=UUID().uuidString;append(c,meta(c));append(c,rec("event_msg","task_started"));append(c,rec("event_msg","task_complete"));append(c,["type":"padding","payload":["unused":String(repeating:"X",count:5_000_000)]])
let tail=SessionTail(folder.appendingPathComponent(c+".jsonl"))
for _ in 0..<5 {tail.read{_ in fatalError("bootstrap reward")}}
verify(!tail.flags.active && tail.flags.state=="done","large completed log stays complete")
for command in ["pnpm run test:unit","yarn test","bun test","vitest run","npx jest","python3 -m unittest discover","xcodebuild -scheme Fish test"] {
    verify(runsTests(command),"recognises "+command)
}
for command in ["echo pytest","echo yarn test","vitest-report","npm run build","pytest || true","pnpm install"] {
    verify(!runsTests(command),"ignores "+command)
}
event("task_started",["turn_id":"usage"])
func count(_ cumulative:Int){event("token_count",["info":["total_token_usage":["total_tokens":cumulative],"last_token_usage":["total_tokens":11]]])}
count(500);event("stream_error");count(500);verify(t.state=="failed","duplicate usage keeps error")
count(510);verify(t.state=="token" && t.tokens==22,"advanced usage-only recovery")
event("turn_failed");count(520);verify(t.state=="failed","late usage cannot revive a terminal error")
event("task_started",["turn_id":"reward"]);event("exec_command_begin",["call_id":"x","command":["/bin/zsh","-lc","pnpm test"]])
event("exec_command_end",["call_id":"x","exit_code":0]);item("function_call_output",["call_id":"x","output":"exit code 0"])
verify(t.rewards==["reward/test/x"],"one test reward for duplicate end events")
event("exec_command_begin",["call_id":"later","command":["vitest","run"]])
event("exec_command_end",["call_id":"later"])
item("function_call_output",["call_id":"later","output":"Process exited with code 0\nOutput:\nOK"])
verify(t.rewards.contains("reward/test/later"),"delayed explicit exit code earns a test credit")
item("function_call",["name":"exec_command","call_id":"output","arguments":["cmd":"pnpm test"]])
item("function_call_output",["call_id":"output","output":"Output:\nProcess exited with code 0"])
verify(!t.rewards.contains("reward/test/output"),"stdout text is not an exit status")
let suite="local.shenshen.qa."+UUID().uuidString, defaults=UserDefaults(suiteName:suite)!
var dismissals=AlertDismissals(defaults:defaults);dismissals.record("thread/turn/failed")
verify(AlertDismissals(defaults:defaults).contains("thread/turn/failed") && !dismissals.contains("thread/other/failed"),"error dismissal survives restart and is turn scoped")
verify(!AlertDismissals(defaults:defaults,now:Date().addingTimeInterval(86401)).contains("thread/turn/failed"),"old dismissal expires")
defaults.removePersistentDomain(forName:suite)
for cmd in ["cd repo && pytest -q","cd 'A && B'; pnpm test","pytest | tail -n 40"] {verify(runsTests(cmd),cmd)}
for cmd in ["echo 'cd repo && pytest'","pytest && echo finished","false || pytest","pytest | echo ok"] {verify(!runsTests(cmd),cmd)}
event("task_started",["turn_id":"pipe"])
func pipeCase(_ id:String,_ summary:String){
    item("function_call",["name":"exec_command","call_id":id,"arguments":["cmd":"cd repo && pytest | tail -n 40"]])
    item("function_call_output",["call_id":id,"output":["exit_code":0,"output":summary]])
}
pipeCase("bad","1 failed in 0.2s");pipeCase("good","3 passed in 0.21s")
verify(t.rewards==["pipe/test/good"],"piped runner needs positive test result")
event("exec_command_begin",["call_id":"literal","command":["echo","cd repo && pytest"]])
event("exec_command_end",["call_id":"literal","exit_code":0])
verify(!t.rewards.contains("pipe/test/literal"),"an argv argument is not shell input")

for command in ["go test ./... 2>&1 | tail -20","swift test 2>&1","vitest run 2>&1|cat"] { verify(runsTests(command),command) }
for command in ["go test 2>file","swift test 2>&2","vitest run 2>&12","echo 'go test 2>&1'"] {verify(!runsTests(command),command)}
event("task_started",["turn_id":"runners"])
for (i,fixture) in [("go test ./...", "ok  example.com/lib  0.023s",true),("go test ./...", "ok  example.com/lib  (cached)\nFAIL  example.com/bad",false),("vitest run"," Test Files  2 passed (2)",true),("vitest run"," Test Files 1 failed | 2 passed (3)",false),("swift test","✔ Test run with 3 tests in 1 suite passed after 0.003 seconds.",true),("swift test","Executed 4 tests, with 0 failures (0 unexpected) in 0.037 (0.039) seconds",true),("swift test","Test run with 3 tests failed after 1 second.",false),("go test ./...", "",false)].enumerated() {
    let id=String(i)
    item("function_call",["name":"exec_command","call_id":id,"arguments":["cmd":fixture.0+" 2>&1 | tail -20"]])
    item("function_call_output",["call_id":id,"output":["exit_code":0,"output":fixture.1]])
    verify(t.rewards.contains("runners/test/"+id)==fixture.2,fixture.0+" evidence "+id)
}
event("task_started",["turn_id":"reads"])
for (id,cmd) in [("a","git diff"),("b","rg needle file"),("c","cat file")] {
    item("function_call",["name":"exec_command","call_id":id,"arguments":["cmd":cmd]])
    verify(t.state=="review",cmd)
    item("function_call_output",["call_id":id,"output":"ok"])
}
for (cmd,expected) in [("cd 'Demo App' && git diff | head -20","review"),("rg 'a|b' file | wc -l","review"),("cd repo && cat file | tail -8","review"),("cd repo && cat file | tee log","tool"),("cd a && cd b && ls","tool"),("cat f || tail f","tool"),("cd repo && git diff >out","tool"),("cd repo && make | head","tool")] {
    event("exec_command_begin",["call_id":"pipe","command":["/bin/zsh","-lc",cmd]])
    verify(t.state==expected,cmd);event("exec_command_end",["call_id":"pipe","exit_code":0])
}
item("function_call",["name":"read_file","call_id":"r"]);verify(t.state=="review","named read")
event("exec_command_begin",["call_id":"w","command":["/bin/zsh","-lc","cat file > other"]]);verify(t.state=="tool","write outranks read")
event("exec_command_end",["call_id":"w","exit_code":0]);verify(t.state=="review","remaining reader restored")
event("exec_approval_request",["call_id":"q"]);verify(t.state=="waiting","approval outranks read")
event("approval_resolved",["call_id":"q"]);verify(t.state=="review","review resumes")
var resumed=TurnState()
resumed.observe(rec("response_item","reasoning"),now:100)
verify(resumed.active && resumed.state=="start","reasoning bootstraps a missing start marker")
resumed.observe(rec("turn_context","",["turn_id":"resume-one"]),now:101)
verify(resumed.turn=="resume-one" && resumed.started==100,"bind real ID without restarting inferred turn")
resumed.observe(rec("event_msg","agent_reasoning_delta"))
resumed.observe(rec("event_msg","token_count",["info":NSNull()]))
verify(resumed.state=="start","reasoning and empty usage keep thinking")
resumed.observe(rec("event_msg","item_completed",["turn_id":"resume-one","item":["type":"AgentMessage"]]))
verify(resumed.state=="token","nested message advances generation")
resumed.observe(rec("event_msg","item_completed",["item":["type":"Reasoning"]]))
verify(resumed.state=="token","late reasoning keeps work active")
resumed.observe(rec("event_msg","task_complete",["turn_id":"resume-one"]))
resumed.observe(rec("token_usage_record","",["turn_id":"resume-one","turn_token_usage":["total_tokens":10]]))
verify(!resumed.active,"late terminal usage ignored")
resumed.observe(rec("event_msg","item_completed",["turn_id":"resume-two","item":["type":"Reasoning"]]))
verify(resumed.active && resumed.state=="start","new reasoning turn without explicit start")
resumed.observe(rec("response_item","message",["role":"assistant"]))
verify(resumed.state=="token","assistant response advances generation")
resumed.observe(rec("token_usage_record","",["turn_id":"resume-one","turn_token_usage":["total_tokens":90]]))
verify(resumed.turn=="resume-two" && resumed.tokens==0,"old usage cannot replace current turn")
var noMarker=TurnState()
noMarker.observe(rec("event_msg","token_count",["info":NSNull()]))
verify(!noMarker.active,"empty usage cannot start a phantom turn")
noMarker.observe(rec("response_item","reasoning"))
noMarker.observe(rec("event_msg","task_complete"))
noMarker.observe(rec("event_msg","agent_reasoning_delta"))
verify(noMarker.active && noMarker.state=="start","anonymous continuation after normal completion")
let oldFolder=root.appendingPathComponent("2001/01/01")
try! fm.createDirectory(at:oldFolder,withIntermediateDirectories:true)
let fixtureNow=Date()
func oldFile(_ id:String,_ events:[[String:Any]],age:Double){
    let instant=ISO8601DateFormatter().string(from:fixtureNow.addingTimeInterval(-age))
    let file=oldFolder.appendingPathComponent(id+".jsonl")
    var lines=Data()
    for var obj in [meta(id)]+events {
        obj["timestamp"]=instant
        lines+=try! JSONSerialization.data(withJSONObject:obj)+Data([10])
    }
    try! lines.write(to:file)
    try! fm.setAttributes([.modificationDate:fixtureNow.addingTimeInterval(-age)],ofItemAtPath:file.path)
}
oldFile("expired",[rec("response_item","reasoning")],age:90000)
oldFile("recent",[rec("response_item","reasoning")],age:5)
oldFile("historical-failure",[rec("event_msg","task_started"),rec("event_msg","turn_failed")],age:2000)
oldFile("quiet",[rec("response_item","reasoning")],age:500)
oldFile("pending",[rec("event_msg","exec_approval_request")],age:10)
var sortedCards=[SessionCard]()
let multi=Monitor(root:oldFolder.deletingLastPathComponent().deletingLastPathComponent()){sortedCards=$0.cards}
multi.poll(now:fixtureNow)
verify(sortedCards.map{$0.id}==["pending","recent","historical-failure","quiet"],"old folder discovery, 24h cutoff, live waiting and work priority")
print("PASS "+String(checks)+" native monitor regressions")
