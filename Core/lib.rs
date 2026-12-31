//! Private C ABI used by the Swift host. No third-party runtime or worker process.
mod calendar;
use calendar::*;
use std::{cmp::Reverse, slice};

const NONE:i64 = i64::MIN;
const INVALID:i64 = NONE+1;
const DAY:i64 = 86_400_000;

#[repr(C)]
pub struct Range {offset:i64,length:i64}
#[repr(C)]
#[derive(Clone,Copy,Default)]
pub struct Raw {
    published:i64,start:i64,end:i64,kind:i64,status:i64,state:i64,precision:i64,approx:i64,bare:i64
}
#[repr(C)]
#[derive(Clone,Copy,Default,Debug)]
pub struct Notice {
    published:i64,start:i64,end:i64,kind:i64,phase:i64,deadline:i64,precision:i64,approx:i64
}
#[repr(C)]
pub struct Snapshot {reset:i64,card:i64,wake:i64,delayed:i64}

// SAFETY: byte buffers originate from withUnsafeBytes and are never stored.
unsafe fn bytes<'a>(ptr:*const u8,len:usize,limit:usize)->Option<&'a [u8]> {
    if len>limit || ptr.is_null() {return None}
    Some(unsafe {slice::from_raw_parts(ptr,len)})
}
fn extract_script(ptr: *const u8, len: usize, key: &[u8]) -> Range {
    let missing = Range { offset: 0, length: 0 };
    let Some(input) = (unsafe { bytes(ptr, len, 2_000_000) }) else { return missing };
    let Some(at) = input.windows(key.len()).position(|s| s == key) else { return missing };
    let tail = &input[at + key.len()..];
    let Some(skip) = tail.iter().position(|b| *b == b'>') else { return missing };
    let offset = at + key.len() + skip + 1;
    let Some(n) = input[offset..].windows(9).position(|s| s == b"</script>") else { return missing };
    Range { offset: offset as i64, length: n as i64 }
}
#[no_mangle]
pub unsafe extern "C" fn rc_payload(ptr:*const u8,len:usize)->Range {
    extract_script(ptr, len, b"id=\"initial-summary\"")
}
#[no_mangle]
pub unsafe extern "C" fn rc_gr_payload(ptr:*const u8,len:usize)->Range {
    extract_script(ptr, len, b"id=\"gr-data\"")
}
#[no_mangle]
pub unsafe extern "C" fn rc_valid_tag(ptr:*const u8,len:usize)->i32 {
    let Some(value)=(unsafe{bytes(ptr,len,255)}) else{return 0};
    let v=value.strip_prefix(b"W/").unwrap_or(value);
    i32::from(v.len()>=2 && v[0]==b'"' && v[v.len()-1]==b'"' &&
        v[1..v.len()-1].iter().all(|&b|(33..=126).contains(&b) && b!=b'"'))
}
#[no_mangle]
pub unsafe extern "C" fn rc_tag(ptr:*const u8,len:usize)->i64 {
    if len==0 {return 0}
    match unsafe{bytes(ptr,len,64)}.unwrap_or_default() {
        b"global_reset"=>1,b"banked_reset"=>2,b"confirmed"=>3,b"announced"=>4,
        b"unconfirmed"=>5,b"withdrawn"|b"cancelled"|b"canceled"|b"retracted"=>6,
        b"day"=>7,b"deadline"=>8,b"degraded"=>9,_=>-1
    }
}
// Distinguish withdrawn/irrelevant entries (0) from malformed public records (-1).
fn normalize(mut row:Raw,direct:Raw,bank:Raw)->Result<Option<Notice>,()> {
    let (kind,head)=match row.kind {1=>(0,direct),2=>(1,bank),_=>return Ok(None)};
    if row.state==6 {return Ok(None)}
    let phase=match row.status {3=>1,4 if row.state==5=>2,4=>0,_=>return Ok(None)};
    if row.published<=INVALID || row.start==INVALID || row.end==INVALID {return Err(())}
    let mut deadline=row.precision==8;
    if phase==0 && head.status==4 {
        if head.published==INVALID {return Err(())}
        if head.published==row.published {
            if head.end==INVALID {return Err(())}
            if row.end==NONE || head.end==row.end {
                if row.start==NONE { row.start=head.start;row.bare|=head.bare&1; }
                if row.end==NONE { row.end=head.end;row.bare|=head.bare&2; }
                if row.precision==0 {row.precision=head.precision}
                deadline|=head.precision==8;
            }
        }
    }
    if row.start==INVALID {return Err(())}
    let precision=if row.bare!=0 || row.precision==7 {
        if row.end==NONE && row.start!=NONE {row.end=row.start.saturating_add(DAY)}
        if row.start==NONE && row.end!=NONE && row.bare!=0 {row.start=row.end.saturating_sub(DAY)}
        1
    } else if row.precision==0 {-1} else {0};
    Ok(Some(Notice{published:row.published,kind,phase,start:row.start,end:row.end,
        deadline:i64::from(deadline),precision,approx:row.approx}))
}
#[no_mangle]
pub unsafe extern "C" fn rc_normalize(row:Raw,direct:Raw,bank:Raw,output:*mut Notice)->i32 {
    if output.is_null() {return -1}
    match normalize(row,direct,bank) {
        Ok(Some(item))=>{unsafe{output.write(item)};1},Ok(None)=>0,Err(())=>-1
    }
}
impl Notice {
    fn scheduled(self)->i64 {if self.end==NONE {self.start} else {self.end}}
    fn undated(self)->bool {self.phase==0 && self.scheduled()==NONE}
    fn priority(self)->i32 {
        match self.phase {0=>0,1=>2,_ if self.scheduled()>self.published=>1,_=>3}
    }
    fn date_only(self)->bool {
        if self.precision>=0 {return self.precision==1}
        self.deadline==0 && self.start!=NONE && self.end!=NONE &&
            [23,24,25].iter().any(|h|self.end.saturating_sub(self.start)==h*3_600_000)
    }
    fn event(self)->i64 {
        if self.start!=NONE && self.start<self.end && self.date_only(){return self.end-1}
        if self.scheduled()==NONE {self.published} else {self.scheduled()}
    }
    fn stage(self,now:i64)->i32 {
        if self.phase==1 {2} else if self.scheduled()==NONE || self.scheduled()>now {0}
        else if self.kind==1 {2} else {1}
    }
    fn text(self,now:i64,history:bool)->String {
        let past_day=rc_day(self.event())<rc_day(now);
        let archived=self.scheduled()==NONE && (past_day || (self.kind==0 && self.phase==2 && self.published<=now));
        if history && (archived || past_day || self.stage(now)!=0) {
            if self.kind==0 {
                if self.scheduled()!=NONE && !self.date_only(){return format!("{}   已重置",clock(self.scheduled()))}
                return "已重置".into()
            }
            if self.scheduled()!=NONE && !self.date_only(){return format!("{}   已发卡",clock(self.scheduled()))}
            return "已发卡".into()
        }
        if self.date_only() && self.scheduled()!=NONE {
            let end=self.event();
            if self.start==NONE || rc_day(self.start)==rc_day(end) {return short(end)}
            let a=rc_parts(rc_day(self.start));
            let b=rc_parts(rc_day(end));
            let right=if a.month==b.month && a.year==b.year {format!("{}日",b.day)} else {short(end)};
            return format!("{}–{}",short(self.start),right);
        }
        let mut s=match (self.start,self.end) {
            (NONE,NONE)=>return if self.kind==1 {"发卡预告".into()} else {"—".into()},
            (a,NONE)=>format!("{} 起",moment(a,now)),
            (_,b) if self.deadline!=0=>format!("{} 前",moment(b,now)),
            (a,b) if a!=NONE && a<b && rc_day(a)==rc_day(b)=>format!("{}–{}",moment(a,now),clock(b)),
            (a,b) if a!=NONE && a<b=>format!("{} 至 {}",moment(a,now),moment(b,now)),
            (_,b)=>moment(b,now)
        };
        if self.approx!=0 {s.insert_str(0,"约 ")}
        s
    }
}
#[no_mangle]
pub extern "C" fn rc_event(n:Notice)->i64 {n.event()}
#[no_mangle]
pub extern "C" fn rc_date_only(n:Notice)->i32 {i32::from(n.date_only())}
#[no_mangle]
pub extern "C" fn rc_stage(n:Notice,now:i64)->i32 {n.stage(now)}
#[no_mangle]
pub unsafe extern "C" fn rc_format(n:Notice,now:i64,history:i32,out:*mut u8,capacity:usize)->usize {
    let text=n.text(now,history!=0);
    if text.len()>capacity || out.is_null(){return 0}
    unsafe{std::ptr::copy_nonoverlapping(text.as_ptr(),out,text.len())}
    text.len()
}
#[no_mangle]
pub unsafe extern "C" fn rc_sort(ptr:*mut Notice,count:usize)->i32 {
    if count==0 || count>1000 || ptr.is_null(){return 0}
    let events=unsafe {slice::from_raw_parts_mut(ptr,count)};
    events.sort_by_key(|n|(Reverse(n.published),n.priority()));
    1
}

