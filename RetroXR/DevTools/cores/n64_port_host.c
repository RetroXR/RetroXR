/* The host for n64_port_rom.py: a libretro frontend of a page, no video, no sound. See that file. */
#include <unistd.h>
#include <dlfcn.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "libretro.h"
#include <EGL/egl.h>
#include <EGL/eglext.h>
/* A core built with GLideN64 alone (the released mupen64plus-next) loads only on OpenGL: a context with no window. */
static struct retro_hw_render_callback hw;
static uintptr_t fbo(void){ return 0; }
static bool gl_up(void){
  EGLDisplay d=eglGetPlatformDisplay(EGL_PLATFORM_SURFACELESS_MESA,EGL_DEFAULT_DISPLAY,NULL); EGLConfig cf; EGLint n;
  EGLint ca[]={EGL_RENDERABLE_TYPE,EGL_OPENGL_BIT,EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_DEPTH_SIZE,24,EGL_NONE}, sz[]={EGL_WIDTH,640,EGL_HEIGHT,480,EGL_NONE};
  if(!eglInitialize(d,NULL,NULL)||!eglBindAPI(EGL_OPENGL_API)||!eglChooseConfig(d,ca,&cf,1,&n)||!n) return false;
  EGLint xa[]={EGL_CONTEXT_MAJOR_VERSION,hw.version_major?hw.version_major:3,EGL_CONTEXT_MINOR_VERSION,hw.version_major?hw.version_minor:3,EGL_CONTEXT_OPENGL_PROFILE_MASK,
    hw.context_type==RETRO_HW_CONTEXT_OPENGL_CORE?EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT:EGL_CONTEXT_OPENGL_COMPATIBILITY_PROFILE_BIT,EGL_NONE};
  EGLContext x=eglCreateContext(d,cf,EGL_NO_CONTEXT,xa); EGLSurface s=eglCreatePbufferSurface(d,cf,sz);
  return x!=EGL_NO_CONTEXT&&eglMakeCurrent(d,s,s,x); }
static int dx, dy, btn, pad_a, verbose;
static void logf_(enum retro_log_level l, const char *f, ...){ if(l<RETRO_LOG_WARN && !verbose) return; va_list a; va_start(a,f); vfprintf(stderr,f,a); va_end(a);}
static struct { const char *part, *val; } opts[]={{"-rdp-plugin","angrylion"},{"-gfxplugin","angrylion"},{"-rsp-plugin","hle"},{"-rspplugin","hle"},{"-cpucore","pure_interpreter"},{"-angrylion-multithread","1"},{"-pak1","none"},{"-pak2","memory"}};
static bool env(unsigned c, void *d){
  switch(c){
  case RETRO_ENVIRONMENT_GET_LOG_INTERFACE: ((struct retro_log_callback*)d)->log=logf_; return true;
  case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY: case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY: *(const char**)d="./sys"; return true;
  case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT: return true;
  case RETRO_ENVIRONMENT_SET_HW_RENDER: { struct retro_hw_render_callback*r=d;
    if(r->context_type!=RETRO_HW_CONTEXT_OPENGL&&r->context_type!=RETRO_HW_CONTEXT_OPENGL_CORE) return false;
    r->get_current_framebuffer=fbo; r->get_proc_address=(retro_hw_get_proc_address_t)eglGetProcAddress; hw=*r; return true; }
  case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE: *(bool*)d=false; return true;
  case RETRO_ENVIRONMENT_GET_VARIABLE: { struct retro_variable*v=d; v->value=NULL;
    for(size_t i=0;i<sizeof opts/sizeof*opts;i++) if(v->key){ size_t n=strlen(v->key),m=strlen(opts[i].part); if(n>=m&&!strcmp(v->key+n-m,opts[i].part)) v->value=opts[i].val; }
    return v->value!=NULL; }
  case RETRO_ENVIRONMENT_SET_CONTROLLER_INFO: { const struct retro_controller_info*i=d; printf("port 2 takes:"); for(unsigned k=0;k<i[1].num_types;k++) printf(" %s=%u",i[1].types[k].desc,i[1].types[k].id); puts(""); return true; }
  }
  return false; }
