#pragma once
// Report 13: count + five 11-byte slots, with a reserved byte before count.
struct Contacts {
    IOHIDDigitizerTouchData last[16]{};
    int decode(const uint8_t *b, unsigned n, IOHIDDigitizerTouchData *out) {
        if (!b || n < 58) return -1;
        if (b[0]!=13) return -2;
        if (b[2]>5) return -3;
        IOHIDDigitizerTouchData now[16]{};
        for(unsigned i=0;i<5;i++){
            auto p=b+3+11*i;
            if(!(p[0]&1)) continue;
            unsigned id=p[1]+256*p[2], x=p[7]+256*p[8], y=p[9]+256*p[10];
            if(id>=16) return -4;
            if(now[id].touch) return -5;
            if(x>16383 || y>9599) return -6;
            auto &t=now[id];
            t.identifier=id;
            t.x=(x*65536u)/16383;
            t.y=(y*65536u)/9599;
            t.inRange=t.touch=t.touchValid=1;
        }
        int used=0;
        for(unsigned i=0;i<16;i++){
            auto &old=last[i];
            auto t=now[i];
            if(!old.touch && !t.touch) continue;
            if(!t.touch){t=old;t.touch=t.inRange=0;}
            t.touchChanged=t.rangeChanged=t.touch!=old.touch;
            t.positionChanged=t.touch && (!old.touch || t.x!=old.x || t.y!=old.y);
            out[used++]=t;
            old=t;
        }
        return used;
    }
};