// Inputs are in publication order. keys belongs to Swift and has count elements.
// A single scan selects both kinds of headline, computes history dates and plans wakeups.
#[no_mangle]
pub unsafe extern "C" fn rc_snapshot(ptr:*const Notice,count:usize,now:i64,source:i64,delayed:i32,keys:*mut i64)->Snapshot {
    let stale=source!=NONE && now.saturating_sub(source)>DAY;
    let mut out=Snapshot{reset:-1,card:-1,wake:rc_next(now),delayed:i64::from(delayed!=0 || stale)};
    let mut consider=|t:i64|if t>now {out.wake=out.wake.min(t)};
    if source!=NONE {consider(source.saturating_add(DAY+1000))}
    if count==0 || count>1000 || ptr.is_null() || keys.is_null() {return out}
    let events=unsafe{slice::from_raw_parts(ptr,count)};
    let days=unsafe{slice::from_raw_parts_mut(keys,count)};
    let mut previous=[NONE;2];
    let mut precise=Vec::new();
    let mut reset_time=i64::MAX;
    let mut card_time=i64::MAX;
    let mut issued=false;
    let today=rc_day(now);
    for (index,&n) in events.iter().enumerate() {
        let scheduled=n.scheduled();
        let event=n.event();
        let day=rc_day(event);
        days[index]=if n.kind==0 && n.undated() {NONE} else {day};
        consider(if scheduled==NONE {n.published} else {scheduled});
        if n.undated(){consider(n.published.saturating_add(7*DAY+1000))}
        if n.kind==0 {
            if !n.date_only() && (n.phase==1 || scheduled!=NONE) {precise.push((n.published,event))}
            if n.date_only() && n.start!=NONE && n.end!=NONE &&
                precise.iter().any(|&(p,t)|p>n.published && t>=n.start && t<=n.end) {
                    days[index]=NONE;
                    continue
                }
        }
        let k=usize::from(n.kind!=0);
        if scheduled!=NONE && n.phase!=1 {previous[k]=n.published;}
        if n.phase==1 && scheduled==NONE && previous[k]==n.published {continue}
        if n.undated() {if now.saturating_sub(n.published)>7*DAY {continue}}
        else if day<today {continue}
        if n.kind==0 {
            if n.stage(now)==0 && scheduled!=NONE && scheduled<reset_time {
                reset_time=scheduled;out.reset=index as i64;
            }
        } else if !issued {
            let done=n.stage(now)==2;
            let time=if scheduled==NONE {i64::MAX} else {scheduled};
            if out.card<0 || done || time<card_time {out.card=index as i64;card_time=time;issued=done;}
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test] fn all_days_in_a_gregorian_cycle(){
        for d in 0..146097 {
            let c=rc_parts(d);
            assert_eq!(rc_key(c.year,c.month,c.day),d);
            assert_eq!(rc_day(rc_midnight(d)),d);
            assert_eq!(rc_day(rc_midnight(d)-1),d-1);
            let g=rc_grid(d,1);
            assert_eq!(rc_parts(g.start).weekday,0);
            assert!(g.rows==5||g.rows==6);
            assert!(d>=g.start && d<g.start+7*g.rows);
        }
    }
    #[test] fn leap_and_boundaries(){
        assert_eq!(rc_key(1970,1,1),0);
        assert_eq!(rc_key(1900,2,29),NONE);
        assert_eq!(rc_key(2000,2,29),11016);
        assert_eq!(rc_parts(rc_shift(rc_key(2026,12,31),1,1)).year,2027);
        assert_eq!(rc_next(-1),0);
        assert_eq!(rc_cooldown(0,0),5);
        assert_eq!(rc_cooldown(300000,0),0);
    }
    #[test] fn invalid_inputs_are_bounded(){
        assert_eq!(unsafe {rc_payload(std::ptr::null(),0)}.length,0);
        let b=b"id=\"initial-summary\">{}";
        assert_eq!(unsafe {rc_payload(b.as_ptr(),b.len())}.length,0);
        let mut target=[0u8;1];
        assert_eq!(unsafe{rc_format(Notice::default(),0,1,target.as_mut_ptr(),1)},0);
        assert_eq!(target,[0]);
    }
    #[test] fn date_only_and_withdrawals(){
        let mut row=Raw{kind:1,status:4,published:0,start:0,end:NONE,bare:1,..Raw::default()};
        let n=normalize(row,Raw::default(),Raw::default()).unwrap().unwrap();
        assert!(n.date_only());
        assert_eq!(n.end,DAY);
        assert_eq!(n.stage(DAY-1),0);
        row.state=6;
        assert!(normalize(row,Raw::default(),Raw::default()).unwrap().is_none());
    }
    #[test] fn gemini_payload_extraction(){
        let html = br#"<html><script type="application/json" id="gr-data">{"resets":[]}</script></html>"#;
        let r = unsafe { rc_gr_payload(html.as_ptr(), html.len()) };
        assert_eq!(&html[r.offset as usize..(r.offset + r.length) as usize], br#"{"resets":[]}"#);
        let missing = unsafe { rc_payload(html.as_ptr(), html.len()) };
        assert_eq!(missing.length, 0);
    }
    #[test] fn past_dates_never_show_preview(){
        let past_card = Notice{published:100_000,kind:1,phase:2,start:NONE,end:NONE,deadline:0,precision:-1,approx:0};
        assert_eq!(past_card.text(200_000, true), "发卡预告");
        assert_eq!(past_card.text(DAY + 1_000, true), "已发卡");
        let past_auto = Notice{published:100_000,kind:0,phase:0,start:NONE,end:NONE,deadline:0,precision:-1,approx:0};
        assert_eq!(past_auto.text(DAY + 1_000, true), "已重置");
        let past_dated_card = Notice{published:100_000,kind:1,phase:2,start:NONE,end:200_000,deadline:1,precision:0,approx:0};
        assert_eq!(past_dated_card.text(DAY + 1_000, true), "08:03   已发卡");
    }
    #[test] fn undated_and_superseded_auto_omit_calendar_dots(){
        let undated = Notice{published:100_000,kind:0,phase:0,start:NONE,end:NONE,deadline:0,precision:-1,approx:0};
        let confirmed = Notice{published:90_000,kind:0,phase:1,start:NONE,end:NONE,deadline:0,precision:-1,approx:0};
        let precise = Notice{published:2 * DAY + 1_000,kind:0,phase:2,start:NONE,end:2 * DAY + 1_800_000,deadline:1,precision:0,approx:0};
        let broad = Notice{published:DAY,kind:0,phase:2,start:DAY,end:2 * DAY + 3_600_000,deadline:0,precision:1,approx:0};
        let card = Notice{published:100_000,kind:1,phase:0,start:NONE,end:NONE,deadline:0,precision:-1,approx:0};
        let rows = [undated, confirmed, precise, broad, card];
        let mut keys = [0i64; 5];
        let snap = unsafe { rc_snapshot(rows.as_ptr(), rows.len(), 150_000, NONE, 0, keys.as_mut_ptr()) };
        assert_eq!(keys[0], NONE);
        assert_eq!(keys[1], rc_day(90_000));
        assert_eq!(keys[2], rc_day(2 * DAY + 1_800_000));
        assert_eq!(keys[3], NONE);
        assert_eq!(keys[4], rc_day(100_000));
        assert_eq!(snap.reset, 2);
        assert_eq!(snap.card, 4);
    }
}