static void video(const void*d,unsigned w,unsigned h,size_t p){} static void as(int16_t l,int16_t r){} static size_t ab(const int16_t*d,size_t f){return f;}
static void poll_(void){}
static int16_t in(unsigned port,unsigned dev,unsigned idx,unsigned id){
  if((dev&0xff)==RETRO_DEVICE_MOUSE && port==1){ if(id==0)return dx; if(id==1)return dy; return (btn>>id)&1; }
  if((dev&0xff)==RETRO_DEVICE_JOYPAD && port==0) return id==RETRO_DEVICE_ID_JOYPAD_MASK? (pad_a?1:0) : (pad_a&&id==0);
  return 0; }
#define S(n) n##_=(void*)dlsym(h,#n); if(!n##_){puts("no " #n);return 2;}
int main(int c,char**v){
  void*h=dlopen(v[1],RTLD_NOW); if(!h){puts(dlerror());return 2;} int hot=c>3&&!strcmp(v[3],"hot"); int none=c>3&&!strcmp(v[3],"pad"); verbose=getenv("V")!=0;
  void(*retro_set_environment_)(retro_environment_t);void(*retro_set_video_refresh_)(retro_video_refresh_t);void(*retro_set_audio_sample_)(retro_audio_sample_t);void(*retro_set_audio_sample_batch_)(retro_audio_sample_batch_t);void(*retro_set_input_poll_)(retro_input_poll_t);void(*retro_set_input_state_)(retro_input_state_t);void(*retro_init_)(void);bool(*retro_load_game_)(const struct retro_game_info*);void(*retro_run_)(void);void(*retro_set_controller_port_device_)(unsigned,unsigned);void*(*retro_get_memory_data_)(unsigned);
  S(retro_set_environment)S(retro_set_video_refresh)S(retro_set_audio_sample)S(retro_set_audio_sample_batch)S(retro_set_input_poll)S(retro_set_input_state)S(retro_init)S(retro_load_game)S(retro_run)S(retro_set_controller_port_device)S(retro_get_memory_data)
  retro_set_environment_(env);retro_set_video_refresh_(video);retro_set_audio_sample_(as);retro_set_audio_sample_batch_(ab);retro_set_input_poll_(poll_);retro_set_input_state_(in);retro_init_();
  FILE*f=fopen(v[2],"rb"); static unsigned char rom[0x100000]; fread(rom,1,sizeof rom,f); struct retro_game_info g={v[2],rom,sizeof rom,NULL};
  int early=c>3&&!strcmp(v[3],"early");
  if(early) retro_set_controller_port_device_(1,RETRO_DEVICE_MOUSE);
  if(!retro_load_game_(&g)){puts("load failed");return 2;}
  if(hw.context_reset){ if(!gl_up()){puts("no OpenGL");return 2;} hw.context_reset(); }
  if(!early&&!hot&&!none) retro_set_controller_port_device_(1,RETRO_DEVICE_MOUSE);   /* as RetroXR: after the load, before the first frame */
  int cases[][4]={{0,0,0,0},{5,-3,1<<2,1},{-7,9,1<<3,0},{4000,-4000,0,0},{-4000,4000,(1<<2)|(1<<3),0}};
  for(int k=0;k<5;k++){ dx=cases[k][0];dy=cases[k][1];btn=cases[k][2];pad_a=cases[k][3];
    if(hot&&k==1) retro_set_controller_port_device_(1,RETRO_DEVICE_MOUSE);
    for(int i=0;i<12;i++) retro_run_();
    unsigned*m=(unsigned*)((char*)retro_get_memory_data_(RETRO_MEMORY_SYSTEM_RAM)+0x1100);
    #define B(o) ((m[(o)/4]>>(24-8*((o)%4)))&0xff)
    printf("in dx %5d dy %5d btn %02x |",dx,dy,btn>>2);
    for(int p=0;p<2;p++) printf(" port %d: err %x type %02x%02x status %02x  A%d B%d X %4d Y %4d |",p+1,B(p*8+2)>>6,B(p*8+4),B(p*8+5),B(p*8+6),B(0x40+p*8+4)>>7,(B(0x40+p*8+4)>>6)&1,(signed char)B(0x40+p*8+6),(signed char)B(0x40+p*8+7));
    printf(" loops %u\n",m[0x40]); }
  fflush(stdout); _exit(0); }
