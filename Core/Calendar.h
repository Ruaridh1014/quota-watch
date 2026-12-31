#pragma once
#include <stdint.h>
#include <stddef.h>
// Numbers exchanged by value. Timestamps are Unix milliseconds, INT64_MIN means absent.
// Byte arrays are borrowed for one call only. No string or allocation changes ownership.
typedef struct { int32_t year,month,day,weekday; } RCDate;
typedef struct { int64_t anchor,start,rows; } RCGrid;
typedef struct { int64_t published,start,end,kind,phase,deadline,precision,approx; } RCNotice;
typedef struct { int64_t reset,card,wake,delayed; } RCSnapshot;
typedef struct { int64_t offset,length; } RCRange;
typedef struct { int64_t published,start,end,typeTag,status,state,precision,approx,bare; } RCRaw;
int64_t rc_day(int64_t time);
RCDate rc_parts(int64_t day);
int64_t rc_key(int32_t year,int32_t month,int32_t day);
int64_t rc_midnight(int64_t day);
int64_t rc_minute(int64_t time);
RCGrid rc_grid(int64_t focus,int32_t month);
int64_t rc_shift(int64_t focus,int32_t month,int32_t step);
int64_t rc_next(int64_t time);
int32_t rc_due(int64_t time,int64_t last);
int32_t rc_cooldown(int64_t time,int64_t last);
RCRange rc_payload(const uint8_t *bytes,size_t count);
RCRange rc_gr_payload(const uint8_t *bytes,size_t count);
int64_t rc_tag(const uint8_t *bytes,size_t count);
int32_t rc_normalize(RCRaw row,RCRaw direct,RCRaw bank, RCNotice *output);
int32_t rc_sort(RCNotice *items,size_t count);
int64_t rc_event(RCNotice item);
int32_t rc_date_only(RCNotice item);
int32_t rc_stage(RCNotice item,int64_t time);
size_t rc_format(RCNotice item,int64_t time,int32_t history,uint8_t *out,size_t capacity);
RCSnapshot rc_snapshot(const RCNotice *items,size_t count,int64_t now,int64_t source,int32_t delayed,int64_t *keys);
int32_t rc_valid_tag(const uint8_t *bytes,size_t count);
