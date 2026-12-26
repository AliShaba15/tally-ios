import Foundation
var fails=0
func eq<T:Equatable>(_ a:T,_ b:T,_ m:String,line:Int=#line){ if a != b {fails+=1;print("FAIL \(line) \(m): got \(a) want \(b)")} }
// Day vs Foundation across 60 years, in several time zones
for tz in ["Europe/Berlin","America/Los_Angeles","Pacific/Apia","Asia/Kolkata"] {
  var c=Calendar(identifier:.gregorian); c.timeZone=TimeZone(identifier:tz)!
  for hour in [0,12,23] { var d=c.date(from:DateComponents(year:2020,month:1,day:1,hour:hour,minute:hour==23 ? 59:0))!; var last:Day?
    for _ in 0..<9000 { let x=Day(d,calendar:c); let k=c.dateComponents([.year,.month,.day,.weekday],from:d)
      if x.civil != (k.year!,k.month!,k.day!) || x.weekday != (k.weekday!+5)%7 {fails+=1}
      if let l=last, x-l != 1 && tz != "Pacific/Apia" {fails+=1}
      last=x; d=c.date(byAdding:.day,value:1,to:d)! } } }
let t=Day(year:2026,month:12,day:26) // Saturday
eq(t.weekday,5,"sat"); eq(t.date.timeIntervalSince1970 > 0,true,""); eq(Day(t.date),t,"round trip")
eq(t.addingMonths(1).civil.year,2027,"dec->jan"); eq(t.addingMonths(1).civil.month,1,""); eq(t.addingMonths(-12).civil.month,12,"")
var a=Habit(name:"s",symbol:"",color:"",kind:.avoid,start:t)
eq(a.current(on:t),1,"first day"); eq(a.current(on:t+1),2,"next midnight")
a.start=t-9; eq(a.current(on:t),10,"backdated")
a.toggle(t); eq(a.current(on:t),0,"slip"); eq(a.best(on:t),9,"best kept"); eq(a.current(on:t+1),1,"day after")
a.toggle(t); eq(a.current(on:t),10,"undo")
a.toggle(t-9); eq(a.current(on:t),9,"slip on start"); eq(a.best(on:t),9,"")
a.toggle(t-4); eq(a.current(on:t),4,""); eq(a.best(on:t),4,"gap 4")
a.start=t-2; eq(a.current(on:t),3,"old slips ignored after moving start")
a.start=t+3; eq(a.current(on:t),0,"future start")
let w=t.weekStart
var g=Habit(name:"g",symbol:"",color:"",kind:.weekly,start:t,targets:[.init(from:w,count:3)])
eq(g.current(on:t),0,"none"); 
for k in 1...3 { for d in [0,2,4] {g.toggle(w-7*k+d)} }
eq(g.current(on:t),3,"open week doesn't break"); eq(g.current(on:w),3,"monday")
for d in [0,1,2]{g.toggle(w+d)}; eq(g.current(on:t),4,"met this week"); eq(g.current(on:t+7),4,"next week open"); eq(g.current(on:t+14),0,"missed week breaks"); eq(g.best(on:t+14),4,"best")
g.toggle(w+3); eq(g.current(on:t),4,"extra session"); 
g.setTarget(5,from:t); eq(g.current(on:t),0,"first-week correction covers all"); g.setTarget(4,from:t); eq(g.targets.count,1,"")
g.targets=[.init(from:w-70,count:3)]; g.setTarget(5,from:t); g.setTarget(4,from:t); eq(g.targets.count,2,"replace same week"); eq(g.target(inWeekOf:t-7),3,""); eq(g.current(on:t),4,"")
g.toggle(w-14); eq(g.current(on:t),2,"gap"); 
eq(a.nextMilestone(after:0),3,""); eq(a.nextMilestone(after:365),730,""); eq(a.nextMilestone(after:364),365,"")
let f=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try! FileManager.default.createDirectory(at:f,withIntermediateDirectories:true)
eq(try! Storage.load(from:f),nil,"no file"); let db=Database(habits:[a,g]); try! Storage.save(db,to:f); eq(try! Storage.load(from:f),db,"save/load")
try! Data("junk".utf8).write(to:Storage.file(in:f)); do{_=try Storage.load(from:f);fails+=1}catch is DecodingError{}catch{fails+=1;print(error)}
Storage.setAside(in:f); eq(try! FileManager.default.contentsOfDirectory(atPath:f.path).count,1,"kept aside"); eq(try! Storage.load(from:f),nil,"")
print(fails==0 ? "ALL PASS":"\(fails) FAILED")
