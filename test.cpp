#include <cstdint>
// Test double for the fields accessed by Contacts.hpp. No DriverKit dependency.
struct IOHIDDigitizerTouchData {
    uint32_t identifier;
    int32_t x, y;
    bool inRange, touch, touchValid, touchChanged, positionChanged, rangeChanged;
};
#include "Driver/Contacts.hpp"
#include <cassert>
int main(){
    Contacts c{};
    IOHIDDigitizerTouchData o[16]{};
    uint8_t b[58]={13,0,1,1,0};
    auto read=[&](){return c.decode(b,sizeof b,o);};
    assert(read()==1 && o[0].touchChanged && o[0].touch);
    b[10]=255;b[11]=63;b[12]=127;b[13]=37;
    assert(read()==1 && !o[0].touchChanged && o[0].positionChanged && o[0].x==65536 && o[0].y==65536);
    b[2]=2;b[14]=1;b[15]=15;
    assert(read()==2 && o[1].identifier==15 && o[1].touchChanged);
    b[15]=0;assert(read()==-5);
    b[15]=16;assert(read()==-4);
    b[15]=15;b[2]=1;b[3]=0;
    assert(read()==2 && !o[0].touch && o[0].touchChanged && o[1].touch && !o[1].touchChanged);
    b[14]=0;b[2]=0;
    assert(read()==1 && !o[0].touch && o[0].identifier==15 && o[0].rangeChanged);
    assert(read()==0);
    b[0]=6;assert(read()==-2);b[0]=13;
    b[2]=6;assert(read()==-3);
    b[2]=1;b[3]=1;b[11]=64;assert(read()==-6);
    for(int n=0;n<58;n++)assert(c.decode(b,n,o)<0);
}
