import Foundation

var count=0
func check(_ value:Bool,_ name:String) {
    if !value { fatalError(name) }
    count += 1
}
func simulate(_ edges:[(Bool,Double)],step:Bool=false) -> [Gesture] {
    var b=Button()
    b.step=step
    var result=[Gesture]()
    for (d,t) in edges { result += b.edge(down:d,at:t) }
    return result + b.tick((edges.last?.1 ?? 0)+1)
}
check(simulate([(true,0),(false,0.1)]) == [.tap],"short press")
check(simulate([(true,0),(false,0.1),(true,0.2),(false,0.3)]) == [.doubleTap],"no single before double")
check(simulate([(true,0),(false,0.1),(true,0.6),(false,0.7)]) == [.tap,.tap],"separate")
check(simulate([(true,0),(true,0.2),(true,0.4),(true,1),(false,2)]) == [.hold,.release],"reject repeat")
check(simulate([(true,0),(false,0.1),(true,0.2),(false,1)]) == [.hold,.release],"second becomes hold")
check(simulate([(true,0),(false,1)],step:true) == [.tap],"pulse mode")
check(simulate([(false,0),(false,1)]) == [],"stray release")
var b=Button()
check(b.edge(down:true,at:0).isEmpty,"key down")
check(b.tick(0.36).isEmpty,"threshold")
check(b.tick(0.39) == [.hold],"begin")
check(b.tick(60.2) == [.timeout],"lost release")
check(!b.pending,"disconnect reset")
check(b.edge(down:false,at:61).isEmpty && !b.pending,"no send following lost release")
for step in [true,false] {
    var key = Button(step:step)
    _ = key.edge(down:true,at:0)
    _ = key.tick(0.4)
    check(key.tick(60) == [.timeout], "timeout once")
    check(key.edge(down:true,at:60.02).isEmpty && !key.pending, "ignore repeat after timeout")
    check(key.edge(down:false,at:60.30).isEmpty && key.tick(60.60).isEmpty, "late up cannot send")
    _ = key.edge(down:true,at:61)
    _ = key.edge(down:false,at:61.1)
    check(key.tick(61.5) == [.tap], "fresh tap works after release")
    check(simulate([(true,0),(true,60),(true,60.1),(false,60.3)],step:step) == [.timeout],
          "repeat that triggers timeout is also ignored")
    check(intent(.tap,step:step,speaking:false,hasDraft:true) == .send,"confirm")
    check(intent(.doubleTap,step:step,speaking:false,hasDraft:true) == .hide,"safe hide request")
    check(intent(.doubleTap,step:step,speaking:true,hasDraft:false) == .cancel,"double cancels")
    check(intent(.timeout,step:step,speaking:true,hasDraft:false) == .cancel,"release Fn")
    check(intent(.release,step:step,speaking:true,hasDraft:true) != .send,"never send on release")
}
check(intent(.tap,step:true,speaking:false,hasDraft:false) == .start,"step 1")
check(intent(.tap,step:true,speaking:true,hasDraft:false) == .finish,"step 2")
check(intent(.release,step:false,speaking:true,hasDraft:false) == .finish,"hold up")
let open=Session(enabled:["Start Voice","Hide Composer"],names:["Start Voice","Stop Skydive"])
let voice=Session(enabled:["Stop Voice","Hide Composer"],names:["Stop Voice","Stop Skydive"])
let busy=Session(enabled:["Start Voice","Stop Skydive","Stop Skydive and Hide Composer"],names:["Stop Skydive"])
let closed=Session(enabled:["Start Voice","Show Composer"],names:["Start Voice"])
check(closed.closed && !closed.acceptsDraft,"hidden")
check(Guard.canSend("hello","hello",focused:true,session:open),"stable")
check(Guard.canSend("hi","hi",focused:true,session:busy),"warm draft")
check(!Guard.canSend("hi","hi",focused:true,session:voice),"voice")
check(!Guard.canSend("hi","hey",focused:true,session:open),"changing")
check(!Guard.canSend("hi","hi",focused:false,session:open),"focus lost")
check(!Guard.canSend(" "," ",focused:true,session:open),"blank")
check(!Guard.canHide("draft",session:open),"draft")
check(!Guard.canHide(nil,session:open),"unreadable")
check(!Guard.canHide("",session:busy),"busy")
check(Guard.canHide("",session:open),"safe to hide")
check(Guard.canHide(" \n",session:open),"empty native editor with spacing")
print("PASS \(count) gesture, routing and draft checks")
