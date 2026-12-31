//! Civil dates use days relative to 1970-01-01. There is no dependency on the host time zone.
use super::{DAY, NONE};
const OFFSET: i64 = 8 * 3_600_000;

#[repr(C)]
#[derive(Debug, PartialEq)]
pub struct Civil { pub year:i32, pub month:i32, pub day:i32, pub weekday:i32 }

#[repr(C)]
pub struct Grid { pub anchor:i64, pub start:i64, pub rows:i64 }

#[no_mangle]
pub extern "C" fn rc_day(time:i64)->i64 {
    time.saturating_add(OFFSET).div_euclid(DAY)
}
#[no_mangle]
pub extern "C" fn rc_minute(time:i64)->i64 {
    time.saturating_add(OFFSET).rem_euclid(DAY) / 60_000
}
#[no_mangle]
pub extern "C" fn rc_midnight(day:i64)->i64 {
    day.saturating_mul(DAY).saturating_sub(OFFSET)
}

// Gregorian calendars repeat every 400 years. March starts the arithmetic year so
// that leap days come last. 719468 shifts the March epoch to the Unix epoch.
#[no_mangle]
pub extern "C" fn rc_parts(day:i64)->Civil {
    let day=day.clamp(-1_000_000,4_000_000);
    let z=day+719468;
    let era=z.div_euclid(146097);
    let d=z.rem_euclid(146097);
    let y=(d-d/1460+d/36524-d/146096)/365;
    let doy=d-(365*y+y/4-y/100);
    let m=(5*doy+2)/153;
    let date=doy-(153*m+2)/5+1;
    Civil {year:(era*400+y+i64::from(m>=10)) as i32,month:((m+2)%12+1) as i32,
        day:date as i32,weekday:(day+3).rem_euclid(7) as i32}
}
fn first(year:i64,month:i64)->i64 {
    let y=year-i64::from(month<3);
    let m=(month+9)%12;
    365*y+y.div_euclid(4)-y.div_euclid(100)+y.div_euclid(400)+(153*m+2)/5-719468
}
#[no_mangle]
pub extern "C" fn rc_key(year:i32,month:i32,day:i32)->i64 {
    if !(1..=9999).contains(&year)||!(1..=12).contains(&month)||!(1..=31).contains(&day){return NONE}
    let key=first(year.into(),month.into())+i64::from(day)-1;
    if rc_parts(key).month!=month {NONE} else {key}
}
#[no_mangle]
pub extern "C" fn rc_shift(focus:i64,month:i32,step:i32)->i64 {
    if month==0 {return focus.saturating_add(7*i64::from(step))}
    let c=rc_parts(focus);
    let n=i64::from(c.year)*12+i64::from(c.month)-1+i64::from(step);
    first(n.div_euclid(12),1+n.rem_euclid(12))
}
#[no_mangle]
pub extern "C" fn rc_grid(focus:i64,month:i32)->Grid {
    let anchor=rc_shift(focus,month,0);
    let start=anchor.saturating_sub(i64::from(rc_parts(anchor).weekday));
    let rows=if month==0 {1} else {5.max((rc_shift(focus,1,1)-start+6)/7)};
    Grid{anchor,start,rows}
}
#[no_mangle]
pub extern "C" fn rc_next(time:i64)->i64 {
    time.saturating_add(900_000-time.rem_euclid(900_000))
}
#[no_mangle]
pub extern "C" fn rc_due(time:i64,last:i64)->i32 {
    i32::from(last==NONE || time>=rc_next(last) || last.saturating_sub(time)>300_000)
}
#[no_mangle]
pub extern "C" fn rc_cooldown(time:i64,last:i64)->i32 {
    let delta=time.saturating_sub(last);
    if (0..300_000).contains(&delta) {((359_999-delta)/60_000) as i32} else {0}
}
pub fn short(time:i64)->String {
    let d=rc_parts(rc_day(time));
    format!("{}月{}日",d.month,d.day)
}
pub fn clock(time:i64)->String {
    let m=rc_minute(time);
    format!("{:02}:{:02}",m/60,m%60)
}
pub fn moment(time:i64,now:i64)->String {
    let label=match rc_day(time)-rc_day(now) {
        0=>"今天".into(),1=>"明天".into(),-1=>"昨天".into(),_=>short(time)
    };
    format!("{} {}",label,clock(time))
}
