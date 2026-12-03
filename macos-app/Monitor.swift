import Foundation

private typealias Object = [String:Any]

private func short(_ value: Any?, limit: Int = 150) -> String {
    let raw = (value as? String) ?? (value as? [String])?.joined(separator: " ") ?? ""
    return String(raw.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ").prefix(limit))
}
private func commandSummary(_ value: Any?) -> String {
    let raw = short(value, limit: 600)
    let redacted = raw.replacingOccurrences(of: #"(?i)(--?(?:api[-_]?key|password|token|secret)|authorization:|[\w]*(?:TOKEN|PASSWORD|SECRET|API_KEY)=)(?:[=\s]*)(?:Bearer\s+)?\S+"#, with:"$1 •••",options:.regularExpression)
    return String(redacted.prefix(120))
}
private func argumentObject(_ value: Any?) -> [String:Any] {
    if let obj=value as? [String:Any] {return obj}
    guard let str=value as? String, let data=str.data(using:.utf8),
          let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any] else {return [:]}
    return obj
}

// Only use the pipeline exit status for a test when it actually covers the runner.
enum TestEvidence { case exitStatus, printedResult }
func testEvidence(_ command:String)->TestEvidence? {
    var segments=[[String]](), operators=[String](), words=[String](), word=""
    var quote:Character?, escaped=false
    func endWord(){if !word.isEmpty {words.append(word);word=""}}
    var it=Array(command.trimmingCharacters(in:.whitespacesAndNewlines))[...]
    while let c=it.popFirst() {
        if escaped {word.append(c);escaped=false;continue}
        if c=="\\" && quote != "'" {escaped=true;continue}
        if let q=quote {if c==q {quote=nil} else {word.append(c)};continue}
        if c=="'" || c=="\"" {quote=c;continue}
        if c=="2",word.isEmpty,it.starts(with:Array(">&1")) {
            let rest=it.dropFirst(3)
            guard rest.first.map({$0.isWhitespace || "|;&".contains($0)}) ?? true else{return nil}
            it=rest;continue
        }
        if "#`$<>(){}".contains(c){return nil}
        if c=="&" || c=="|" || c==";" || c=="\n" {
            endWord()
            if words.isEmpty && c=="\n" {continue}
            guard !words.isEmpty else{return nil}
            var op=String(c)
            if it.first==c && (c=="&" || c=="|"){_ = it.popFirst();op+=String(c)}
            guard op != "||" && op != "&" else{return nil}
            segments.append(words);operators.append(op);words=[];continue
        }
        if c.isWhitespace {endWord()} else {word.append(c)}
    }
    guard quote==nil && !escaped else{return nil};endWord()
    if words.isEmpty {
        guard let end=operators.last,end==";" || end=="\n" else{return nil}
        operators.removeLast()
    } else {segments.append(words)}
    guard !segments.isEmpty else{return nil}
    let start=(operators.lastIndex(where:{$0 != "|"}) ?? -1)+1
    guard testProgram(segments[start]) else{return nil}
    if start==segments.count-1{return .exitStatus}
    // A successful formatter does not establish that the upstream tests passed.
    guard segments[(start+1)...].allSatisfy({["tail","head","tee","cat"].contains($0.first ?? "")}) else{return nil}
    let prefix=segments.prefix(start)
    let setsPipefail=prefix.first==["set","-o","pipefail"] || prefix.first==["set","-euo","pipefail"]
    let simpleSetup=prefix.dropFirst().allSatisfy{$0.first=="cd"}
    return setsPipefail && simpleSetup ? .exitStatus : .printedResult
}
func runsTests(_ command:String)->Bool {testEvidence(command) != nil}
private func testProgram(_ argsIn:[String])->Bool {
    var words=argsIn
    if words.first=="env" {words.removeFirst()}
    while let flag=words.first,flag.range(of:#"^[A-Za-z_][A-Za-z0-9_]*="#,options:.regularExpression) != nil {words.removeFirst()}
    guard let first=words.first else{return false}
    let program=URL(fileURLWithPath:first).lastPathComponent
    let args=Array(words.dropFirst())
    if ["pytest","py.test","vitest","jest"].contains(program){return true}
    if program.range(of:#"^python(?:[23](?:\.\d+)?)?$"#,options:.regularExpression) != nil {
        return args.count>=2 && args[0]=="-m" && ["unittest","pytest"].contains(args[1])
    }
    if ["cargo","go","swift"].contains(program){return args.first=="test"}
    if program=="xcodebuild" {
        var skipValue=false
        for arg in args {
            if skipValue {skipValue=false;continue}
            if arg=="test" || arg=="test-without-building" {return true}
            skipValue=["-project","-workspace","-scheme","-destination","-configuration","-sdk","-derivedDataPath","-testPlan"].contains(arg)
        }
        return false
    }
    if ["npx","bunx"].contains(program){return ["vitest","jest"].contains(args.first ?? "")}
    if ["npm","pnpm","yarn","bun"].contains(program) {
        let sub=["run","exec","dlx","x"].contains(args.first ?? "") ? args.dropFirst().first : args.first
        return sub=="test" || sub?.hasPrefix("test:")==true || ["vitest","jest"].contains(sub ?? "")
    }
    return false
}

// Labels describe what the pet can see in the current call. Unknown and mixed
// commands keep the general tool pose.
private func readsForReview(_ name:String,_ command:Any?)->Bool {
    if ["read_file","read_mcp_resource","list_directory","list_files","view_image"].contains(name){return true}
    guard ["exec_command","shell_command","shell"].contains(name) else{return false}
    let argv=command as? [String] ?? []
    let shell=argv.first.map{URL(fileURLWithPath:$0).lastPathComponent} ?? ""
    if argv.count>=3,["sh","bash","zsh"].contains(shell),["-c","-lc"].contains(argv[1]) {return reviewPipeline(argv[2])}
    if !argv.isEmpty {return readProgram(argv)}
    return (command as? String).map(reviewPipeline) ?? false
}

private func reviewPipeline(_ command:String)->Bool {
    var segments=[[String]](),ops=[String](),words=[String](),word=""
    var quote:Character?, escaped=false
    func flush(){if !word.isEmpty {words.append(word);word=""}}
    var input=ArraySlice(command)
    while let c=input.popFirst() {
        if escaped {word.append(c);escaped=false;continue}
        if c=="\\" && quote != "'" {escaped=true;continue}
        if let q=quote {
            if c==q {quote=nil}
            else if q=="\"" && "$`".contains(c) {return false}
            else {word.append(c)}
            continue
        }
        if c=="'" || c=="\"" {quote=c;continue}
        if ";<>$`\n#(){}".contains(c) {return false}
        if c=="&" || c=="|" {
            flush();guard !words.isEmpty else{return false}
            if c=="&" {guard input.popFirst()=="&" else{return false}}
            segments.append(words);ops.append(c=="&" ? "&&" : "|");words=[];continue
        }
        if c.isWhitespace {flush()} else {word.append(c)}
    }
    flush();guard quote==nil,!escaped,!words.isEmpty else{return false}
    segments.append(words)
    if ops.first=="&&" {
        guard segments[0].count==2,segments[0][0]=="cd" else{return false}
        segments.removeFirst();ops.removeFirst()
    }
    guard ops.allSatisfy({$0=="|"}),readProgram(segments[0]) else{return false}
    return segments.dropFirst().allSatisfy { args in
        guard let exe=args.first else{return false}
        return ["head","tail","wc"].contains(URL(fileURLWithPath:exe).lastPathComponent)
    }
}

private func readProgram(_ words:[String])->Bool {
    guard let first=words.first else{return false}
    let exe=URL(fileURLWithPath:first).lastPathComponent
    if exe=="git" {return ["diff","status","log","show","blame"].contains(words.dropFirst().first ?? "") && !words.contains(where:{$0.hasPrefix("--output")})}
    if exe=="sed" {return words.dropFirst().first=="-n" && words.count>2 && words[2].range(of:#"^[0-9,$]+p$"#,options:.regularExpression) != nil}
    return ["cat","head","tail","ls","wc","rg"].contains(exe) && !words.contains(where:{$0.hasPrefix("--pre")})
}

struct AlertDismissals {
    let defaults:UserDefaults
    let key="dismissedErrorsV12"
    private var times:[String:Double]
    init(defaults:UserDefaults = .standard, now:Date = Date()) {
        self.defaults=defaults
        times=(defaults.dictionary(forKey:key) as? [String:Double] ?? [:]).filter { now.timeIntervalSince1970-$0.value < 86400 }
    }
    func contains(_ id:String)->Bool {times[id] != nil}
    mutating func record(_ id:String,now:Date=Date()){
        times=times.filter{ now.timeIntervalSince1970-$0.value < 86400 }
        times[id]=now.timeIntervalSince1970
        defaults.set(times,forKey:key)
    }
}

struct TurnState {
    var active=false, terminalFailure=false, hadFailure=false
    var state="idle", detail="", tool="", error="", turn=""
    var started=0.0, touched=0.0
    var tokens=0, contextWindow=0, contextUsed=0
    var calls=[String:String](), inputs=[String:String](), tested=Set<String>(), asyncInput=Set<String>()
    var needsTestSummary=Set<String>(), reviewCalls=Set<String>()
    var sawUsageRecords=false, streamInterrupted=false
    var lastCumulative:Int?
    var anonymousTurn=false, generated=false
    var previousTurns=[String]()
    var ledger=Set<String>()
    var rewards=[String]()
    var completionTime=0.0

    mutating func observe(_ record:[String:Any], now:Double=Date().timeIntervalSince1970) {
        guard let group=record["type"] as? String, let p=record["payload"] as? [String:Any] else {return}
        let type=p["type"] as? String ?? "", call=p["call_id"] as? String ?? p["id"] as? String ?? ""
        let id=p["turn_id"] as? String ?? ""
        let nested = (p["item"] as? Object)?["type"] as? String ?? ""
        let completion = group=="event_msg" && type=="item_completed"
        let reasoning = (group=="response_item" && type=="reasoning") ||
            (group=="event_msg" && ["agent_reasoning","agent_reasoning_delta"].contains(type)) ||
            (completion && nested=="Reasoning")
        let output = (group=="response_item" && type=="message" && p["role"] as? String=="assistant") ||
            (group=="event_msg" && ["agent_message","agent_message_delta"].contains(type)) ||
            (completion && nested=="AgentMessage")
        let userBoundary = (group=="event_msg" && type=="user_message") ||
            (completion && nested=="UserMessage") ||
            (group=="response_item" && type=="message" && p["role"] as? String=="user")
        let explicit = group=="event_msg" && ["task_started","turn_started"].contains(type)
        let context = group=="turn_context" && !id.isEmpty
        let callStart = group=="response_item" && ["function_call","custom_tool_call"].contains(type)
        let usage=p["turn_token_usage"] as? Object ?? p["usage"] as? Object
        let tokenInfo=p["info"] as? Object
        let lastUsage=tokenInfo?["last_token_usage"] as? Object
        let positiveUsage=(group=="token_usage_record" && (usage?["total_tokens"] as? Int ?? 0)>0) ||
            (group=="event_msg" && type=="token_count" && (lastUsage?["total_tokens"] as? Int ?? 0)>0)
        let activity = reasoning || output || userBoundary || callStart || positiveUsage ||
            (group=="event_msg" && ["waiting_for_user","request_user_input","exec_command_begin",
                                    "exec_approval_request","apply_patch_approval_request","request_permissions"].contains(type))
        let newID = !id.isEmpty && id != turn
        if !id.isEmpty && previousTurns.contains(id) {return}
        // In streams without a turn ID, new reasoning or a tool after normal completion
        // starts work again. Unattributed late usage or output alone is ambiguous.
        let inferredStart = activity && (turn.isEmpty || newID || userBoundary ||
            (state=="done" && id.isEmpty && (reasoning || callStart)))
        if (explicit || context || inferredStart) && (!active || newID) {
            if !active && !id.isEmpty && id==turn {return}
            if active && anonymousTurn && newID {
                turn=id;anonymousTurn=false
            } else {
                let history=turn.isEmpty ? previousTurns : Array((previousTurns+[turn]).suffix(32))
                self=TurnState();previousTurns=history;active=true;state="start"
                started=(p["started_at"] as? NSNumber)?.doubleValue ?? now
                if started>1e11 {started /= 1000}
                anonymousTurn=id.isEmpty;turn=anonymousTurn ? String(Int(started*1000)) : id
                touched=now
            }
        }
        guard active else{return}
        if !id.isEmpty {
            if anonymousTurn {turn=id;anonymousTurn=false}
            guard id==turn else{return}
        }
        if explicit || context {
            contextWindow=p["model_context_window"] as? Int ?? contextWindow
            return
        }
        if reasoning || output {
            touched=now
            if output {generated=true}
            progress(generated ? "token" : "start")
            return
        }
        let previous=touched
        touched=now
        if group=="token_usage_record" {
            let before=tokens
            if let usage=p["turn_token_usage"] as? [String:Any], let total=usage["total_tokens"] as? Int {
                tokens=max(tokens,total);sawUsageRecords=true
            } else if let usage=p["usage"] as? [String:Any], let total=usage["total_tokens"] as? Int {
                if !sawUsageRecords {tokens=0;sawUsageRecords=true}
                let id=short(p["response_id"]);if id.isEmpty || ledger.insert(id).inserted {tokens += max(total,0)}
            }
            if tokens>before {generated=true;progress("token")} else {touched=previous}
            return
        }
        if group=="event_msg" {
            switch type {
            case "task_complete","turn_complete":
                if !terminalFailure {
                    if !turn.isEmpty {rewards.append(turn+"/done");if hadFailure {rewards.append(turn+"/recovered")}}
                    state="done";detail="任务完成";error=""
                }
                active=false;inputs.removeAll();calls.removeAll();completionTime=now
            case "turn_aborted":
                active=false;terminalFailure=false;state="cancel";detail="任务已取消";error="";inputs.removeAll();calls.removeAll();completionTime=now
            case "turn_failed","error","stream_error":
                error=commandSummary(p["message"] ?? (p["error"] as? [String:Any])?["message"] ?? p["error"] ?? p["reason"])
                if error.isEmpty {error = type=="stream_error" ? "生成流中断，等待重试" : "Codex 报告任务错误"}
                streamInterrupted=type=="stream_error";hadFailure=true;terminalFailure=type=="turn_failed";state="failed";detail=error
                if terminalFailure {active=false;completionTime=now;inputs.removeAll();calls.removeAll()}
            case "request_user_input","exec_approval_request","apply_patch_approval_request","request_permissions","waiting_for_user","elicitation_request":
                let cmd=commandSummary(p["command"] ?? p["cmd"])
                let label = ["exec_approval_request":"等待命令审批","apply_patch_approval_request":"等待文件修改审批","request_permissions":"等待权限确认"][type] ?? "等待你回复"
                inputs[call.isEmpty ? type : call]=cmd.isEmpty ? label : label+" · "+cmd;progress("waiting")
            case "exec_command_begin":
                let label=commandSummary(p["command"])
                if !call.isEmpty {
                    calls[call]=label.isEmpty ? "执行终端命令" : label
                    if readsForReview("exec_command",p["command"]) {reviewCalls.insert(call)}
                    trackTest(p["command"],call)
                }
                progress("tool")
            case "exec_command_end":
                reviewCalls.remove(call)
                let cmd=calls.removeValue(forKey:call) ?? commandSummary(p["command"])
                let code=p["exit_code"] as? Int
                recordTest(call,code,(p["aggregated_output"] ?? p["stdout"] ?? p["output"]) as? String ?? "")
                if let n=code,n != 0 {
                    let summary=commandSummary(p["stderr"])
                    error=(cmd.isEmpty ? "命令" : cmd)+" · 退出码 "+String(n)+(summary.isEmpty ? "" : " · "+summary)
                    detail=error;hadFailure=true;state="failed"
                } else {progress("resume")}
            case "user_message":
                for key in asyncInput {inputs.removeValue(forKey:key)}
                if !asyncInput.isEmpty {asyncInput.removeAll();progress("resume")}
            case "user_input_received","approval_resolved":
                if call.isEmpty {inputs.removeAll();asyncInput.removeAll()} else {inputs.removeValue(forKey:call);asyncInput.remove(call)}
                progress("resume")
            case "token_count":
                var advanced=false
                if let info=p["info"] as? Object {
                    let last=info["last_token_usage"] as? Object
                    contextWindow=info["model_context_window"] as? Int ?? contextWindow
                    if let n=last?["input_tokens"] as? Int {contextUsed=n}
                    if let cum=(info["total_token_usage"] as? Object)?["total_tokens"] as? Int, cum > (lastCumulative ?? 0) {
                        advanced = (last?["total_tokens"] as? Int ?? 0)>0 || lastCumulative != nil
                        if !sawUsageRecords {tokens += max(0,last?["total_tokens"] as? Int ?? lastCumulative.map{cum-$0} ?? 0)}
                        lastCumulative=cum
                    }
                }
                if advanced && (state != "failed" || streamInterrupted) {generated=true;progress("token")} else {touched=previous}
            default: touched=previous
            }
            return
        }
        guard group=="response_item" else {touched=previous;return}
        if ["function_call","custom_tool_call"].contains(type) {
            let name=short(p["name"]), args=argumentObject(p["arguments"] ?? p["input"])
            let cmd=commandSummary(args["cmd"] ?? args["command"])
            let raw=p["input"] as? String ?? ""
            let category: String
            if ["apply_patch","edit_file"].contains(name) || raw.contains("tools.apply_patch(") {category="修改文件"}
            else if raw.contains("tools.exec_command(") {category="执行终端命令"}
            else if name.hasPrefix("mcp__") {category="调用 "+name}
            else {category=name.isEmpty ? "工具调用" : name}
            let label=cmd.isEmpty ? category : cmd
            if ["request_user_input","request_user_input_async","request_permissions"].contains(name) {
                if name=="request_user_input_async" {asyncInput.insert(call)}
                inputs[call] = name=="request_permissions" ? "等待权限确认" : "等待你回复"
            } else if !call.isEmpty {
                calls[call]=label
                if readsForReview(name,args["cmd"] ?? args["command"]) {reviewCalls.insert(call)}
                if ["exec_command","shell_command","shell"].contains(name) {trackTest(args["cmd"] ?? args["command"],call)}
            }
            progress("tool")
        } else if ["function_call_output","custom_tool_call_output"].contains(type) {
            if asyncInput.contains(call) {return}
            reviewCalls.remove(call)
            let pending=inputs.removeValue(forKey:call), ended=calls.removeValue(forKey:call)
            guard pending != nil || ended != nil || tested.contains(call) else {return}
            let raw=p["output"] as? String ?? ""
            let obj=argumentObject(p["output"])
            var exitCode=(obj["exit_code"] ?? obj["exitCode"]) as? Int
            let header=raw.components(separatedBy:"Output:").first ?? ""
            if exitCode==nil, let match=header.prefix(600).range(of:#"(?im)^\s*(?:process exited with code|exit code|exit_code)[: ]+(-?\d+)\s*$"#,options:.regularExpression) {
                let parts=header[match].split(whereSeparator:{!$0.isNumber && $0 != "-"});exitCode=parts.last.flatMap{Int($0)}
            }
            recordTest(call,exitCode,obj["output"] as? String ?? raw)
            if let n=exitCode,n != 0 {
                let summary=commandSummary(obj["stderr"] ?? obj["error"])
                hadFailure=true;error=(ended ?? "工具")+" · 退出码 "+String(n)+(summary.isEmpty ? "" : " · "+summary)
                state="failed";detail=error
            } else {
                progress("resume")
            }
        } else {touched=previous}
    }
    private mutating func trackTest(_ command:Any?,_ call:String){
        let result:TestEvidence?
        if let argv=command as? [String] {
            let shell=argv.first.map{URL(fileURLWithPath:$0).lastPathComponent} ?? ""
            if argv.count>=3,["sh","bash","zsh"].contains(shell),["-c","-lc"].contains(argv[1]) {
                result=testEvidence(argv[2])
            } else {result=testProgram(argv) ? .exitStatus : nil}
        } else {result=(command as? String).flatMap(testEvidence)}
        guard let evidence=result else{return}
        tested.insert(call)
        if evidence == .printedResult {needsTestSummary.insert(call)}
    }
    private mutating func recordTest(_ call:String,_ code:Int?,_ output:String){
        guard let code,tested.contains(call) else{return}
        if needsTestSummary.contains(call) && code==0 {
            let clean=output.replacingOccurrences(of:#"\x1B\[[0-9;]*[A-Za-z]"#,with:"",options:.regularExpression)
            let failing = #"(?im)^\s*(?:FAIL(?:\s|$)|--- FAIL:|.*\b[1-9]\d* (?:failed|failures?|issues?)\b|.*\btest run\b.*\bfailed\b)"#
            guard clean.range(of:failing,options:.regularExpression)==nil else{return}
            let passing = #"(?im)^\s*(?:=+\s*)?(?:[1-9]\d* passed(?:, \d+ (?:skipped|warnings?|deselected))* in [\d.]+s|Tests:\s+[1-9]\d* passed,\s*\d+ total|test result: ok\..*0 failed.*|ok[ \t]+\S+[ \t]+(?:[0-9.]+s|\(cached\))[^\r\n]*|Executed [1-9]\d* tests?, with 0 failures? \(0 unexpected\) in [^\r\n]+|Test Files[ \t]+[1-9]\d* passed(?:[ \t]+\(\d+\))?|(?:[✔✓]\s*)?Test run with [1-9]\d* tests?\b[^\r\n]*?\bpassed\b[^\r\n]*|OK)\s*(?:=+)?\s*$"#
            guard clean.range(of:passing,options:.regularExpression) != nil else{return}
        }
        needsTestSummary.remove(call);tested.remove(call)
        if code==0 {rewards.append(turn+"/test/"+call)}
    }
    private mutating func progress(_ event:String) {
        streamInterrupted=false
        if let label=inputs.sorted(by:{$0.key<$1.key}).first?.value {state="waiting";detail=label}
        else if !calls.isEmpty {
            let writing=calls.filter{!reviewCalls.contains($0.key)}
            let current=(writing.isEmpty ? calls : writing).sorted{$0.key<$1.key}[0]
            state=writing.isEmpty ? "review" : "tool";tool=current.value;detail=current.value
        }
        else {state=event;detail=event=="token" ? "正在生成" : event=="start" ? "正在思考" : "继续工作"}
        error=""
    }
}

final class SessionTail {
    let file:URL
    var offset:UInt64=0, initialEnd:UInt64=0
    var remainder=Data(), flags=TurnState()
    var id="", parent="", project="", agent="", directory="", origin=""
    var historical=true
    var liveSince=0.0
    let iso=ISO8601DateFormatter()
    let wholeSeconds=ISO8601DateFormatter()
    init(_ file:URL) {
        self.file=file
        initialEnd=(try? file.resourceValues(forKeys:[.fileSizeKey]).fileSize).map{UInt64($0)} ?? 0
        iso.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
    }
    func read(_ reward:(String)->Void) {
        guard let h=try? FileHandle(forReadingFrom:file) else {return}
        defer{try? h.close()}
        guard let end=try? h.seekToEnd() else{return}
        if end<offset {offset=0;initialEnd=end;historical=true;remainder=Data();flags=TurnState()}
        guard end>offset else{historical=false;return}
        try? h.seek(toOffset:offset)
        guard let part=try? h.read(upToCount:2*1024*1024),!part.isEmpty else{return}
        let modified=(try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? Date().timeIntervalSince1970
        let base=offset-UInt64(remainder.count)
        offset += UInt64(part.count);remainder.append(part)
        var start=0
        while let stop=remainder[start...].firstIndex(of:10) {
            defer{start=stop+1}
            guard let obj=(try? JSONSerialization.jsonObject(with:remainder[start..<stop])) as? Object, let p=obj["payload"] as? Object else {continue}
            if obj["type"] as? String=="session_meta" {
                if let v=(p["id"] ?? p["session_id"]) as? String {if !id.isEmpty && v != id {flags=TurnState()};id=v}
                parent=p["parent_thread_id"] as? String ?? ""
                agent=p["agent_path"] as? String ?? p["agent_nickname"] as? String ?? ""
                directory=p["cwd"] as? String ?? ""
                project=directory.isEmpty ? "" : URL(fileURLWithPath:directory).lastPathComponent
                origin=[p["originator"],p["source"]].compactMap{$0 as? String}.joined(separator:" ").lowercased()
                continue
            }
            let stamp=(obj["timestamp"] as? String).flatMap{(iso.date(from:$0) ?? wholeSeconds.date(from:$0))?.timeIntervalSince1970}
            flags.observe(obj,now:stamp ?? modified)
            if base+UInt64(stop+1)>initialEnd && (stamp ?? Date().timeIntervalSince1970)>=liveSince {for r in flags.rewards {reward(id+"/"+r)}}
            flags.rewards.removeAll()
        }
        remainder=Data(remainder[start...]);historical=offset<initialEnd
    }
}

struct SessionCard: Codable,Equatable {
    let id:String, thread:String, project:String, agent:String, state:String, detail:String, error:String, turn:String
    let directory:String, origin:String
    let elapsed:Int, tokens:Int, pressure:Int?, quiet:Int
}
struct Board:Codable {
    let cards:[SessionCard], rewards:[String], connected:Bool
}

final class Monitor {
    let root:URL
    var tails=[URL:SessionTail]()
    var lastScan=Date.distantPast
    var timer:DispatchSourceTimer?
    private var firstScan:Date?
    let deliver:(Board)->Void
    init(root:URL?=nil,deliver:@escaping(Board)->Void) {
        let home=ProcessInfo.processInfo.environment["CODEX_HOME"].map{URL(fileURLWithPath:$0)} ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        self.root=root ?? home.appendingPathComponent("sessions"); self.deliver=deliver
    }
    func start() {
        let timer=DispatchSource.makeTimerSource(queue:DispatchQueue(label:"shenshen.sessions",qos:.utility))
        timer.schedule(deadline:.now(),repeating:1);timer.setEventHandler{[weak self] in self?.poll()};self.timer=timer;timer.resume()
    }
    func poll(now:Date=Date()) {
        let initialPass=firstScan==nil
        if initialPass {firstScan=now}
        if now.timeIntervalSince(lastScan)>3 {
            lastScan=now
            let keys:Set<URLResourceKey>=[.contentModificationDateKey,.isRegularFileKey,.creationDateKey]
            if let files=FileManager.default.enumerator(at:root,includingPropertiesForKeys:Array(keys),options:[.skipsHiddenFiles]) {
                var recent=Set<URL>()
                for case let file as URL in files where file.pathExtension=="jsonl" {
                    guard let values=try? file.resourceValues(forKeys:keys),values.isRegularFile==true,
                          let modified=values.contentModificationDate,now.timeIntervalSince(modified)<86400 else{continue}
                    recent.insert(file)
                    if tails[file]==nil {
                        let tail=SessionTail(file)
                        if !initialPass,let launch=firstScan {
                            // An old folder can receive a resumed turn after launch.
                            tail.liveSince=launch.timeIntervalSince1970
                            if values.creationDate.map({$0>=launch})==true {tail.initialEnd=0}
                        }
                        tails[file]=tail
                    }
                }
                tails=tails.filter{recent.contains($0.key)}
            }

        }
        var all=[SessionCard](),credits=[String]()
        var parents=[String:String]()
        let stamp=now.timeIntervalSince1970
        for (_,tail) in tails {
            tail.read{credits.append($0)}
            if !tail.parent.isEmpty {parents[tail.id]=tail.parent}
            let f=tail.flags
            guard !tail.historical, !tail.id.isEmpty, f.active || f.terminalFailure || (f.completionTime>0 && stamp-f.completionTime<8) else{continue}
            let quiet=max(0,Int(stamp-f.touched))
            let stale=f.active && !["waiting","failed"].contains(f.state) && quiet>=300
            if quiet>=86400 || (stale && quiet>=20*60) {continue}
            let card=SessionCard(id:tail.id,thread:tail.parent.isEmpty ? tail.id : tail.parent,project:tail.project.isEmpty ? "Codex" : tail.project,agent:tail.agent,state:stale ? "stale" : f.state,detail:stale ? "已 "+String(quiet/60)+" 分钟没有新日志" : f.detail,error:f.error,turn:f.turn,directory:tail.directory,origin:tail.origin,elapsed:max(0,Int((f.active ? stamp : f.completionTime)-f.started)),tokens:f.tokens,pressure:f.contextWindow>0 && f.contextUsed>0 ? Int(100*Double(f.contextUsed)/Double(f.contextWindow)) : nil,quiet:quiet)
            all.append(card)
        }
        let byID=Dictionary(tails.values.filter{!$0.id.isEmpty}.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        all=all.map { c in
            var thread=c.thread,seen=Set<String>()
            while let parent=parents[thread],seen.insert(thread).inserted {thread=parent}
            return SessionCard(id:c.id,thread:thread,project:c.project,agent:c.agent,state:c.state,detail:c.detail,error:c.error,turn:c.turn,directory:byID[thread]?.directory ?? c.directory,origin:byID[thread]?.origin ?? c.origin,elapsed:c.elapsed,tokens:c.tokens,pressure:c.pressure,quiet:c.quiet)
        }
        func rank(_ c:SessionCard)->Int {
            if c.state=="waiting" && c.quiet<300 {return 0}
            if ["start","token","tool","review","resume"].contains(c.state) {return 1}
            if c.state=="waiting" {return 2}
            if c.state=="failed" {return 3}
            if c.state=="stale" {return 4}
            return 5
        }
        all.sort { a,b in
            let x=rank(a),y=rank(b)
            if x != y {return x<y}
            if a.quiet != b.quiet {return a.quiet<b.quiet}
            return a.id<b.id
        }
        deliver(Board(cards:all,rewards:credits,connected:FileManager.default.isReadableFile(atPath:root.path)))
    }
}
