#import "Hook.h"
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <dlfcn.h>
#include <vector>

bool FFExternalCollect(pid_t pid){
    if(!FFAttachTask(pid)){FFLog(@"external attach denied (need task_for_pid entitlement)");return false;}
    FFLog(@"attached to pid %d",pid); return true;
}
void *FFExternalFindBase(const char *img){
    for(uint32_t i=0;i<_dyld_image_count();i++){const char*n=_dyld_get_image_name(i);
        if(n&&strstr(n,img))return (void*)_dyld_get_image_vmaddr_slide(i);} return nullptr;
}
